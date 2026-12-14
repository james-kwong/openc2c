#include "pch.h"
#include "include/impl/C2CContext.h"
#include "../libopenc2c/include/endian.h"
#include "../libopenc2c/include/c2c_assert.h"
#include "include/impl/C2CCodec.h"

#include <utility> // std::to_underlying
#include <type_traits> // std::is_same_v
#include <stdexcept> // std::runtime_error
#include <format>

C2CContext::C2CContext(ReceivedFrame receivedFrame, ThreadExited threadExited, PrepareVideoDecoder prepareVideoDecoder) :
	m_NetworkClient(nullptr), 
	m_VideoDecoder(nullptr), 
	m_ReceivedFrame(receivedFrame), 
	m_ThreadExited(threadExited),
	m_PrepareVideoDecoder(prepareVideoDecoder)
{

}

C2CContext::~C2CContext()
{

}

C2CContext::ExitStatus C2CContext::connect(const char* host, const char* port, C2CNetworkClientConfig networkClientConfig, C2CVideoDecoderConfig videoDecoderConfig)
{
	// Assign the configs
	m_VideoDecoderConfig = videoDecoderConfig;

	m_NetworkClient = new C2CNetworkClient(networkClientConfig, &C2CContext::getReceiveBuffer, &C2CContext::receivedBuffer, m_ThreadExited);

	C2CNetworkClient::ExitStatus ncExitStatus = m_NetworkClient->connect(host, port, this);
	C2CContext::ExitStatus ccExitStatus = C2CContext::ncExitStatusToCC(ncExitStatus);

	if (ncExitStatus.hasError) {
		delete m_NetworkClient;
		m_NetworkClient = nullptr;
	}

	return ccExitStatus;
}

C2CContext::ExitStatus C2CContext::disconnect()
{
	// TODO: This code is not exception safe (An exception could leave this in an invalid state)

	// Disconnect is inherently thread safe, and it also ensures that none of the network client methods will be called again, meaning that m_VideoDecoder will not be accessed by another thread
	// It of course also has a memory barrier as it waits for those threads to finish using join()
	C2CNetworkClient::ExitStatus exitStatus = m_NetworkClient->disconnect();

	delete m_NetworkClient;
	m_NetworkClient = nullptr;

	// In the event the server never sends an initialization packet, then the UI might trigger a disconnect, without ever having initialized the video decoder
	// This should always be nullptr if the handshake never occurred, as we null-initialize it.
	if (m_VideoDecoder) {
		m_VideoDecoder->stop();
		delete m_VideoDecoder;
		m_VideoDecoder = nullptr;
	}

	return C2CContext::ncExitStatusToCC(exitStatus);
}

// ---- Events ----

void C2CContext::mouseMoved(float64_t x, float64_t y)
{
	mouseMovedScroll(C2CPacketType::MouseMoved, x, y);
}

void C2CContext::mouseDown(float64_t x, float64_t y, C2CMouseButton mouseButton)
{
	mouseDownUp(C2CPacketType::MouseDown, x, y, mouseButton);
}

void C2CContext::mouseUp(float64_t x, float64_t y, C2CMouseButton mouseButton)
{
	mouseDownUp(C2CPacketType::MouseUp, x, y, mouseButton);
}

void C2CContext::mouseScroll(float64_t xOffset, float64_t yOffset)
{
	mouseMovedScroll(C2CPacketType::MouseScroll, xOffset, yOffset);
}

void C2CContext::keyDown(C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength)
{
	keyDownUp(C2CPacketType::KeyDown, key, keyName, keyNameLength);
}

void C2CContext::keyUp(C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength)
{
	keyDownUp(C2CPacketType::KeyUp, key, keyName, keyNameLength);
}

// Events that are sent out (HELPERS)

void C2CContext::encodeMousePosition(std::uint8_t* buffer, float64_t x, float64_t y)
{
	const std::uint64_t xData = host_to_big(float64_extract_bitpattern(x));
	const std::uint64_t yData = host_to_big(float64_extract_bitpattern(y));

	memcpy(buffer, &xData, sizeof(std::uint64_t));
	memcpy(buffer + sizeof(std::uint64_t), &yData, sizeof(std::uint64_t));
}

void C2CContext::mouseMovedScroll(const C2CPacketType type, float64_t x, float64_t y)
{
	c2c_debug_assert(type == C2CPacketType::MouseMoved || type == C2CPacketType::MouseScroll, "type was not C2CPacketType::MouseMoved or C2CPacketType::MouseScroll, as required");

	// 2 float64_t's
	C2CPacketHeader packetHeader(type, 2 * sizeof(std::uint64_t));

	C2CNetworkClient::WriteBuffer buffer = m_NetworkClient->getWriteBuffer(packetHeader);

	if (!buffer.isValid()) {
		// Drops the mouse packet
		return;
	}

	// Encode 16 bytes at index 0
	encodeMousePosition(buffer.getWritableData(), x, y);

	m_NetworkClient->write(std::move(buffer));
}

