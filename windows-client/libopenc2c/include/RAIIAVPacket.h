#pragma once

extern "C" {
#include "libavcodec/avcodec.h"
}

#include <cstddef> // std::nullptr_t
#include <utility> // std::exchange

// Bruh moment...
// This is just a unique_ptr with some extra logic handling the case when the buffer is not writable
// We just need a custom deleter
class RAIIAVPacket {
public:
	// Constructs an RAIIAVPacket which owns an AVPacket* allocated by av_packet_alloc
	RAIIAVPacket();

	// Initializes an empty (invalid) RAIIAVPacket that does not own an AVPacket*
	explicit RAIIAVPacket(std::nullptr_t);

	// Takes ownership of the provided AVPacket* into a newly constructed RAIIAVPacket
	explicit RAIIAVPacket(AVPacket* packet);

	~RAIIAVPacket();

	// Delete Copy Constructor and Copy Assignment
	RAIIAVPacket(const RAIIAVPacket&) = delete;
	RAIIAVPacket& operator=(const RAIIAVPacket&) = delete;

	// Move Constructor and Move Assignment
	RAIIAVPacket(RAIIAVPacket&& other) noexcept;
	RAIIAVPacket& operator=(RAIIAVPacket&& other) noexcept;

public:
	inline AVPacket* get() const noexcept {
		return m_Packet;
	}

	inline bool isValid() const noexcept {
		return m_Packet;
	}

	inline AVPacket* release() noexcept {
		return std::exchange(m_Packet, nullptr);
	}

private:
	AVPacket* m_Packet;

private:
	void freePacket();
};