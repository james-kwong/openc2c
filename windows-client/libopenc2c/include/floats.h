#pragma once

#include <limits>
#include <cstdint>
#include <bit>

#ifdef _MSC_VER

typedef float float32_t;
typedef double float64_t;

#else

#error Compiler is not supported

#endif

// Ensure float32_t and float64_t conform to IEE-754
static_assert(std::numeric_limits<float32_t>::is_iec559);
static_assert(std::numeric_limits<float64_t>::is_iec559);

// Ensure float32_t and float64_t are the correct sizes
static_assert(sizeof(float32_t) == 4);
static_assert(sizeof(float64_t) == 8);

// Extracts the std::uint32_t bitpattern from the specified float32_t f
constexpr std::uint32_t float32_extract_bitpattern(const float32_t f) {
	return std::bit_cast<std::uint32_t>(f);
}

// Extracts the std::uint64_t bitpattern from the specified float64_t f
constexpr std::uint64_t float64_extract_bitpattern(const float64_t f) {
	return std::bit_cast<std::uint64_t>(f);
}