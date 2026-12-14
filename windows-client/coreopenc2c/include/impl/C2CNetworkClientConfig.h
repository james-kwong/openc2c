#pragma once

#include <cstdint>

struct C2CNetworkClientConfig {
	std::uint32_t sendTimeout;
	std::uint32_t receiveTimeout;
};