/*
 * Entry point para app UWP não-XAML usando SDL2 (C++/CX, compilado com /ZW).
 */
#include <fstream>
#include <string>

#include "SDL_main.h"
#ifdef main
#undef main
#endif

using namespace Windows::ApplicationModel::Core;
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
    int r = openttd_main(argc, argv);
    LogLine("openttd_main returned");
    return r;
}

int main(Platform::Array<Platform::String^>^ args)
{
    (void)args;
    return 0;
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
        SDL_main(0, nullptr);
        LogLine("OpenTTD::App::Run finished");
    }
    virtual void Uninitialize()
    {
        LogLine("OpenTTD::App::Uninitialize");
    }
};

} // namespace OpenTTD
