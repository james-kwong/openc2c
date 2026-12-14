#pragma once

#include "C2CNetworkClient.h"
#include "C2CVideoDecoder.h"
#include "C2CMouseButton.h"
#include "C2CKeyboardIndependentKey.h"
#include "C2CPacketHeader.h"
#include "../../../libopenc2c/include/floats.h"
#include "C2CInitializationConfigPacket.h"
#include "C2CVideoDecoderConfig.h"
#include "C2CNetworkClientConfig.h"

#include <cstdint>
#include <cstddef>

class C2CContext {
public:
	typedef C2CVideoDecoder::ReceivedFrame ReceivedFrame;
	typedef C2CNetworkClient::ThreadExited ThreadExited;

	typedef VideoDecoder::D3D11Parameters (*PrepareVideoDecoder)(C2CInitializationConfigPacket);

	// A struct that represents the exit status of a C2CContext method call
	// The caller is responsible for freeing message, using free()
	struct ExitStatus {
		char* message;
		size_t messageLength;

		bool hasError;
	};

public:
	C2CContext(ReceivedFrame receivedFrame, ThreadExited threadExited, PrepareVideoDecoder prepareVideoDecoder);
	~C2CContext();

	// Delete copy constructor & assignment
	C2CContext(const C2CContext&) = delete;
	C2CContext& operator=(const C2CContext&) = delete;

	// Delete move constructor & assignment
	C2CContext(C2CContext&&) = delete;
	C2CContext& operator=(C2CContext&&) = delete;

public:
	// Must be called from the main thread
	ExitStatus connect(const char* host, const char* port, C2CNetworkClientConfig networkClientConfig, C2CVideoDecoderConfig videoDecoderConfig);

	// Must be called from the main thread
	ExitStatus disconnect();

	// ---- Events ----

	// Must be called from the main thread
	void mouseMoved(float64_t x, float64_t y);

	// Must be called from the main thread
	void mouseDown(float64_t x, float64_t y, C2CMouseButton mouseButton);

	// Must be called from the main thread
	void mouseUp(float64_t x, float64_t y, C2CMouseButton mouseButton);

	// Must be called from the main thread
	void mouseScroll(float64_t xOffset, float64_t yOffset);

	// Must be called from the main thread
	void keyDown(C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength);

	// Must be called from the main thread
	void keyUp(C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength);

private:
	C2CNetworkClient* m_NetworkClient;
	C2CVideoDecoder* m_VideoDecoder;

	// Config
	// C2CNetworkClientConfig m_NetworkClientConfig;
	C2CVideoDecoderConfig m_VideoDecoderConfig;

	// Events
	ReceivedFrame m_ReceivedFrame;
	ThreadExited m_ThreadExited;
	PrepareVideoDecoder m_PrepareVideoDecoder;

private:
	// Events that are sent out

	// Encodes x and y into buffer
	void encodeMousePosition(std::uint8_t* buffer, float64_t x, float64_t y);

	// A mouseMove or mouseScroll event
	void mouseMovedScroll(const C2CPacketType type, float64_t x, float64_t y);

	// A mouseDown or mouseUp event
	void mouseDownUp(const C2CPacketType type, float64_t x, float64_t y, C2CMouseButton mouseButton);

	// A keyDown or keyUp event
	void keyDownUp(const C2CPacketType type, C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength);

	// C2CNetworkClient callbacks

	static C2CNetworkClient::ReceiveBuffer getReceiveBuffer(void* opaque, C2CPacketHeader packetHeader);

	static void receivedBuffer(void* opaque, C2CPacketHeader packetHeader, C2CNetworkClient::ReceiveBuffer receiveBuffer);

private:
	// Helpers

	static ExitStatus ncExitStatusToCC(C2CNetworkClient::ExitStatus ncExitStatus);
};