#include "Socket.h"
#include "c2c_assert.h"

#include <stdexcept> // std::runtime_error
#include <ws2tcpip.h> // getaddrinfo
#include <Mstcpip.h>

#include <Windows.h> // Sigh... (MAKEWORD)

#include <utility> // std::to_underlying
#include <format>

// TODO: We may want to specify AF_INET if our system doesn't support IPv6
// For now, the client must support IPv6 (but the remote server doesn't have to, we use Dual-Stack sockets)

#define AI_CLIENT_FAMILY AF_INET6
#define AI_CLIENT_SOCKTYPE SOCK_STREAM
#define AI_CLIENT_PROTOCOL IPPROTO_TCP

Socket::Socket()
{
	static WinsockStartup startup;

	m_Socket = socket(AI_CLIENT_FAMILY, AI_CLIENT_SOCKTYPE, AI_CLIENT_PROTOCOL);

	if (m_Socket == INVALID_SOCKET) {
		throw std::runtime_error("libopenc2c.Socket::Socket failed: Could not create a socket");
	}

	// Set Dual-Stack mode
	setIPv6V6Only(false);
}

Socket::~Socket()
{
	closesocket(m_Socket);
}

void Socket::setTcpNoDelay(const bool enabled)
{
	const int noDelay = enabled;
	if (setsockopt(m_Socket, IPPROTO_TCP, TCP_NODELAY, reinterpret_cast<const char*>(&noDelay), sizeof(int)) != 0) {
		throw std::runtime_error("libopenc2c.Socket::setTcpNoDelay failed: setsockopt for TCP_NODELAY failed");
	}
}

void Socket::setSoSndBuf(const int sndBuf)
{
	if (setsockopt(m_Socket, SOL_SOCKET, SO_SNDBUF, reinterpret_cast<const char*>(&sndBuf), sizeof(int)) != 0) {
		throw std::runtime_error("libopenc2c.Socket::setSoSndBuf failed: setsockopt for SO_SNDBUF failed");
	}
}

void Socket::setRcvTimeO(const unsigned int ms)
{
	if (setsockopt(m_Socket, SOL_SOCKET, SO_RCVTIMEO, reinterpret_cast<const char*>(&ms), sizeof(unsigned int)) != 0) {
		throw std::runtime_error("libopenc2c.Socket::setRcvTimeO failed: setsockopt for SO_RCVTIMEO failed");
	}
}

void Socket::setSndTimeO(const unsigned int ms)
{
	if (setsockopt(m_Socket, SOL_SOCKET, SO_SNDTIMEO, reinterpret_cast<const char*>(&ms), sizeof(unsigned int)) != 0) {
		throw std::runtime_error("libopenc2c.Socket::setSndTimeO failed: setsockopt for SO_SNDTIMEO failed");
	}
}

void Socket::setIPv6V6Only(const bool enabled)
{
	const unsigned int ipv6Only = enabled;
	if (setsockopt(m_Socket, IPPROTO_IPV6, IPV6_V6ONLY, reinterpret_cast<const char*>(&ipv6Only), sizeof(unsigned int)) != 0) {
		throw std::runtime_error("libopenc2c.Socket::setIPv6V6Only failed: setsockopt for IPV6_V6ONLY failed");
	}
}

