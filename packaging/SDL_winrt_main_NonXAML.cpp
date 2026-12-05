/*
 * Entry point para app UWP não-XAML usando SDL2.
 * Baseado em SDL_winrt_main_NonXAML.cpp (SDL, domínio público).
 * Precisa ser compilado com /ZW (C++/CX).
 */
#include "SDL_main.h"
#include <wrl.h>
#include <fstream>
#include <string>
using namespace Windows::Storage;

static void LogLine(const char *s)
{
    try {
        auto folder = ApplicationData::Current->LocalFolder;
        std::wstring p(folder->Path->Data());
        p += L"\\openttd_lumia.log";
        std::ofstream f(p.c_str(), std::ios::app);
        f << s << std::endl;
    } catch (...) {
    }
}

#ifndef SDL_WINRT_METADATA_FILE_AVAILABLE
#ifndef __cplusplus_winrt
#error SDL_winrt_main_NonXAML.cpp must be compiled with /ZW
#endif
#endif

#ifdef _MSC_VER
#pragma warning(disable : 4447)
#pragma comment(lib, "runtimeobject.lib")
#endif

int openttd_main(int argc, char ** const argv);

extern "C" int SDL_main(int argc, char *argv[])
{
    LogLine("SDL_main start");
    int r = openttd_main(argc, argv);
    LogLine("openttd_main returned");
    return r;
}

int CALLBACK WinMain(HINSTANCE, HINSTANCE, LPSTR, int)
{
    LogLine("WinMain start");
    int r = SDL_WinRTRunApp(SDL_main, NULL);
    LogLine("SDL_WinRTRunApp returned");
    return r;
}
