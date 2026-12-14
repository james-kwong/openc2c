#include "pch.h"
#include "include/impl/C2CNetworkClient.h"
#include "../libopenc2c/include/c2c_assert.h"
#include "../libopenc2c/include/endian.h"

#include <format>
#include <stdexcept> // std::runtime_error

static inline constexpr const std::size_t MAX_WRITE_BUFFERS = 1024;
static inline constexpr const std::size_t WRITE_BUFFER_INITIAL_SIZE = 32;

// m_WritePackets gets + 1 because we need to send the termination packet to the sending thread
C2CNetworkClient::C2CNetworkClient(C2CNetworkClientConfig config, GetReceiveBuffer getReceiveBuffer, ReceivedBuffer receivedBuffer, ThreadExited threadExited) :
	m_ReaderStatus({}, false),
	m_WriterStatus({}, false),
	m_UnfilledBuffers(MAX_WRITE_BUFFERS),
	m_FilledBuffers(MAX_WRITE_BUFFERS + 1),
	m_Config(config),
	m_GetReceiveBuffer(getReceiveBuffer),
	m_ReceivedBuffer(receivedBuffer),
	m_ThreadExited(threadExited)
{
	for (size_t i = 0; i < MAX_WRITE_BUFFERS; ++i) {
		bool success = m_UnfilledBuffers.try_enqueue(WriteBuffer(WRITE_BUFFER_INITIAL_SIZE + sizeof(std::uint64_t)));
		c2c_release_assert(success, "m_UnfilledBuffers.try_enqueue failed.");
	}
}

C2CNetworkClient::~C2CNetworkClient()
{

}

C2CNetworkClient::ExitStatus C2CNetworkClient::connect(const char* host, const char* port, void* opaque)
{
	try {
		// Disable Nagles algorithm and also no send buffer
		m_Socket.setTcpNoDelay(true);
		m_Socket.setSoSndBuf(0);

		m_Socket.setSndTimeO(m_Config.sendTimeout);
		m_Socket.setRcvTimeO(m_Config.receiveTimeout);

		m_Socket.connect(host, port);
	}
	catch (const std::exception& ex) {
		return ExitStatus(std::format("Connect failed with an error: {}", ex.what()), true);
	}
	catch (...) {
		return ExitStatus("Connect failed with an unknown error", true);
	}

	m_ReaderThread = std::thread(&C2CNetworkClient::readerThread_Proc, this, opaque);
	m_WriterThread = std::thread(&C2CNetworkClient::writerThread_Proc, this);

	return ExitStatus("Connect succeeded", false);
}

C2CNetworkClient::ExitStatus C2CNetworkClient::disconnect()
{
	// Called on the same thread as write()

	// These 2 calls do not guarantee that both threads will exit without throwing any exceptions.
	
	// It is possible for the writer thread to exit with an error, "WSAESHUTDOWN". (when send() is called on the shutdown socket)
	// It is possible for the writer thread to exit with an error, "WSAETIMEDOUT". (let's say, send() is blocking, then shutdown is called, but send() doesn't unblock, it will timeout)
	// It is possible for the writer thread to exit without an error. (it receives the terminate packet, to guarantee that the thread will finish)

	// It is possible for the reader thread to exit with an error, "WSAESHUTDOWN". (when receive() is called on the shutdown socket)
	// It is possible for the reader thread to exit with an error, "WSAETIMEDOUT". (when it's blocking on receive(), and shutdown is called sending the FIN, but server doesn't send ACK back, so we wait for it, and we timeout)
	// It is possible for the reader thread to exit without an error. (when we're blocking on receive, and shutdown is called sending the FIN, server ACK's back, receive() gracefully terminates)

	// Send the termination flag to the writer thread
	write(WriteBuffer());

	// Shuts down receiving and sending, either causing them to throw SHUTDOWN error, or timeout if something bad happens
	// Ideally the reader thread receives ACK's from the FIN sent by shutting down send(), and thus returns zero
	m_Socket.shutdown(Socket::ShutdownMode::Both);

	m_ReaderThread.join();
	m_WriterThread.join();

	return ExitStatus(
		std::format("{}\n{}", m_ReaderStatus.message, m_WriterStatus.message),
		m_ReaderStatus.hasError || m_WriterStatus.hasError
	);
}

C2CNetworkClient::WriteBuffer C2CNetworkClient::getWriteBuffer(C2CPacketHeader packetHeader)
{
	// TODO: Think about how we will handle packet loss, becuase lets say we are trying to send files from client to server
	// then this would be lossy if there was a limit on the packet size
	// I was thinking we could also maybe handle the packet dropping and stuff from the client side (like mouse move, etc) which is able to determine if they want to drop the packets

	// But, lets say we run out of buffers that are pre-allocated, and we have a no-drop requirement.
	// Then at that point, we have to allocate either way.

	// So lets say we allocate some buffers, then we just enqueue it to the writer thread
	// and they'll enqueue it back to the write buffers so it works out

	// Problem is for humungous files it would be good to wait_dequeue so that we don't exhaust the system's supply of memory
	// In the case the file is many GB's large

	WriteBuffer buffer;
	if (!m_UnfilledBuffers.try_dequeue(buffer)) {
		return WriteBuffer();
	}

	const size_t totalRequiredCapacity = packetHeader.getLength() + sizeof(std::uint64_t);
	if (buffer.capacity < totalRequiredCapacity) {
		buffer.reset(totalRequiredCapacity);
	}

	*buffer.getPacketHeaderValPtr() = packetHeader.value;

	return buffer;
}

