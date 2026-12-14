#pragma once

#include "../../../libopenc2c/include/VideoDecoder.h"
#include "../../../readerwriterqueue/readerwriterqueue.h"
#include "../../../libopenc2c/include/RAIIAVPacket.h"
#include "C2CVideoDecoderConfig.h"

#include <thread>
#include <cstddef> // std::size_t

class C2CVideoDecoder {
public:
	typedef void (*ReceivedFrame)(VideoDecoder::Frame);

public:
	C2CVideoDecoder(C2CVideoDecoderConfig config, VideoDecoder::Parameters params, VideoDecoder::D3D11Parameters d3d11Params, ReceivedFrame receivedFrame);
	~C2CVideoDecoder();

	// Delete copy constructor & assignment
	C2CVideoDecoder(const C2CVideoDecoder&) = delete;
	C2CVideoDecoder& operator=(const C2CVideoDecoder&) = delete;

	// Delete move constructor & assignment
	C2CVideoDecoder(C2CVideoDecoder&&) = delete;
	C2CVideoDecoder& operator=(C2CVideoDecoder&&) = delete;

public:
	// Must be called before any calls to getUnfilledPacket & addFilledPacket are made
	// Must be called from thread #1
	void start();

	// Must be called from thread #1
	void stop();

	// Must be called from thread #1
	RAIIAVPacket getUnfilledPacket(std::size_t length);

	// Must be called from thread #1
	void addFilledPacket(RAIIAVPacket&& packet);

private:
	// Dequeue on thread #1, enqueue on thread #2
	moodycamel::ReaderWriterQueue<RAIIAVPacket> m_UnfilledPackets;

	// Enqueue on thread #1, dequeue on thread #2
	moodycamel::BlockingReaderWriterQueue<RAIIAVPacket> m_FilledPackets;

	VideoDecoder m_Decoder;
	std::thread m_Thread;

	// Events
	ReceivedFrame m_ReceivedFrame;

private:
	void thread_Proc();
};