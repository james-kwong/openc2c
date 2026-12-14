#pragma once

#include "../export.h"
#include "impl/C2CContext.h"

// Frees data returned by C2CContext that is required to be deallocated by the caller
extern "C" COREOPENC2C_API void c2ccontext_free(void* ptr);

extern "C" COREOPENC2C_API C2CContext* c2ccontext_construct(C2CContext::ReceivedFrame receivedFrame, C2CContext::ThreadExited threadExited, C2CContext::PrepareVideoDecoder prepareVideoDecoder);

extern "C" COREOPENC2C_API C2CContext::ExitStatus c2ccontext_connect(C2CContext* context, const char* host, const char* port, C2CNetworkClientConfig networkClientConfig, C2CVideoDecoderConfig videoDecoderConfig);
extern "C" COREOPENC2C_API C2CContext::ExitStatus c2ccontext_disconnect(C2CContext * context);

extern "C" COREOPENC2C_API void c2ccontext_mouseMoved(C2CContext* context, float64_t x, float64_t y);
extern "C" COREOPENC2C_API void c2ccontext_mouseDown(C2CContext * context, float64_t x, float64_t y, C2CMouseButton mouseButton);
extern "C" COREOPENC2C_API void c2ccontext_mouseUp(C2CContext * context, float64_t x, float64_t y, C2CMouseButton mouseButton);
extern "C" COREOPENC2C_API void c2ccontext_mouseScroll(C2CContext * context, float64_t xOffset, float64_t yOffset);

extern "C" COREOPENC2C_API void c2ccontext_keyDown(C2CContext * context, C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength);
extern "C" COREOPENC2C_API void c2ccontext_keyUp(C2CContext * context, C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength);

extern "C" COREOPENC2C_API void c2ccontext_destruct(C2CContext* context);