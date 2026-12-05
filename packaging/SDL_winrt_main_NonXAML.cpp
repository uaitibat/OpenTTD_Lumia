/*
 * Entry point para app UWP não-XAML usando SDL2 (C++/CX, compilado com /ZW).
 */
#include <wrl.h>
#include <fstream>
#include <string>

#include "SDL_main.h"
#include "SDL_winrtapp_direct3d.h"
#include "SDL_winrtapp_common.h"

using namespace Windows::ApplicationModel::Core;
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

int openttd_main(int argc, char **argv);

extern "C" int SDL_main(int argc, char *argv[])
{
    LogLine("SDL_main start");
    int r = openttd_main(argc, argv);
    LogLine("openttd_main returned");
    return r;
}

namespace OpenTTD {

public ref class App sealed : public IFrameworkViewSource
{
public:
    virtual IFrameworkView ^ CreateView()
    {
        LogLine("OpenTTD::App::CreateView");
        WINRT_SDLAppEntryPoint = SDL_main;
        return ref new SDL_WinRTApp();
    }
};

} // namespace OpenTTD
