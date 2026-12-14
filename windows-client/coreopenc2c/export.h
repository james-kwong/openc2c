#pragma once

#ifdef COREOPENC2C_EXPORTS
#define COREOPENC2C_API __declspec(dllexport)
#else
#define COREOPENC2C_API __declspec(dllimport)
#endif