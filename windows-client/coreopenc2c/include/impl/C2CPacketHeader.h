#pragma once

#include "C2CPacketType.h"

#include <cstdint>

struct C2CPacketHeader {
	std::uint64_t value;

	C2CPacketHeader() : value(0) {

	}

	explicit C2CPacketHeader(std::uint64_t value) : value(value) {

	}

	C2CPacketHeader(C2CPacketType type, std::uint64_t length) : value((static_cast<std::uint64_t>(type) << 56) | length) {

	}

	inline constexpr const C2CPacketType getType() const noexcept {
		return static_cast<C2CPacketType>(value >> 56);
	}

	inline constexpr const std::uint64_t getLength() const noexcept {
		return (value & 0x00FFFFFFFFFFFFFFULL);
	}
};