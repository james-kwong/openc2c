#pragma once

#include "../../../libopenc2c/include/Socket.h"
#include "../../../readerwriterqueue/readerwriterqueue.h"
#include "C2CPacketHeader.h"
#include "C2CNetworkClientConfig.h"

#include <thread>
#include <cstdint>
#include <cstddef>
#include <utility> // std::move
#include <memory> // std::unique_ptr
#include <exception> // std::exception_ptr
#include <string>

class C2CNetworkClient {
public:
	static inline constexpr const std::size_t RCV_BUFFER_MAX_NETWORKPROV_SIZE = 256;

	enum class ReceiveBufferOptions : std::int32_t {
		UserProvided,
		NetworkProvided,
		Drop
	};

	// A buffer that is used to receive packet data (This buffer is provided by the client, or alternatively by the NetworkClient as requested)
	struct ReceiveBuffer {
		void* userData;
		std::uint8_t* buffer;

		ReceiveBufferOptions options;

		ReceiveBuffer(void* userData, std::uint8_t* buffer, ReceiveBufferOptions options) : userData(userData), buffer(buffer), options(options) {

		}
	};

	// A buffer that is provided by a C2CNetworkClient which the client uses to write data into, out to the network
	class WriteBuffer {
		friend class C2CNetworkClient;

		// Ensure that the start of data can write an std::uint64_t (the packet header value, not a C2CPacketHeader itself because that's not trivially copyable & its format is dependent)
		static_assert(__STDCPP_DEFAULT_NEW_ALIGNMENT__ >= alignof(std::uint64_t));

	public:
		// Delete copy constructors
		WriteBuffer(const WriteBuffer&) = delete;
		WriteBuffer& operator=(const WriteBuffer&) = delete;

		// Default move constructors
		WriteBuffer(WriteBuffer&&) = default;
		WriteBuffer& operator=(WriteBuffer&&) = default;

	public:
		// Returns a pointer to the writable section of this WriteBuffer
		// The return value is only safe to dereference if isValid() is true
		inline std::uint8_t* getWritableData() const noexcept {
			return data.get() + sizeof(std::uint64_t);
		}

		inline bool isValid() const noexcept {
			return data && capacity;
		}

	private:
		// Creates an invalid WriteBuffer
		inline WriteBuffer() : data(nullptr), capacity(0) {

		}

		inline explicit WriteBuffer(std::size_t capacity) : data(new std::uint8_t[capacity]), capacity(capacity) {

		}

	private:
		std::unique_ptr<std::uint8_t[]> data;
		std::size_t capacity; // Not the number of written elements in data; instead how many elements can be written into data

	private:
		inline std::uint64_t* getPacketHeaderValPtr() const noexcept {
			return reinterpret_cast<std::uint64_t*>(data.get());
		}

		inline void reset(const std::size_t newCapacity) {
			data.reset(new std::uint8_t[newCapacity]);
			capacity = newCapacity;
		}
	};

	// The exit status of a C2CNetworkClient method call
	struct ExitStatus {
		std::string message;
		bool hasError;

		ExitStatus(std::string message, bool hasError) : message(std::move(message)), hasError(hasError) {

		}
	};

public:
	// Return value: C2CNetworkClient::ReceiveBuffer 
	// Parameters: void* opaque, C2CPacketHeader header
	typedef ReceiveBuffer(*GetReceiveBuffer)(void*, C2CPacketHeader);

	// Return Value: void
	// Parameters: void* opaque, C2CPacketHeader header, C2CNetworkClient::ReceiveBuffer receiveBuffer 
	typedef void (*ReceivedBuffer)(void*, C2CPacketHeader, ReceiveBuffer);

	typedef void (*ThreadExited)();

public:
	C2CNetworkClient(C2CNetworkClientConfig config, GetReceiveBuffer getReceiveBuffer, ReceivedBuffer receivedBuffer, ThreadExited threadExited);
	~C2CNetworkClient();

	// Delete copy constructor & assignment
	C2CNetworkClient(const C2CNetworkClient&) = delete;
	C2CNetworkClient& operator=(const C2CNetworkClient&) = delete;

	// Delete move constructor & assignment
	C2CNetworkClient(C2CNetworkClient&&) = delete;
	C2CNetworkClient& operator=(C2CNetworkClient&&) = delete;

public:
	// Must be called from the main thread
	// A successful call to connect() must be the last call to connect() for this C2CNetworkClient object
	ExitStatus connect(const char* host, const char* port, void* opaque);

	// Must be called from the main thread
	// This method may only be called once.
	ExitStatus disconnect();

	// Must be called from the main thread
	WriteBuffer getWriteBuffer(C2CPacketHeader packetHeader);

	// Must be called from the main thread
	void write(WriteBuffer&& buffer);

private:
	Socket m_Socket;

	std::thread m_ReaderThread;
	std::thread m_WriterThread;

	ExitStatus m_ReaderStatus;
	ExitStatus m_WriterStatus;

	// Conceptually NetworkClient writing and VideoDecoder are the same thing.
	// They both are sent byte*, and it's processed on another queue, and very expensive/slow operations are done on the byte*'s before being returned
	// Because send could technically take a while, we could do the fixed-sized queue thing just like VideoDecoder but we have like 1024 packets here instead (cause technically,
	// say user clicking faster than send() can send data, then latency will build up)

	// Dequeued from the main thread, enqueued from thread #2
	moodycamel::ReaderWriterQueue<WriteBuffer> m_UnfilledBuffers;
	
	// Enqueued from the main thread, dequeued from thread #2
	moodycamel::BlockingReaderWriterQueue<WriteBuffer> m_FilledBuffers;

	// Config
	C2CNetworkClientConfig m_Config;

	// Events
	GetReceiveBuffer m_GetReceiveBuffer;
	ReceivedBuffer m_ReceivedBuffer;

	ThreadExited m_ThreadExited;

private:
	void readerThread_Proc(void* opaque);

	void writerThread_Proc();
};