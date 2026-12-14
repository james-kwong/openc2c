#pragma once

// extern "C" so that our compiler doesn't go looking for the C++ mangled functions names, when in reality ffmpeg exports function names in C plain format.
extern "C" {
#include "libavcodec/avcodec.h"
}

#include <cstdint>
#include <type_traits> // std::is_same_v

// A D3D11 VideoDecoder
class VideoDecoder {
public:
	// ffmpeg uses int for width & height
	static_assert(std::is_same_v<std::int32_t, int>, "std::int32_t is not the same as int, as required");

	struct Parameters {
		AVCodecID codecId;

		std::int32_t width;
		std::int32_t height;
	};

	struct D3D11Parameters {
		void* device;
		void* deviceContext;

		void (*lock)(void*);
		void (*unlock)(void*);
		void* lockContext;
	};

	struct Frame {
		void* texture;
		std::intptr_t textureArrayIndex;

		std::int32_t width;
		std::int32_t height;
	};

	enum class DecodeErrorType : int {
		None = 0,
		SendPacket = 1,
		ReceiveFrame = 2
	};

	struct DecodeError {
		DecodeErrorType type;
		int status;
	};

public:
	typedef void (*DecodedFrame)(Frame);

public:
	VideoDecoder(Parameters params, D3D11Parameters d3d11Params);
	~VideoDecoder();

	VideoDecoder(const VideoDecoder&) = delete;
	VideoDecoder& operator=(const VideoDecoder&) = delete;

	VideoDecoder(VideoDecoder&&) = delete;
	VideoDecoder& operator=(VideoDecoder&&) = delete;

public:
	DecodeError decode(AVPacket* packet, DecodedFrame callback);

private:
	AVCodecContext* m_Context;
	AVBufferRef* m_HwDeviceCtxBuf;

	AVFrame* m_Frame;
	
private:
	static AVPixelFormat get_hw_format(AVCodecContext* ctx, const AVPixelFormat* pix_fmts);
};