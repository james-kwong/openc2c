#include "VideoDecoder.h"

#include <stdexcept> // std::runtime_error

#include <format> // std::format (error messages)
#include <new> // std::bad_alloc

extern "C" {
#include "libavutil/hwcontext.h"
}

// This doesn't work if we try to include this from a "C" context (Because of the D3D11.h header)
#include "libavutil/hwcontext_d3d11va.h"

// static is optional: https://stackoverflow.com/questions/45987571/difference-between-constexpr-and-static-constexpr-global-variable
// static at namespace level means internal linkage. However, constexpr implies const, which implies static at namespace level.
// we don't need inline either; all it means is just to merge multiple definitions into one
// we would need inline if in a header we had these constants, or else constexpr would imply static which means internal linkage, so every source file
// that includes the header would have duplicate memory addresses for these constants. inline makes it external linkage, and also merges all duplicate definitions into one.
// However, we're in a single cpp file (translation unit), so inline is useless

static constexpr AVHWDeviceType DEVICE_TYPE_D3D11 = AV_HWDEVICE_TYPE_D3D11VA;
static constexpr AVPixelFormat PIXEL_FORMAT_D3D11 = AV_PIX_FMT_D3D11;

VideoDecoder::VideoDecoder(Parameters params, D3D11Parameters d3d11Params) {
	const AVCodec* codec = avcodec_find_decoder(params.codecId);
	if (!codec) {
		throw std::runtime_error(std::format("libopenc2c.VideoDecoder::VideoDecoder failed: Failed to find the specified codec: {}", avcodec_get_name(params.codecId)));
	}
	
	for (int i = 0; ; ++i) {
		const AVCodecHWConfig* config = avcodec_get_hw_config(codec, i);
		if (!config) {
			throw std::runtime_error(std::format("libopenc2c.VideoDecoder::VideoDecoder failed: The codec ({}) does not support D3D11 decoding", codec->name));
		}

		if ((config->methods & AV_CODEC_HW_CONFIG_METHOD_HW_DEVICE_CTX) && (config->device_type == DEVICE_TYPE_D3D11) && (config->pix_fmt == PIXEL_FORMAT_D3D11)) {
			break;
		}
	}

	m_Context = avcodec_alloc_context3(codec);
	if (!m_Context) {
		throw std::bad_alloc();
	}

	m_Context->flags |= AV_CODEC_FLAG_LOW_DELAY;
	m_Context->flags2 |= AV_CODEC_FLAG2_FAST;

	m_Context->flags |= AV_CODEC_FLAG_OUTPUT_CORRUPT;
	m_Context->flags2 |= AV_CODEC_FLAG2_SHOW_ALL;

	m_Context->err_recognition = AV_EF_EXPLODE;

	m_Context->width = params.width;
	m_Context->height = params.height;

	m_Context->get_format = get_hw_format;

	m_HwDeviceCtxBuf = av_hwdevice_ctx_alloc(DEVICE_TYPE_D3D11);
	if (!m_HwDeviceCtxBuf) {
		avcodec_free_context(&m_Context);

		throw std::bad_alloc();
	}

	AVHWDeviceContext* hwDeviceCtx = reinterpret_cast<AVHWDeviceContext*>(m_HwDeviceCtxBuf->data);
	AVD3D11VADeviceContext* d3d11DeviceContext = reinterpret_cast<AVD3D11VADeviceContext*>(hwDeviceCtx->hwctx);

	// We AddRef to the device & device_context because according to https://ffmpeg.org/doxygen/trunk/structAVD3D11VADeviceContext.html,
	// When the AVHWDeviceContext is destroyed the device & device_context are released too
	// Therefore we AddRef here which synchronizes with ~VideoDecoder()
	
	// Actually, more accurately, it synchronizes with the deallocation of m_HwDeviceCtxBuf
	// So therefore, since we always ensure that m_HwDeviceCtxBuf is properly destroyed, then the AddRef()'s we do will be accounted for, since they're unref'd when the m_HwDeviceCtxBuf is deallocated

	d3d11DeviceContext->device = reinterpret_cast<ID3D11Device*>(d3d11Params.device);
	d3d11DeviceContext->device->AddRef();

	d3d11DeviceContext->device_context = reinterpret_cast<ID3D11DeviceContext*>(d3d11Params.deviceContext);
	d3d11DeviceContext->device_context->AddRef();

	d3d11DeviceContext->lock = d3d11Params.lock;
	d3d11DeviceContext->unlock = d3d11Params.unlock;
	d3d11DeviceContext->lock_ctx = d3d11Params.lockContext;

	if (av_hwdevice_ctx_init(m_HwDeviceCtxBuf) != 0) {
		avcodec_free_context(&m_Context);
		av_buffer_unref(&m_HwDeviceCtxBuf);

		throw std::runtime_error("libopenc2c.VideoDecoder::VideoDecoder failed: Failed to initialize the HW device context");
	}

	m_Context->hw_device_ctx = av_buffer_ref(m_HwDeviceCtxBuf);

	// zero on success
	if (avcodec_open2(m_Context, codec, nullptr) != 0) {
		// Checked source code: https://ffmpeg.org/doxygen/trunk/avcodec_8c_source.html#l00431
		// On line 482: (av_buffer_unref(&avctx->hw_device_ctx))
		// So this will unref the reference we added to m_HwDeviceCtxBuf
		avcodec_free_context(&m_Context);

		// Then this will deallocate m_HwDeviceCtxBuf
		av_buffer_unref(&m_HwDeviceCtxBuf);

		throw std::runtime_error(std::format("libopenc2c.VideoDecoder::VideoDecoder failed: Failed to open the {} codec", codec->name));
	}

	m_Frame = av_frame_alloc();
	if (!m_Frame) {
		// See reasoning from avcodec_open2's failure
		avcodec_free_context(&m_Context);
		av_buffer_unref(&m_HwDeviceCtxBuf);

		throw std::bad_alloc();
	}
}

VideoDecoder::~VideoDecoder() {
	// See reasoning from avcodec_open2's failure
	avcodec_free_context(&m_Context);
	av_buffer_unref(&m_HwDeviceCtxBuf);

	av_frame_free(&m_Frame);
}

VideoDecoder::DecodeError VideoDecoder::decode(AVPacket* packet, DecodedFrame callback)
{
	int status;
	
	status = avcodec_send_packet(m_Context, packet);
	if (status < 0) {
		return { DecodeErrorType::SendPacket, status };
	}

	while (true) {
		status = avcodec_receive_frame(m_Context, m_Frame);

		if (status == AVERROR(EAGAIN) || status == AVERROR_EOF) {
			break;
		}

		if (status < 0) {
			return { DecodeErrorType::ReceiveFrame, status };
		}

		// Status is not less than 0; therefore status >= 0

		callback({ 
			m_Frame->data[0], 
			reinterpret_cast<std::intptr_t>(m_Frame->data[1]), 
			static_cast<std::int32_t>(m_Frame->width), 
			static_cast<std::int32_t>(m_Frame->height)
		});
	}

	return { DecodeErrorType::None, 0 };
}

AVPixelFormat VideoDecoder::get_hw_format(AVCodecContext* ctx, const AVPixelFormat* pix_fmts)
{
	const AVPixelFormat* fmt = pix_fmts;
	while (*fmt != AV_PIX_FMT_NONE) {
		if (*fmt == PIXEL_FORMAT_D3D11) {
			return *fmt;
		}

		++fmt;
	}

	return AV_PIX_FMT_NONE;
}
