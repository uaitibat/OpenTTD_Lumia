/*
 * Entry point para app UWP não-XAML usando SDL2 (C++/CX, compilado com /ZW).
 *
 * Correções:
 *  - main() precisa chamar CoreApplication::Run(ref new App) num app UWP não-XAML.
 *  - Nunca chamar openttd_main(0, nullptr): GetOptData faz argv+1 e lê argv[0].
 */
#include <fstream>
#include <string>

#include "SDL_main.h"
#ifdef main
#undef main
#endif

#include <windows.h>
#include <wrl.h>
#include <roapi.h>

using namespace Windows::ApplicationModel::Core;
using namespace Windows::Foundation;
using namespace Windows::Storage;
using namespace Windows::UI::Core;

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

int openttd_main(int argc, char ** const argv);

extern "C" int SDL_main(int argc, char *argv[])
{
    LogLine("SDL_main start");

    /* OpenTTD faz GetOptData(argc - 1, argv + 1, ...) e lê argv[0].
     * Sem pelo menos 1 argumento válido (nome do programa) o app crasha. */
    if (argc <= 0 || argv == nullptr) {
        static char progName[] = "openttd.exe";
        char *fallbackArgv[] = { progName, nullptr };
        argc = 1;
        argv = fallbackArgv;
    }

    int r = openttd_main(argc, argv);
    LogLine("openttd_main returned");
    return r;
}

namespace OpenTTD {

public ref class App sealed : public IFrameworkViewSource, public IFrameworkView
{
public:
    // IFrameworkViewSource
    virtual IFrameworkView ^ CreateView()
    {
        LogLine("OpenTTD::App::CreateView");
        return this;
    }

    // IFrameworkView
    virtual void Initialize(CoreApplicationView ^ applicationView)
    {
        LogLine("OpenTTD::App::Initialize");
    }
    virtual void SetWindow(CoreWindow ^ window)
    {
        LogLine("OpenTTD::App::SetWindow");
        window->Activate();
    }
    virtual void Load(Platform::String ^ entryPoint)
    {
        LogLine("OpenTTD::App::Load");
    }
    virtual void Run()
    {
        LogLine("OpenTTD::App::Run");

        static char progName[] = "openttd.exe";
        char *argv[] = { progName, nullptr };
        SDL_SetMainReady();
        SDL_main(1, argv);

        LogLine("OpenTTD::App::Run finished");
    }
    virtual void Uninitialize()
    {
        LogLine("OpenTTD::App::Uninitialize");
    }
};

} // namespace OpenTTD

[Platform::MTAThread]
int main(Platform::Array<Platform::String^>^ args)
{
    (void)args;
    LogLine("main start");

    /* App UWP não-XAML: iniciar Windows Runtime e rodar o app. */
    Windows::Foundation::Initialize(RO_INIT_MULTITHREADED);
    CoreApplication::Run(ref new OpenTTD::App());

    LogLine("main end");
    return 0;
}
