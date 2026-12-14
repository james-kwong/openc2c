#pragma once

#ifdef NDEBUG

// Release mode; debug assert will NEVER run and the expression won't be evaluated (probably)
#define c2c_debug_assert(condition, message) ((void)0)

#else

// Debug mode; debug assert WILL run and the expression WILL be evaluated
#define c2c_debug_assert(condition, message) c2c_release_assert(condition, message)

#endif

#ifdef _MSC_VER

#define OPENC2C_FUNCTION __FUNCTION__

#else

#error Compiler is not supported

#endif

#define impl_c2c_stringify(x) impl_c2c_stringify2(x)
#define impl_c2c_stringify2(x) #x

// Whether you call this function from debug mode or release mode; This function will ALWAYS run, and its parameters will ALWAYS be evaluated
// Only works for string literals for the message parameter
#define c2c_release_assert(condition, message) func_c2c_release_assert(condition, message "\n\nFile: " __FILE__ "\nFunction: " OPENC2C_FUNCTION "\nLine: " impl_c2c_stringify(__LINE__))

void func_c2c_release_assert(bool condition, const char* message);