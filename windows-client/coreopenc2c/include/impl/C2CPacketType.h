#pragma once

#include <cstdint>

enum class C2CPacketType : std::uint8_t {
	InitialConfig = 0,

	VideoFrame = 1,

	MouseMoved = 2,
	MouseDown = 3,
	MouseUp = 4,
	MouseScroll = 5, // currently represents mouse scrolling in lines (not pixels yet)

	KeyDown = 6,
	KeyUp = 7
};