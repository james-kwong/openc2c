#include "pch.h"
#include "include/impl/C2CVideoDecoder.h"
#include "../libopenc2c/include/c2c_assert.h"

#include <new> // std::bad_alloc

// static inline constexpr const std::size_t MAX_UNFILLED_PACKETS = 8;
static inline constexpr const std::size_t UNFILLED_PACKET_INITIAL_SIZE = 1024 * 1024 * 2;

// m_FilledPackets gets + 1 because of stop()
C2CVideoDecoder::C2CVideoDecoder(C2CVideoDecoderConfig config, VideoDecoder::Parameters params, VideoDecoder::D3D11Parameters d3d11Params, ReceivedFrame receivedFrame) : 
	m_UnfilledPackets(config.numberBuffers), 
	m_FilledPackets(config.numberBuffers + 1), 
	m_Decoder(params, d3d11Params), 
	m_ReceivedFrame(receivedFrame)
{
	for (std::size_t i = 0; i < config.numberBuffers; ++i) {
		RAIIAVPacket packet;

		if (av_new_packet(packet.get(), UNFILLED_PACKET_INITIAL_SIZE) != 0) {
			throw std::bad_alloc();
		}

		bool success = m_UnfilledPackets.try_enqueue(std::move(packet));
		c2c_release_assert(success, "m_UnfilledPackets.try_enqueue failed!");
	}
}

C2CVideoDecoder::~C2CVideoDecoder()
{

}

void C2CVideoDecoder::start()
{
	m_Thread = std::thread(&C2CVideoDecoder::thread_Proc, this);
}

void C2CVideoDecoder::stop()
{
	// This method must be called on thread #1, or the same one as addFilledPacket
	// Or alternatively, there must be some sort of synchronization

	// Enqueue a termination packet
	m_FilledPackets.try_enqueue(RAIIAVPacket(nullptr));

	m_Thread.join();
}

RAIIAVPacket C2CVideoDecoder::getUnfilledPacket(std::size_t length)
{
	RAIIAVPacket packet(nullptr);
	if (m_UnfilledPackets.try_dequeue(packet)) {
		c2c_release_assert(av_buffer_is_writable(packet.get()->buf) == 1, "av_buffer_is_writable did not return a value of 1. This means that something (most likely the Video Decoder) is still holding a reference to this dequeued packet, which should be impossible.");

		if (packet.get()->size < length) {
			if (av_grow_packet(packet.get(), length - packet.get()->size) != 0) {
				// This will reduce the maximum number of packets that are available, in the case that the client somehow handles this exception
				// But it isn't a big deal, so i'll ignore it.
				throw std::bad_alloc();
			}
		}
		else {
			av_shrink_packet(packet.get(), length);
		}

		return packet;
	}

	return RAIIAVPacket(nullptr);
}

void C2CVideoDecoder::addFilledPacket(RAIIAVPacket&& packet)
{
	bool success = m_FilledPackets.try_enqueue(std::move(packet));
	c2c_release_assert(success, "m_FilledPackets.try_enqueue failed!");
}

void C2CVideoDecoder::thread_Proc()
{
	while (true) {
		RAIIAVPacket packet(nullptr);
		m_FilledPackets.wait_dequeue(packet);

		if (!packet.isValid()) {
			break;
		}

		// TODO: We don't handle errors here???

		m_Decoder.decode(packet.get(), m_ReceivedFrame);

		// TODO: So according to many sources, like the send/receive decoding API overview, the send_packet function can buffer the input. And even in the source code,
		// They mention "buffering" many partial packets before a frame can be received
		// So that kind of implies that after the decode function ends, the packet's reference count might not be a writable amount (1).
		// In that case, we can't just dump it into the unfilled queue, because our getUnfilledPacket function
		// Has no good way of handling that. It sees its unwritable, what to do?
		// 1. I guess we could have it "peek" until it finds a writable packet, and if it can't, then return nullptr
		// This works in SPSC case, cause only our consumer would peek, so pushes would go to the end not effecting anything
		// And then lets say later, after some of our remaining packets have been sent, then the packets in the buffer's ref counts would drop to 1
		// So then it would finally start using those packets
		// But we can't peek further than 1 element, so we would have to get the size_approx() (less than is fine, if producer has enqueued good packets at the end we don't care at that moment)
		// Then we peek/pop until we reach that size
		// If we don't find any writable packets, we return nullptr
		// But we have to re-enqueue the dropped data
		// To do that we can't directly enqueue(), because we're on the wrong thread
		// We have to send it to the m_FilledPackets (with some flag somehow), and then in thread_Proc we just directly reenqueue it
		
		// Or on this thread, if we see the packet is not writable, we just add it to some single-threaded queue
		// Each time we decode, there's a chance one of those packets might become avaialble again
		// So we iterate through our "queue" thingy (or array), and find writable packets, enqueuing those to our m_UnfilledPackets
		// And hopefully, according to send/receive API overview, FFMPEG is a state machine
		// So time isn't a factor (i.e. we send packets, and then randomly sometime later those packets get unrefed or receive_frame becomes avaialble)
		// Even if that wasn't true, the only downside would be that those packets wouldn't be returned to m_UnfilledPackets immediately
		// So long as the ref-count doesn't increase while we're checking, which would be weird since we haven't enqueued again.

		c2c_release_assert(av_buffer_is_writable(packet.get()->buf) == 1, "av_buffer_is_writable did not return a value of 1 after calling m_Decoder.decode. This probably means that a partial packet was sent to the decoder, and so the packet was bufferred inside of the decoder. The decoder would then hold on a reference to that packet, making it unsuitable for further consumption. This is something that will need to be fixed in a future version.");

		bool success = m_UnfilledPackets.try_enqueue(std::move(packet));
		c2c_release_assert(success, "m_UnfilledPackets.try_enqueue failed.");
	}
}
