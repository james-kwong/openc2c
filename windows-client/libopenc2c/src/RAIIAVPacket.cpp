#include "RAIIAVPacket.h"
#include "c2c_assert.h"

#include <new> // std::bad_alloc

RAIIAVPacket::RAIIAVPacket()
{
	m_Packet = av_packet_alloc();

	if (!m_Packet) {
		throw std::bad_alloc();
	}
}

RAIIAVPacket::RAIIAVPacket(std::nullptr_t) : m_Packet(nullptr) {

}

RAIIAVPacket::RAIIAVPacket(AVPacket* packet) : m_Packet(packet) {

}

RAIIAVPacket::~RAIIAVPacket() {
	freePacket();
}

RAIIAVPacket::RAIIAVPacket(RAIIAVPacket&& other) noexcept : m_Packet(std::exchange(other.m_Packet, nullptr)) {

}

RAIIAVPacket& RAIIAVPacket::operator=(RAIIAVPacket&& other) noexcept {
	if (this != &other) {
		freePacket();

		m_Packet = std::exchange(other.m_Packet, nullptr);
	}

	return *this;
}

void RAIIAVPacket::freePacket() {
	// Check if m_Packet is null because destruction of a moved RAIIAVPacket is very common
	if (!m_Packet) {
		return;
	}

	if (m_Packet->buf) {
		// Check if m_Packet has a buf (sometimes it doesn't), and if it does,
		// Ensure that we are the only reference to it (i.e. av_buffer_is_writable == 1)
		c2c_release_assert(av_buffer_is_writable(m_Packet->buf) == 1, "av_buffer_is_writable did not return a value of 1, which means that this packet is still being utilized, and thus cannot be destroyed.");
	}

	av_packet_free(&m_Packet);
}
