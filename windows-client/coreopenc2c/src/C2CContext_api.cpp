#include "pch.h"
#include "include/C2CContext_api.h"

#include <stdlib.h> // free(void*)

void c2ccontext_free(void* ptr)
{
	free(ptr);
}

C2CContext* c2ccontext_construct(C2CContext::ReceivedFrame receivedFrame, C2CContext::ThreadExited threadExited, C2CContext::PrepareVideoDecoder prepareVideoDecoder)
{
	return new C2CContext(receivedFrame, threadExited, prepareVideoDecoder);
}

C2CContext::ExitStatus c2ccontext_connect(C2CContext* context, const char* host, const char* port, C2CNetworkClientConfig networkClientConfig, C2CVideoDecoderConfig videoDecoderConfig)
{
	return context->connect(host, port, networkClientConfig, videoDecoderConfig);
}

C2CContext::ExitStatus c2ccontext_disconnect(C2CContext* context)
{
	return context->disconnect();
}

// Mouse Events

void c2ccontext_mouseMoved(C2CContext* context, float64_t x, float64_t y)
{
	context->mouseMoved(x, y);
}

void c2ccontext_mouseDown(C2CContext* context, float64_t x, float64_t y, C2CMouseButton mouseButton)
{
	context->mouseDown(x, y, mouseButton);
}

void c2ccontext_mouseUp(C2CContext* context, float64_t x, float64_t y, C2CMouseButton mouseButton)
{
	context->mouseUp(x, y, mouseButton);
}

void c2ccontext_mouseScroll(C2CContext* context, float64_t xOffset, float64_t yOffset)
{
	context->mouseScroll(xOffset, yOffset);
}

// Key Events

void c2ccontext_keyDown(C2CContext* context, C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength)
{
	context->keyDown(key, keyName, keyNameLength);
}

void c2ccontext_keyUp(C2CContext* context, C2CKeyboardIndependentKey key, const char* keyName, std::size_t keyNameLength)
{
	context->keyUp(key, keyName, keyNameLength);
}

void c2ccontext_destruct(C2CContext* context)
{
	delete context;
}
