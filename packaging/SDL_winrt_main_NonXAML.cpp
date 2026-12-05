/*
 * Entry point para app UWP não-XAML usando SDL2.
 * Baseado em SDL_winrt_main_NonXAML.cpp (SDL, domínio público).
 * Precisa ser compilado com /ZW (C++/CX).
 */
#include "SDL_main.h"
#include <wrl.h>

#ifndef SDL_WINRT_METADATA_FILE_AVAILABLE
#ifndef __cplusplus_winrt
#error SDL_winrt_main_NonXAML.cpp must be compiled with /ZW
#endif
#endif

#ifdef _MSC_VER
#pragma warning(disable : 4447)
#pragma comment(lib, "runtimeobject.lib")
#endif

extern "C" int openttd_main(int argc, char * const argv[]);

extern "C" int SDL_main(int argc, char *argv[])
{
    return openttd_main(argc, argv);
}

int CALLBACK WinMain(HINSTANCE, HINSTANCE, LPSTR, int)
{
    return SDL_WinRTRunApp(SDL_main, NULL);
}