void C2CContext::mouseDownUp(const C2CPacketType type, float64_t x, float64_t y, C2CMouseButton mouseButton)
{
	static_assert(std::is_same_v<std::underlying_type_t<C2CMouseButton>, std::uint8_t>, "C2CMouseButton's underlying type is not std::uint8_t");

	c2c_debug_assert(type == C2CPacketType::MouseDown || type == C2CPacketType::MouseUp, "type was not C2CPacketType::MouseDown or C2CPacketType::MouseUp, as required");

	// 2 float64_t's + 1 C2CMouseButton (17 bytes total)
	C2CPacketHeader packetHeader(type, 2 * sizeof(std::uint64_t) + sizeof(C2CMouseButton));

	C2CNetworkClient::WriteBuffer buffer = m_NetworkClient->getWriteBuffer(packetHeader);

	if (!buffer.isValid()) {
		// Drops the mouse packet
		return;
	}

	// Encode 16 bytes at index 0
	encodeMousePosition(buffer.getWritableData(), x, y);

	// Encode 1 byte at index 16
	buffer.getWritableData()[2 * sizeof(std::uint64_t)] = std::to_underlying(mouseButton);

	m_NetworkClient->write(std::move(buffer));
}

void C2CContext::keyDownUp(const C2CPacketType type, C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength)
{
	static_assert(std::is_same_v<std::underlying_type_t<C2CKeyboardIndependentKey>, std::int32_t>, "C2CKeyboardIndependentKey's underlying type is not std::int32_t");

	c2c_debug_assert(type == C2CPacketType::KeyDown || type == C2CPacketType::KeyUp, "type was not C2CPacketType::KeyDown or C2CPacketType::KeyUp, as required");
	c2c_release_assert(keyNameLength < 256, "keyNameLength was >= 256, which is not allowed");

	c2c_release_assert((keyName && keyNameLength) || (!keyName && !keyNameLength), "Either one of keyName or keyNameLength was empty, but not both. This is invalid.");

	c2c_release_assert(key == C2CKeyboardIndependentKey::Invalid ? (keyName != nullptr) : (keyName == nullptr), "There must either be a valid key or a valid keyName, but not both. This is invalid.");

	const std::int32_t keyData = host_to_big(std::to_underlying(key));

	// 1 C2CKeyboardIndependentKey + 1 std::uint8_t (length prefix) + keyNameLength (5 + keyNameLength bytes)
	C2CPacketHeader packetHeader(type, sizeof(std::int32_t) + sizeof(std::uint8_t) + keyNameLength);

	C2CNetworkClient::WriteBuffer buffer = m_NetworkClient->getWriteBuffer(packetHeader);

	if (!buffer.isValid()) {
		// Drop key packet
		return;
	}

	// Encode 4 bytes at index 0
	memcpy(buffer.getWritableData(), &keyData, sizeof(std::int32_t));

	// Encode 1 byte at index 4
	buffer.getWritableData()[sizeof(std::int32_t)] = static_cast<std::uint8_t>(keyNameLength); // keyNameLength < 256

	if (keyNameLength && keyName) {
		// Encode keyNameLength bytes at index 5
		memcpy(buffer.getWritableData() + sizeof(std::int32_t) + sizeof(std::uint8_t), keyName, keyNameLength);
	}
	
	m_NetworkClient->write(std::move(buffer));
}

// C2CNetworkClient events

// TODO: Confirm that all input, from the network and other places, conforms to strict input standards before parsing.

