/*
 * Entry point para app UWP não-XAML usando SDL2 (C++/CX, compilado com /ZW).
 *
 * Correções:
 *  - main() precisa chamar CoreApplication::Run(ref new App) num app UWP não-XAML.
 *  - Nunca chamar openttd_main(0, nullptr): GetOptData faz argv+1 e lê argv[0].
 */
#include <fstream>
#include <string>
#include <cstring>

#include "SDL_main.h"
#ifdef main
#undef main
#endif

#include <windows.h>
#include <wrl.h>
#include <roapi.h>
#include <appmodel.h>

using namespace Windows::ApplicationModel::Core;
using namespace Windows::Foundation;
using namespace Windows::Graphics::Display;
using namespace Windows::Storage;
using namespace Windows::UI::Core;

static bool AppendLogFile(const std::wstring &path, const char *s)
{
    HANDLE h = CreateFile2(path.c_str(), FILE_APPEND_DATA, FILE_SHARE_READ, OPEN_ALWAYS, nullptr);
    if (h == INVALID_HANDLE_VALUE) return false;

    DWORD written = 0;
    const char *line = s ? s : "";
    BOOL ok = WriteFile(h, line, (DWORD)std::strlen(line), &written, nullptr);
    const char nl = '\n';
    if (ok) ok = WriteFile(h, &nl, 1, &written, nullptr);
    CloseHandle(h);
    return ok != FALSE;
}

/* Fallback que não depende da ativação de Windows::Storage. */
static bool BootstrapLogLine(const char *s)
{
    UINT32 familyLength = 0;
    LONG rc = GetCurrentPackageFamilyName(&familyLength, nullptr);
    if (rc != ERROR_INSUFFICIENT_BUFFER || familyLength == 0) return false;

    std::wstring family(familyLength, L'\0');
    rc = GetCurrentPackageFamilyName(&familyLength, &family[0]);
    if (rc != ERROR_SUCCESS) return false;
    family.resize(familyLength - 1);

    DWORD localLength = GetEnvironmentVariableW(L"LOCALAPPDATA", nullptr, 0);
    if (localLength == 0) return false;
    std::wstring local(localLength, L'\0');
    DWORD copied = GetEnvironmentVariableW(L"LOCALAPPDATA", &local[0], localLength);
    if (copied == 0 || copied >= localLength) return false;
    local.resize(copied);

    std::wstring path = local + L"\\Packages\\" + family + L"\\LocalState\\openttd_lumia.log";
    return AppendLogFile(path, s);
}

static void LogLine(const char *s)
{
    OutputDebugStringA(s ? s : "");
    OutputDebugStringA("\n");

    try {
        auto folder = ApplicationData::Current->LocalFolder;
        std::wstring path(folder->Path->Data());
        path += L"\\openttd_lumia.log";
        if (!AppendLogFile(path, s)) {
            OutputDebugStringA("LogLine: LocalState write failed; trying package path fallback\n");
            BootstrapLogLine(s);
        }
    } catch (Platform::Exception ^e) {
        OutputDebugStringA("LogLine: ApplicationData activation failed: ");
        OutputDebugStringW(e->Message->Data());
        OutputDebugStringA("\n");
        BootstrapLogLine(s);
    } catch (...) {
        OutputDebugStringA("LogLine: unexpected native exception\n");
        BootstrapLogLine(s);
    }
}

int openttd_main(int argc, char ** const argv);

static std::wstring g_uwp_local_path;

extern "C" const wchar_t *OpenTTD_UWP_LocalPath()
{
    if (g_uwp_local_path.empty()) {
        try {
            g_uwp_local_path = ApplicationData::Current->LocalFolder->Path->Data();
        } catch (...) {
        }
    }
    return g_uwp_local_path.c_str();
}

extern "C" void OpenTTD_UWP_Log(const char *s) { LogLine(s); }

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

extern "C" int SDL_WinRTRunApp(SDL_main_func mainFunction, void *reserved);
void SaveToConfig();

[Platform::MTAThread]
int main(Platform::Array<Platform::String^>^ args)
{
    (void)args;
    LogLine("main entered");
    // Lumia 640: travar em paisagem antes de a SDL criar a janela.
    DisplayInformation::AutoRotationPreferences = DisplayOrientations::Landscape |
                                                 DisplayOrientations::LandscapeFlipped;
    LogLine("landscape locked");
    LogLine("entering SDL_WinRTRunApp");
    int result = SDL_WinRTRunApp(SDL_main, nullptr);
    LogLine("SDL_WinRTRunApp returned");
    SaveToConfig();
    LogLine("config saved");
    return result;
}