void C2CNetworkClient::write(WriteBuffer&& buffer)
{
	bool success = m_FilledBuffers.try_enqueue(std::move(buffer));
	c2c_release_assert(success, "m_FilledBuffers.try_enqueue failed.");
}

void C2CNetworkClient::readerThread_Proc(void* opaque)
{
	try {
		static constexpr const size_t DROP_PACKETS_BUFFER_LENGTH = 1024 * 64;
		std::unique_ptr<std::uint8_t[]> dropPacketsBuffer(new std::uint8_t[DROP_PACKETS_BUFFER_LENGTH]);

		while (true) {
			// TODO: Luckily, I think our server code ensures that all write operations are an "atomic" operation
			// I.e. it writes the entire packet + header in the same operation
			// so technically, I think we wouldn't be able to connect at a time when only half of a packet has been written
			// I.e. we connect in the middle of a send operation, but that send operation at that time only went to the already connected sockets
			// So our socket doesn't get touched

			// NEW EDIT JUNE-4-2023: Basically, I mean that it won't happen where it has written the first 4 bytes of the packet header to 3 sockets, but then a new socket connects, and then it writes out the last 4 bytes of the header to all 4 connected sockets

			// We have to do 2 receive() calls to get the packet header & data
			// This is because how do we ask the client for a receiveBuffer of a specified length without first knowing the packet header which has the length!!??!
			// receive() is buffered unlike send() so this should be fast anyways

			C2CPacketHeader packetHeader;
			if (!m_Socket.receive(reinterpret_cast<std::uint8_t*>(&packetHeader.value), sizeof(std::uint64_t))) {
				break;
			}

			set_big_to_host(packetHeader.value);

			ReceiveBuffer receiveBuffer = m_GetReceiveBuffer(opaque, packetHeader);

			switch (receiveBuffer.options) {
			case ReceiveBufferOptions::UserProvided:
			{
				c2c_release_assert(receiveBuffer.buffer != nullptr, "receiveBuffer.buffer is nullptr even though ReceiveBufferOptions::UserProvided was specified for receiveBuffer.options");

				if (!m_Socket.receive(receiveBuffer.buffer, packetHeader.getLength())) {
					goto normal_exit;
				}

				m_ReceivedBuffer(opaque, packetHeader, receiveBuffer);
				break;
			}
			
			case ReceiveBufferOptions::NetworkProvided:
			{
				if (packetHeader.getLength() > RCV_BUFFER_MAX_NETWORKPROV_SIZE) {
					throw new std::runtime_error("coreopenc2c.C2CNetworkClient::readerThread_Proc failed: A network provided receive buffer may not exceed the maximum size");
				}

				std::uint8_t buffer[RCV_BUFFER_MAX_NETWORKPROV_SIZE];
				if (!m_Socket.receive(buffer, packetHeader.getLength())) {
					goto normal_exit;
				}

				receiveBuffer.buffer = buffer;
				m_ReceivedBuffer(opaque, packetHeader, receiveBuffer);
				break;
			}

			case ReceiveBufferOptions::Drop:
			{
				size_t remainingLength = packetHeader.getLength();
				while (remainingLength > 0) {
					const size_t numToRead = std::min<size_t>(remainingLength, DROP_PACKETS_BUFFER_LENGTH);
					if (!m_Socket.receive(dropPacketsBuffer.get(), numToRead)) {
						goto normal_exit;
					}

					remainingLength -= numToRead;
				}

				break;
			}

			default: 
			{
				c2c_debug_assert(false, "receiveBuffer.options is invalid");
				break;
			}
			}
		}

	normal_exit:
		m_ReaderStatus = ExitStatus("Reader Thread exited successfully", false);
	}
	catch (const std::exception& ex) {
		m_ReaderStatus = ExitStatus(std::format("Reader Thread exited with an error: {}", ex.what()), true);
	}
	catch (...) {
		m_ReaderStatus = ExitStatus("Reader Thread exited with an unknown error", true);
	}

	m_ThreadExited();
}

void C2CNetworkClient::writerThread_Proc()
{
	try {
		while (true) {
			WriteBuffer outboundBuffer;
			m_FilledBuffers.wait_dequeue(outboundBuffer);

			if (!outboundBuffer.isValid()) {
				break;
			}
			
			// Get the packet header for the packet we're sending out
			const C2CPacketHeader packetHeader(*outboundBuffer.getPacketHeaderValPtr());

			// Swap the actual packet header bytes we send out
			set_host_to_big(*outboundBuffer.getPacketHeaderValPtr());

			// Now send out the entire packet - header included - all in one big shot
			// Avoids an extra sys-call because send() is unbuffered (config)
			m_Socket.send(outboundBuffer.data.get(), packetHeader.getLength() + sizeof(std::uint64_t));

			bool success = m_UnfilledBuffers.try_enqueue(std::move(outboundBuffer));
			c2c_release_assert(success, "m_UnfilledBuffers.try_enqueue failed.");
		}

		m_WriterStatus = ExitStatus("Writer Thread exited successfully", false);
	}
	catch (const std::exception& ex) {
		m_WriterStatus = ExitStatus(std::format("Writer Thread exited with an error: {}", ex.what()), true);
	}
	catch (...) {
		m_WriterStatus = ExitStatus("Writer Thread exited with an unknown error", true);
	}

	m_ThreadExited();
}
