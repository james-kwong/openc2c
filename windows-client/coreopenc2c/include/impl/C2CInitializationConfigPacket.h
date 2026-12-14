#pragma once

#include "C2CCodec.h"

#include <cstdint>

struct C2CInitializationConfigPacket {
	C2CCodec codec;

	std::int32_t width;
	std::int32_t height;
};