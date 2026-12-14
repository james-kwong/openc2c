#pragma once

#ifdef _MSC_VER

#define microlib_MSVC

#define microlib_forceinline __forceinline

#else

#error Compiler is not supported

#endif

#if _WIN32

#define microlib_WINDOWS

#else

#error Operating system is not supported

#endif