void Socket::connect(const char* host, const char* port)
{
	addrinfo hints;
	memset(&hints, 0, sizeof(addrinfo));

	hints.ai_family = AF_UNSPEC; // This means that AF_INET and AF_INET6 address families are accepted (see msdn)
	hints.ai_socktype = AI_CLIENT_SOCKTYPE;
	hints.ai_protocol = AI_CLIENT_PROTOCOL;

	addrinfo* addressInfoHead = nullptr;

	if (getaddrinfo(host, port, &hints, &addressInfoHead) != 0) {
		throw std::runtime_error("libopenc2c.Socket::connect failed: getaddrinfo failed");
	}

	bool didConnect = false;

	for (addrinfo* info = addressInfoHead; info != nullptr; info = info->ai_next) {
		const bool familyAccepted = (info->ai_family == AF_INET) || (info->ai_family == AF_INET6);

		if (familyAccepted && (info->ai_socktype == AI_CLIENT_SOCKTYPE) && (info->ai_protocol == AI_CLIENT_PROTOCOL)) {
			// ai_family is AF_INET or AF_INET6

			sockaddr_in6 ipv6Addr;

			const sockaddr* addr = info->ai_addr;
			size_t addrLen = info->ai_addrlen;

			if (info->ai_family == AF_INET) {
				// Converts IPv4 address stored in info->ai_addr into an IPv6 address

				c2c_release_assert(info->ai_addr->sa_family == AF_INET, "info->ai_family and info->ai_addr->sa_family are not the same (info->ai_addr->sa_family is not AF_INET as required)");

				const sockaddr_in* ipv4AddrPtr = reinterpret_cast<const sockaddr_in*>(info->ai_addr);

				SCOPE_ID scope = INETADDR_SCOPE_ID(info->ai_addr);

				IN6ADDR_SETV4MAPPED(&ipv6Addr, &ipv4AddrPtr->sin_addr, scope, ipv4AddrPtr->sin_port);

				addr = reinterpret_cast<const sockaddr*>(&ipv6Addr);
				addrLen = sizeof(sockaddr_in6);
			}

			if (::connect(m_Socket, addr, addrLen) == 0) {
				didConnect = true;
				break;
			}
		}
	}

	freeaddrinfo(addressInfoHead);

	if (!didConnect) {
		throw std::runtime_error("libopenc2c.Socket::connect failed: There were no valid and connectable addresses found");
	}
}

void Socket::shutdown(ShutdownMode mode)
{
	if (::shutdown(m_Socket, std::to_underlying(mode)) != 0) {
		throw std::runtime_error("libopenc2c.Socket::shutdown failed: shutdown failed");
	}
}

bool Socket::receive(std::uint8_t* buffer, std::size_t count)
{
	while (count > 0) {
		int bytesReceived = recv(m_Socket, reinterpret_cast<char*>(buffer), count, 0);

		if (bytesReceived == 0) {
			// Connection has been gracefully closed
			return false;
		}
		else if (bytesReceived == SOCKET_ERROR) {
			int errorCode = WSAGetLastError();
			std::string errorStr = Socket::wsErrToStr(errorCode);
			throw std::runtime_error(std::format("libopenc2c.Socket::receive failed: recv failed with error code {}, \"{}\".", errorCode, errorStr));
		}

		buffer += bytesReceived;
		count -= bytesReceived;
	}

	return true;
}

void Socket::send(const std::uint8_t* buffer, std::size_t count)
{
	while (count > 0) {
		int bytesSent = ::send(m_Socket, reinterpret_cast<const char*>(buffer), count, 0);

		if (bytesSent == SOCKET_ERROR) {
			int errorCode = WSAGetLastError();
			std::string errorStr = Socket::wsErrToStr(errorCode);
			throw std::runtime_error(std::format("libopenc2c.Socket::send failed: send failed with error code {}, \"{}\".", errorCode, errorStr));
		}

		buffer += bytesSent;
		count -= bytesSent;
	}
}

std::string Socket::wsErrToStr(const int errorCode)
{
	std::string result(255, '\0');
	
	const size_t numWritten = FormatMessageA(
		FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS, // The error code list is from the system, ignoring any type of printf like arguments
		NULL, // The error code list is from the system
		errorCode, // The error code
		0, // Let FormatMessage figure out the language
		result.data(), // The buffer FormatMessageA writes into
		255, // The size of the result buffer
		NULL // This parameter is ignored with FORMAT_MESSAGE_IGNORE_INSERTS
	);

	if (numWritten == 0) {
		return std::string("Unknown error");
	}

	result.resize(numWritten);
	return result;
}

Socket::WinsockStartup::WinsockStartup()
{
	WSADATA wsaData;
	if (WSAStartup(MAKEWORD(2, 2), &wsaData) != 0) {
		throw std::runtime_error("libopenc2c.Socket::WinsockStartup::WinsockStartup failed: WSAStartup failed");
	}
}

Socket::WinsockStartup::~WinsockStartup()
{
	WSACleanup();
}
