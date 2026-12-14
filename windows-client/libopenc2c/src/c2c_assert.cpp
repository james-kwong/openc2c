#include "c2c_assert.h"

#include <Windows.h> // MessageBoxA
#include <cstdlib> // std::abort

void func_c2c_release_assert(bool condition, const char* message) {
	if (condition) {
		return;
	}

	int result = MessageBoxA(NULL, message, "OPENC2C ASSERTION FAILURE", MB_ICONERROR | MB_ABORTRETRYIGNORE | MB_DEFBUTTON1);
	if (result == IDRETRY) {
		__debugbreak();
		return;
	}

	// The default behavior for std::abort() on MSVC platforms is to display another message box, but this problem only occurs on Release builds.
	// So we technically could just call std::abort(), but the problem is in release builds, we wouldn't get a MessageBox like we normally would
	// If an assertion failed on a Debug build.
	// And of course, this function is trying to emulate an assert but for release builds, so we probably should show a MessageBox.
	std::abort();
}