C2CNetworkClient::ReceiveBuffer C2CContext::getReceiveBuffer(void* opaque, C2CPacketHeader packetHeader)
{
	// TODO: Move this into an exception, and then write a program to flood this with garbage data to see how it responds
	// This hopefully prevents size overflow exploits
	c2c_release_assert(packetHeader.getLength() <= (1024 * 1024 * 1024), "packetHeader.getLength() may not exceed 1GB");

	C2CContext* context = reinterpret_cast<C2CContext*>(opaque);

	switch (packetHeader.getType()) {
	case C2CPacketType::InitialConfig:
	{ 
		if (context->m_VideoDecoder) {
			throw std::runtime_error("coreopenc2c.C2CContext::getReceiveBuffer failed: packetHeader.getType() was C2CPacketType::InitialConfig, however, a prior initialization packet was already sent as a video decoder object exists. This is invalid.");
		}

		return C2CNetworkClient::ReceiveBuffer(nullptr, nullptr, C2CNetworkClient::ReceiveBufferOptions::NetworkProvided);
	}

	case C2CPacketType::VideoFrame:
	{
		if (!context->m_VideoDecoder) {
			throw std::runtime_error("coreopenc2c.C2CContext::getReceiveBuffer failed: packetHeader.getType() was C2CPacketType::VideoFrame, however a prior initialization packet has not been sent yet as a video decoder object has not been created yet. This is invalid.");
		}

		RAIIAVPacket packet = context->m_VideoDecoder->getUnfilledPacket(packetHeader.getLength());
		if (!packet.isValid()) {
			return C2CNetworkClient::ReceiveBuffer(nullptr, nullptr, C2CNetworkClient::ReceiveBufferOptions::Drop);
		}

		AVPacket* rawPacket = packet.release();
		return C2CNetworkClient::ReceiveBuffer(rawPacket, rawPacket->data, C2CNetworkClient::ReceiveBufferOptions::UserProvided);
	}

	default:
	{
		throw std::runtime_error(std::format("coreopenc2c.C2CContext::getReceiveBuffer failed: packetHeader.getType() returned an invalid value of: {}", static_cast<std::int32_t>(std::to_underlying(packetHeader.getType()))));
	}
	}
}

void C2CContext::receivedBuffer(void* opaque, C2CPacketHeader packetHeader, C2CNetworkClient::ReceiveBuffer receiveBuffer)
{
	C2CContext* context = reinterpret_cast<C2CContext*>(opaque);

	switch (packetHeader.getType()) {
	case C2CPacketType::InitialConfig:
	{
		if (packetHeader.getLength() != 9) {
			throw std::runtime_error(std::format("coreopenc2c.C2CContext::receivedBuffer failed: An InitialConfig packet was {} bytes large, which is not the required length", packetHeader.getLength()));
		}

		C2CCodec codec = static_cast<C2CCodec>(big_to_host(*receiveBuffer.buffer));

		std::int32_t width;
		memcpy(&width, receiveBuffer.buffer + 1, sizeof(std::int32_t));
		set_big_to_host(width);

		std::int32_t height;
		memcpy(&height, receiveBuffer.buffer + 5, sizeof(std::int32_t));
		set_big_to_host(height);

		AVCodecID avCodec;
		switch (codec) {
		case C2CCodec::H264:
			avCodec = AV_CODEC_ID_H264;
			break;
		case C2CCodec::HEVC:
			avCodec = AV_CODEC_ID_HEVC;
			break;
		default:
			throw std::runtime_error(std::format("coreopenc2c.C2CContext::receivedBuffer failed: codec has an invalid value of: {}", static_cast<std::int32_t>(std::to_underlying(codec))));
		}

		c2c_debug_assert(context->m_VideoDecoder == nullptr, "packetHeader.getType() is C2CPacketType::InitialConfig, however a video decoder object already exists. This should've been caught earlier.");

		VideoDecoder::D3D11Parameters d3d11Params = context->m_PrepareVideoDecoder({ codec, width, height });
		context->m_VideoDecoder = new C2CVideoDecoder(context->m_VideoDecoderConfig, { avCodec, width, height }, d3d11Params, context->m_ReceivedFrame);
		context->m_VideoDecoder->start();

		break;
	}

	case C2CPacketType::VideoFrame:
	{
		c2c_debug_assert(context->m_VideoDecoder != nullptr, "packetHeader.getType() is C2CPacketType::VideoFrame, however a video decoder object doesn't exist. This should've been caught earlier.");

		AVPacket* rawPacket = reinterpret_cast<AVPacket*>(receiveBuffer.userData);
		context->m_VideoDecoder->addFilledPacket(RAIIAVPacket(rawPacket));

		break;
	}

	default:
	{
		c2c_debug_assert(false, "packetHeader.getType() is invalid and was not handled (this should've been caught earlier)");
		break;
	}
	}
}

C2CContext::ExitStatus C2CContext::ncExitStatusToCC(C2CNetworkClient::ExitStatus ncExitStatus)
{
	const size_t exitStatusLen = ncExitStatus.message.length();

	char* message = reinterpret_cast<char*>(malloc(exitStatusLen));
	if (message) {
		const size_t numCopied = ncExitStatus.message.copy(message, exitStatusLen);
		c2c_debug_assert(numCopied == exitStatusLen, "exitStatus.message.copy did not copy the correct number of bytes");
	}

	// It's OK if message is nullptr but exitStatusLen > 0
	return { message, exitStatusLen, ncExitStatus.hasError };
}
