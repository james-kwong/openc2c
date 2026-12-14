#pragma once

#include <winsock2.h>
#include <cstdint> // std::uint8_t
#include <cstddef> // std::size_t
#include <string>

// This class is just a thin wrapper over socket(). No extra thread safety is provided.
class Socket {
public:
	enum class ShutdownMode : int {
		Receive = 0,
		Send = 1,
		Both = 2
	};

public:
	// Creates a native Socket handle.
	Socket();

	// Closes a native Socket handle.
	~Socket();

	// Delete Copy & Copy Assignment
	Socket(const Socket&) = delete;
	Socket& operator=(const Socket&) = delete;

	// Delete Move & Move Assignment
	Socket(Socket&&) = delete;
	Socket& operator=(Socket&&) = delete;

public:
	// Passing true to enabled disables Nagle's algorithm
	void setTcpNoDelay(const bool enabled);

	void setSoSndBuf(const int sndBuf);

	void setRcvTimeO(const unsigned int ms);

	void setSndTimeO(const unsigned int ms);

	// Passing true to enabled disables dual stack mode (i.e, only IPv6 connections are accepted), whereas passing false enables Dual-Stack mode
	void setIPv6V6Only(const bool enabled);

public:
	// Connects to the specific host and port. May only ever be called once.
	void connect(const char* host, const char* port);

	void shutdown(ShutdownMode mode);

	// Receives count bytes from the socket into buffer
	bool receive(std::uint8_t* buffer, std::size_t count);

	// Sends count bytes from buffer into the socket
	void send(const std::uint8_t* buffer, std::size_t count);

private:
	struct WinsockStartup {
		WinsockStartup();
		~WinsockStartup();

		WinsockStartup(const WinsockStartup&) = delete;
		WinsockStartup& operator=(const WinsockStartup&) = delete;

		WinsockStartup(WinsockStartup&&) = delete;
		WinsockStartup& operator=(WinsockStartup&&) = delete;
	};

private:
	SOCKET m_Socket;

private:
	static std::string wsErrToStr(const int errorCode);
};
