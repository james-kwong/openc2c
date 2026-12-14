#pragma once

#include <bit>
#include <type_traits>

template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
constexpr T host_to_big(const T n) noexcept {
	if constexpr (std::endian::native == std::endian::little) {
		return std::byteswap(n);
	}
	else {
		return n;
	}
}

template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
constexpr T big_to_host(const T n) noexcept {
	// Depends on host_to_big implementation swapping the bytes!
	return host_to_big(n);
}

template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
constexpr void set_host_to_big(T& n) noexcept {
	n = host_to_big(n);
}

template<class T, std::enable_if_t<std::is_integral_v<T>, int> = 0>
constexpr void set_big_to_host(T& n) noexcept {
	n = big_to_host(n);
}