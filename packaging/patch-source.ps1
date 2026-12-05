$ErrorActionPreference = "Stop"

$path = "openttd/CMakeLists.txt"
$c = Get-Content $path -Raw

# UWP (WINAPI_FAMILY_APP) não tem winmm/imm32. Mantém só ws2_32.
$c = $c.Replace("        ws2_32`r`n        winmm`r`n        imm32`r`n", "        ws2_32`r`n")
$c = $c.Replace("        ws2_32`n        winmm`n        imm32`n", "        ws2_32`n")

# Não injetar o manifesto desktop de DPI dentro do binário UWP.
$c = $c.Replace("if(MSVC)`r`n    # Add DPI manifest", "if(MSVC AND NOT WINDOWS_STORE)`r`n    # Add DPI manifest")
$c = $c.Replace("if(MSVC)`n    # Add DPI manifest", "if(MSVC AND NOT WINDOWS_STORE)`n    # Add DPI manifest")

# Garante a partição de API UWP / Windows 10.
$old = "if(WIN32)`r`n    add_definitions(`r`n        -DUNICODE"
$new = "if(WIN32)`r`n    if(WINDOWS_STORE)`r`n        add_definitions(-DWINAPI_FAMILY=WINAPI_FAMILY_APP -D_WIN32_WINNT=0x0A00)`r`n    endif()`r`n    add_definitions(`r`n        -DUNICODE"
$c = $c.Replace($old, $new)
$old = "if(WIN32)`n    add_definitions(`n        -DUNICODE"
$new = "if(WIN32)`n    if(WINDOWS_STORE)`n        add_definitions(-DWINAPI_FAMILY=WINAPI_FAMILY_APP -D_WIN32_WINNT=0x0A00)`n    endif()`n    add_definitions(`n        -DUNICODE"
$c = $c.Replace($old, $new)

# Uniscribe (usp10) não está disponível no UWP
$c = $c.Replace("        -DWITH_UNISCRIBE`n", "")
$c = $c.Replace("        -DWITH_UNISCRIBE`r`n", "")

# SDL2 no UWP + entrypoint C++/CX
$sdlFind = @"
if(WINDOWS_STORE)
    find_package(SDL2 CONFIG REQUIRED)
    if(TARGET SDL2::SDL2-static AND NOT TARGET SDL2::SDL2)
        add_library(SDL2::SDL2 ALIAS SDL2::SDL2-static)
    endif()
endif()

"@
$c = $c.Replace("find_package(LZO)`n", "find_package(LZO)`n" + $sdlFind)
$c = $c.Replace("find_package(LZO)`r`n", "find_package(LZO)`r`n" + $sdlFind.Replace("`n", "`r`n"))

$sdlMain = @"
if(WINDOWS_STORE)
    set(_ottd_sdlmain "`${CMAKE_SOURCE_DIR}/../packaging/SDL_winrt_main_NonXAML.cpp")
    target_sources(openttd PRIVATE "`${_ottd_sdlmain}")
    set_source_files_properties("`${_ottd_sdlmain}" PROPERTIES COMPILE_FLAGS "/ZW")
    target_link_libraries(openttd runtimeobject)
endif()

"@
$c = $c.Replace("add_dependencies(openttd`n    find_version)", $sdlMain + "add_dependencies(openttd`n    find_version)")
$c = $c.Replace("add_dependencies(openttd`r`n    find_version)", $sdlMain.Replace("`n", "`r`n") + "add_dependencies(openttd`r`n    find_version)")

# Evita WinMain duplicado (o SDL fornece o WinMain)
$c = $c.Replace("int APIENTRY WinMain(HINSTANCE hInstance", "int APIENTRY OTTDWinMain(HINSTANCE hInstance")
$wmain = "openttd/src/os/windows/win32.cpp"
$wm = Get-Content $wmain -Raw
$wm = $wm.Replace("int APIENTRY WinMain(HINSTANCE hInstance", "int APIENTRY OTTDWinMain(HINSTANCE hInstance")
Set-Content -Path $wmain -Value $wm -NoNewline

Set-Content -Path $path -Value $c -NoNewline

# stdafx.h: forçar APIs Windows 10 (evita group_filter incompleto no ws2tcpip.h UWP)
$h = "openttd/src/stdafx.h"
$s = Get-Content $h -Raw
$s = $s -replace '(?m)^#\tdefine NTDDI_VERSION NTDDI_WINXP.*$', "#`tdefine NTDDI_VERSION NTDDI_WIN10 // Windows 10"
$s = $s -replace '(?m)^#\tdefine _WIN32_WINNT 0x501.*$', "#`tdefine _WIN32_WINNT 0x0A00 // Windows 10"
$s = $s -replace '(?m)^#\tdefine _WIN32_WINDOWS 0x501.*$', "#`tdefine _WIN32_WINDOWS 0x0A00 // Windows 10"
$s = $s -replace '(?m)^#\tdefine WINVER 0x0501.*$', "#`tdefine WINVER 0x0A00 // Windows 10"
Set-Content -Path $h -Value $s -NoNewline

# DirectMusic / win32 MIDI não existem no UWP
$m = "openttd/src/music/CMakeLists.txt"
$mc = Get-Content $m -Raw
$mc = $mc.Replace("        CONDITION WIN32`n", "        CONDITION WIN32 AND NOT WINDOWS_STORE`n")
$mc = $mc.Replace("        CONDITION WIN32`r`n", "        CONDITION WIN32 AND NOT WINDOWS_STORE`r`n")
Set-Content -Path $m -Value $mc -NoNewline

# Stubs para APIs desktop ausentes no UWP (win32.cpp)
$w = "openttd/src/os/windows/win32.cpp"
$wc = Get-Content $w -Raw
$stub = @"
#define GetModuleHandle(lp) ((HMODULE)nullptr)
#define GetVersion() ((DWORD)0x0A00)
#define GetClipboardData(u) ((HANDLE)nullptr)
#define OpenClipboard(h) ((BOOL)TRUE)
#define CloseClipboard() ((BOOL)TRUE)
#define IsClipboardFormatAvailable(f) (FALSE)
#define SHGetFolderPath(h, c, t, f, p) ((HRESULT)E_FAIL)
#define MessageBox(h, t, c, fl) ((int)0)
#define GetActiveWindow() ((HWND)nullptr)
#define LoadLibrary(n) ((HMODULE)nullptr)
#define ShellExecute(h, o, f, p, d, c) ((HINSTANCE)nullptr)
#define ShowCursor(b) ((int)0)
#define ReleaseCapture() ((BOOL)FALSE)
#define DialogBox(i, t, h, f) ((INT_PTR)0)
#define SetDlgItemText(h, i, s) ((BOOL)FALSE)
#define SendDlgItemMessage(h, i, m, w, l) ((LRESULT)0)
#define GetStockObject(o) ((HGDIOBJ)nullptr)
#define timeBeginPeriod(p) ((UINT)0)
#define timeEndPeriod(p) ((UINT)0)
#define GetLogicalDriveStrings(n, p) ((DWORD)0)
#ifndef SEM_FAILCRITICALERRORS
#define SEM_FAILCRITICALERRORS 0x0001
#endif
#ifndef CSIDL_PERSONAL
#define CSIDL_PERSONAL 5
#endif
#ifndef CSIDL_COMMON_DOCUMENTS
#define CSIDL_COMMON_DOCUMENTS 0x002e
#endif
#ifndef SHGFP_TYPE_CURRENT
#define SHGFP_TYPE_CURRENT 0
#endif
#ifndef CF_UNICODETEXT
#define CF_UNICODETEXT 13
#endif

"@
$wc = $wc.Replace("#include <windows.h>`n", "#include <windows.h>`n" + $stub)
$wc = $wc.Replace("#include <windows.h>`r`n", "#include <windows.h>`r`n" + $stub)
Set-Content -Path $w -Value $wc -NoNewline

# string_uniscribe.cpp fora do build UWP (usp10 indisponível)
$o = "openttd/src/os/windows/CMakeLists.txt"
$oc = Get-Content $o -Raw
$oldBlock = @"
add_files(
    crashlog_win.cpp
    font_win32.cpp
    font_win32.h
    string_uniscribe.cpp
    string_uniscribe.h
    win32.cpp
    win32.h
    CONDITION WIN32
)
"@
$newBlock = @"
add_files(
    win32.cpp
    win32.h
    CONDITION WIN32
)

add_files(
    crashlog_win.cpp
    font_win32.cpp
    font_win32.h
    string_uniscribe.cpp
    string_uniscribe.h
    CONDITION WIN32 AND NOT WINDOWS_STORE
)
"@
$oc = $oc.Replace($oldBlock, $newBlock)
$oc = $oc.Replace($oldBlock.Replace("`n", "`r`n"), $newBlock.Replace("`n", "`r`n"))
Set-Content -Path $o -Value $oc -NoNewline

# Drivers de video desktop (OpenGL / Win32) fora do UWP
$v = "openttd/src/video/CMakeLists.txt"
$vc = Get-Content $v -Raw
$vc = $vc.Replace("        CONDITION OPENGL_FOUND`n", "        CONDITION OPENGL_FOUND AND NOT WINDOWS_STORE`n")
$vc = $vc.Replace("        CONDITION OPENGL_FOUND`r`n", "        CONDITION OPENGL_FOUND AND NOT WINDOWS_STORE`r`n")
$vc = $vc.Replace("        CONDITION WIN32`n", "        CONDITION WIN32 AND NOT WINDOWS_STORE`n")
$vc = $vc.Replace("        CONDITION WIN32`r`n", "        CONDITION WIN32 AND NOT WINDOWS_STORE`r`n")
$vc = $vc.Replace("        CONDITION SDL2_FOUND AND OPENGL_FOUND`n", "        CONDITION SDL2_FOUND AND OPENGL_FOUND AND NOT WINDOWS_STORE`n")
$vc = $vc.Replace("        CONDITION SDL2_FOUND AND OPENGL_FOUND`r`n", "        CONDITION SDL2_FOUND AND OPENGL_FOUND AND NOT WINDOWS_STORE`r`n")
Set-Content -Path $v -Value $vc -NoNewline

# Áudio waveout (winmm) fora do UWP
$snd = "openttd/src/sound/CMakeLists.txt"
$sc = Get-Content $snd -Raw
$sc = $sc.Replace("        CONDITION WIN32`n", "        CONDITION WIN32 AND NOT WINDOWS_STORE`n")
$sc = $sc.Replace("        CONDITION WIN32`r`n", "        CONDITION WIN32 AND NOT WINDOWS_STORE`r`n")
$sc = $sc.Replace("        CONDITION WIN32 AND XAUDIO2_FOUND`n", "        CONDITION WIN32 AND XAUDIO2_FOUND AND NOT WINDOWS_STORE`n")
$sc = $sc.Replace("        CONDITION WIN32 AND XAUDIO2_FOUND`r`n", "        CONDITION WIN32 AND XAUDIO2_FOUND AND NOT WINDOWS_STORE`r`n")
Set-Content -Path $snd -Value $sc -NoNewline

# CreateFile -> CreateFile2 (API UWP) em fios.cpp
$f = "openttd/src/fios.cpp"
$fc = Get-Content $f -Raw
$fc = $fc.Replace("CreateFile(OTTD2FS(filename.c_str()), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0, nullptr)", "CreateFile2(OTTD2FS(filename.c_str()), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, OPEN_EXISTING, nullptr)")
Set-Content -Path $f -Value $fc -NoNewline

# SHFileOperation (shell desktop) em ini.cpp
$i = "openttd/src/ini.cpp"
$ic = Get-Content $i -Raw
$istub = @"
#define SHFileOperation(p) ((int)0)
struct SHFILEOPSTRUCTW_OTTD {
    HWND hwnd;
    UINT wFunc;
    LPCWSTR pFrom;
    LPCWSTR pTo;
    WORD fFlags;
    BOOL fAnyOperationsAborted;
    LPVOID hNameMappings;
    LPCWSTR lpszProgressTitle;
};
#define SHFILEOPSTRUCT SHFILEOPSTRUCTW_OTTD
#ifndef FO_MOVE
#define FO_MOVE 0x0001
#endif
#ifndef FOF_NOCONFIRMATION
#define FOF_NOCONFIRMATION 0x0010
#endif
#ifndef FOF_NOCONFIRMMKDIR
#define FOF_NOCONFIRMMKDIR 0x0200
#endif
#ifndef FOF_NOERRORUI
#define FOF_NOERRORUI 0x0400
#endif
#ifndef FOF_SILENT
#define FOF_SILENT 0x0004
#endif

"@
$ic = $ic.Replace("# include <shellapi.h>", "# include <shellapi.h>`n" + $istub)
Set-Content -Path $i -Value $ic -NoNewline

# Stubs dos símbolos que ficaram órfãos ao excluir crashlog/font/win32 no UWP
$stubSrc = @'
#include "../../stdafx.h"
#include "../../crashlog.h"
#include "../../fontcache.h"

class MissingGlyphSearcher;
bool _window_maximize = false;
bool _dedicated_forks = false;

void CrashLog::InitialiseCrashLog() {}
void CrashLog::InitThread() {}
void LoadWin32Font(FontSize) {}
bool SetFallbackFont(FreeTypeSettings *, const char *, int, MissingGlyphSearcher *) { return false; }
'@
Set-Content -Path "openttd/src/os/windows/uwp_stubs.cpp" -Value $stubSrc -NoNewline
$oc = $oc.Replace("    win32.cpp`n    win32.h", "    win32.cpp`n    win32.h`n    uwp_stubs.cpp")
$oc = $oc.Replace("    win32.cpp`r`n    win32.h", "    win32.cpp`r`n    win32.h`r`n    uwp_stubs.cpp")
Set-Content -Path $o -Value $oc -NoNewline

Write-Host "Patch aplicado. winmm/imm32 removidos: $(-not $c.Contains('        imm32'))"
Write-Host "sound win32 fora: $($sc.Contains('NOT WINDOWS_STORE'))"
Write-Host "video desktop fora: $($vc.Contains('NOT WINDOWS_STORE'))"
Write-Host "uniscribe fora: $($oc.Contains('NOT WINDOWS_STORE'))"
Write-Host "stubs UWP em win32.cpp: $($wc.Contains('WINDOWS_STORE'))"
Write-Host "dmusic desabilitado: $($mc.Contains('NOT WINDOWS_STORE'))"
Write-Host "stdafx.h NTDDI_WIN10: $($s.Contains('NTDDI_WIN10'))"


# APIs de console desktop não são implementadas pelo contrato UWP no Windows 10 Mobile.
# Remove CreateConsole (inclui GetConsoleScreenBufferInfo/SetConsoleScreenBufferSize).
$w = "openttd/src/os/windows/win32.cpp"
$wc = Get-Content $w -Raw
$consolePattern = '(?s)void CreateConsole\(\)\s*\{.*?(?=\r?\n/\*\*\s*Temporary pointer to get the help message)'
if ($wc -notmatch $consolePattern) { throw "CreateConsole não encontrado para patch UWP" }
$wc = [regex]::Replace($wc, $consolePattern, "void CreateConsole() {}")
Set-Content -Path $w -Value $wc -NoNewline

# O driver dedicado usa SetConsoleTitleW; não é suportado em UWP/Windows Mobile.
$v = "openttd/src/video/CMakeLists.txt"
$vc = Get-Content $v -Raw
$dedicatedPattern = '(?s)add_files\(\s*dedicated_v\.cpp\s+dedicated_v\.h\s+null_v\.cpp\s+null_v\.h\s+video_driver\.cpp\s+video_driver\.hpp\s*\)'
$dedicatedReplacement = @"
add_files(
    dedicated_v.cpp
    dedicated_v.h
    CONDITION NOT WINDOWS_STORE
)

add_files(
    null_v.cpp
    null_v.h
    video_driver.cpp
    video_driver.hpp
)
"@
if ($vc -notmatch $dedicatedPattern) { throw "Bloco de video dedicado não encontrado para patch UWP" }
$vc = [regex]::Replace($vc, $dedicatedPattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $dedicatedReplacement.TrimEnd() })
Set-Content -Path $v -Value $vc -NoNewline


# Instrumenta as fases de openttd_main no pacote UWP para identificar fechamentos precoces.
$o = "openttd/src/openttd.cpp"
$oc = Get-Content $o -Raw
$nl = [Environment]::NewLine
$decl = 'extern "C" void OpenTTD_UWP_Log(const char *);' + $nl + $nl
$signature = "int openttd_main(int argc, char *argv[])" + $nl + "{"
if (-not $oc.Contains($signature)) { throw "openttd_main não encontrado para diagnóstico" }
$oc = $oc.Replace($signature, $decl + $signature + $nl + '    OpenTTD_UWP_Log("openttd_main entered");')

function Add-LogAround([string]$source, [string]$needle, [string]$label) {
    $pattern = '(?m)^([ \t]*)' + [regex]::Escape($needle) + '\r?
    if (-not [regex]::IsMatch($source, $pattern)) { throw "Marco OpenTTD não encontrado como linha inteira: $needle" }
    $replacement = '$1OpenTTD_UWP_Log("before ' + $label + '");' + $nl + '$1' + $needle + $nl + '$1OpenTTD_UWP_Log("after ' + $label + '");'
    return [regex]::Replace($source, $pattern, $replacement, 1)
}
$oc = Add-LogAround $oc "LoadFromConfig(true);" "LoadFromConfig"
$oc = Add-LogAround $oc "InitializeLanguagePacks();" "InitializeLanguagePacks"
$oc = Add-LogAround $oc "InitFreeType(false);" "InitFreeType"
$oc = Add-LogAround $oc "InitWindowSystem();" "InitWindowSystem"
$oc = Add-LogAround $oc 'DEBUG(misc, 1, "Loading blitter...");' "blitter selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(videodriver, Driver::DT_VIDEO);" "video driver selection"
$networkPattern = '(?m)^([ \t]*)NetworkStartUp\(\); // initialize network-core\r?
if (-not [regex]::IsMatch($oc, $networkPattern)) { throw "NetworkStartUp marker not found" }
$networkReplacement = '$1OpenTTD_UWP_Log("before NetworkStartUp");' + $nl + '$1NetworkStartUp(); // initialize network-core' + $nl + '$1OpenTTD_UWP_Log("after NetworkStartUp");'
$oc = [regex]::Replace($oc, $networkPattern, $networkReplacement, 1)
$bootstrapPattern = '(?m)^([ \t]*)if \(!HandleBootstrap\(\)\) \{\r?
if (-not [regex]::IsMatch($oc, $bootstrapPattern)) { throw "HandleBootstrap marker not found" }
$oc = [regex]::Replace($oc, $bootstrapPattern, '$1OpenTTD_UWP_Log("before HandleBootstrap");' + $nl + '$1if (!HandleBootstrap()) {', 1)
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(sounddriver, Driver::DT_SOUND);" "sound driver selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(musicdriver, Driver::DT_MUSIC);" "music driver selection"
$oc = Add-LogAround $oc "LoadIntroGame(false);" "LoadIntroGame"
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->MainLoop();" "VideoDriver MainLoop"
Set-Content -Path $o -Value $oc -NoNewline

    if (-not [regex]::IsMatch($source, $pattern)) { throw "Marco OpenTTD não encontrado como linha inteira: $needle" }
    $replacement = '$1OpenTTD_UWP_Log("before ' + $label + '");' + $nl + '$1' + $needle + $nl + '$1OpenTTD_UWP_Log("after ' + $label + '");'
    return [regex]::Replace($source, $pattern, $replacement, 1)
}
$oc = Add-LogAround $oc "LoadFromConfig(true);" "LoadFromConfig"
$oc = Add-LogAround $oc "InitializeLanguagePacks();" "InitializeLanguagePacks"
$oc = Add-LogAround $oc "InitFreeType(false);" "InitFreeType"
$oc = Add-LogAround $oc "InitWindowSystem();" "InitWindowSystem"
$oc = Add-LogAround $oc 'DEBUG(misc, 1, "Loading blitter...");' "blitter selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(videodriver, Driver::DT_VIDEO);" "video driver selection"
$networkPattern = '(?m)^([ \t]*)NetworkStartUp\(\); // initialize network-core$'
if (-not [regex]::IsMatch($oc, $networkPattern)) { throw "NetworkStartUp marker not found" }
$networkReplacement = '$1OpenTTD_UWP_Log("before NetworkStartUp");' + $nl + '$1NetworkStartUp(); // initialize network-core' + $nl + '$1OpenTTD_UWP_Log("after NetworkStartUp");'
$oc = [regex]::Replace($oc, $networkPattern, $networkReplacement, 1)
$bootstrapPattern = '(?m)^([ \t]*)if \(!HandleBootstrap\(\)\) \{$'
if (-not [regex]::IsMatch($oc, $bootstrapPattern)) { throw "HandleBootstrap marker not found" }
$oc = [regex]::Replace($oc, $bootstrapPattern, '$1OpenTTD_UWP_Log("before HandleBootstrap");' + $nl + '$1if (!HandleBootstrap()) {', 1)
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(sounddriver, Driver::DT_SOUND);" "sound driver selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(musicdriver, Driver::DT_MUSIC);" "music driver selection"
$oc = Add-LogAround $oc "LoadIntroGame(false);" "LoadIntroGame"
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->MainLoop();" "VideoDriver MainLoop"
Set-Content -Path $o -Value $oc -NoNewline

if (-not [regex]::IsMatch($oc, $networkPattern)) { throw "NetworkStartUp marker not found" }
$networkReplacement = '$1OpenTTD_UWP_Log("before NetworkStartUp");' + $nl + '$1NetworkStartUp(); // initialize network-core' + $nl + '$1OpenTTD_UWP_Log("after NetworkStartUp");'
$oc = [regex]::Replace($oc, $networkPattern, $networkReplacement, 1)
$bootstrapPattern = '(?m)^([ \t]*)if \(!HandleBootstrap\(\)\) \{$'
if (-not [regex]::IsMatch($oc, $bootstrapPattern)) { throw "HandleBootstrap marker not found" }
$oc = [regex]::Replace($oc, $bootstrapPattern, '$1OpenTTD_UWP_Log("before HandleBootstrap");' + $nl + '$1if (!HandleBootstrap()) {', 1)
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(sounddriver, Driver::DT_SOUND);" "sound driver selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(musicdriver, Driver::DT_MUSIC);" "music driver selection"
$oc = Add-LogAround $oc "LoadIntroGame(false);" "LoadIntroGame"
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->MainLoop();" "VideoDriver MainLoop"
Set-Content -Path $o -Value $oc -NoNewline

    if (-not [regex]::IsMatch($source, $pattern)) { throw "Marco OpenTTD não encontrado como linha inteira: $needle" }
    $replacement = '$1OpenTTD_UWP_Log("before ' + $label + '");' + $nl + '$1' + $needle + $nl + '$1OpenTTD_UWP_Log("after ' + $label + '");'
    return [regex]::Replace($source, $pattern, $replacement, 1)
}
$oc = Add-LogAround $oc "LoadFromConfig(true);" "LoadFromConfig"
$oc = Add-LogAround $oc "InitializeLanguagePacks();" "InitializeLanguagePacks"
$oc = Add-LogAround $oc "InitFreeType(false);" "InitFreeType"
$oc = Add-LogAround $oc "InitWindowSystem();" "InitWindowSystem"
$oc = Add-LogAround $oc 'DEBUG(misc, 1, "Loading blitter...");' "blitter selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(videodriver, Driver::DT_VIDEO);" "video driver selection"
$networkPattern = '(?m)^([ \t]*)NetworkStartUp\(\); // initialize network-core$'
if (-not [regex]::IsMatch($oc, $networkPattern)) { throw "NetworkStartUp marker not found" }
$networkReplacement = '$1OpenTTD_UWP_Log("before NetworkStartUp");' + $nl + '$1NetworkStartUp(); // initialize network-core' + $nl + '$1OpenTTD_UWP_Log("after NetworkStartUp");'
$oc = [regex]::Replace($oc, $networkPattern, $networkReplacement, 1)
$bootstrapPattern = '(?m)^([ \t]*)if \(!HandleBootstrap\(\)\) \{$'
if (-not [regex]::IsMatch($oc, $bootstrapPattern)) { throw "HandleBootstrap marker not found" }
$oc = [regex]::Replace($oc, $bootstrapPattern, '$1OpenTTD_UWP_Log("before HandleBootstrap");' + $nl + '$1if (!HandleBootstrap()) {', 1)
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(sounddriver, Driver::DT_SOUND);" "sound driver selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(musicdriver, Driver::DT_MUSIC);" "music driver selection"
$oc = Add-LogAround $oc "LoadIntroGame(false);" "LoadIntroGame"
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->MainLoop();" "VideoDriver MainLoop"
Set-Content -Path $o -Value $oc -NoNewline

if (-not [regex]::IsMatch($oc, $bootstrapPattern)) { throw "HandleBootstrap marker not found" }
$oc = [regex]::Replace($oc, $bootstrapPattern, '$1OpenTTD_UWP_Log("before HandleBootstrap");' + $nl + '$1if (!HandleBootstrap()) {', 1)
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(sounddriver, Driver::DT_SOUND);" "sound driver selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(musicdriver, Driver::DT_MUSIC);" "music driver selection"
$oc = Add-LogAround $oc "LoadIntroGame(false);" "LoadIntroGame"
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->MainLoop();" "VideoDriver MainLoop"
Set-Content -Path $o -Value $oc -NoNewline

    if (-not [regex]::IsMatch($source, $pattern)) { throw "Marco OpenTTD não encontrado como linha inteira: $needle" }
    $replacement = '$1OpenTTD_UWP_Log("before ' + $label + '");' + $nl + '$1' + $needle + $nl + '$1OpenTTD_UWP_Log("after ' + $label + '");'
    return [regex]::Replace($source, $pattern, $replacement, 1)
}
$oc = Add-LogAround $oc "LoadFromConfig(true);" "LoadFromConfig"
$oc = Add-LogAround $oc "InitializeLanguagePacks();" "InitializeLanguagePacks"
$oc = Add-LogAround $oc "InitFreeType(false);" "InitFreeType"
$oc = Add-LogAround $oc "InitWindowSystem();" "InitWindowSystem"
$oc = Add-LogAround $oc 'DEBUG(misc, 1, "Loading blitter...");' "blitter selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(videodriver, Driver::DT_VIDEO);" "video driver selection"
$networkPattern = '(?m)^([ \t]*)NetworkStartUp\(\); // initialize network-core$'
if (-not [regex]::IsMatch($oc, $networkPattern)) { throw "NetworkStartUp marker not found" }
$networkReplacement = '$1OpenTTD_UWP_Log("before NetworkStartUp");' + $nl + '$1NetworkStartUp(); // initialize network-core' + $nl + '$1OpenTTD_UWP_Log("after NetworkStartUp");'
$oc = [regex]::Replace($oc, $networkPattern, $networkReplacement, 1)
$bootstrapPattern = '(?m)^([ \t]*)if \(!HandleBootstrap\(\)\) \{$'
if (-not [regex]::IsMatch($oc, $bootstrapPattern)) { throw "HandleBootstrap marker not found" }
$oc = [regex]::Replace($oc, $bootstrapPattern, '$1OpenTTD_UWP_Log("before HandleBootstrap");' + $nl + '$1if (!HandleBootstrap()) {', 1)
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(sounddriver, Driver::DT_SOUND);" "sound driver selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(musicdriver, Driver::DT_MUSIC);" "music driver selection"
$oc = Add-LogAround $oc "LoadIntroGame(false);" "LoadIntroGame"
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->MainLoop();" "VideoDriver MainLoop"
Set-Content -Path $o -Value $oc -NoNewline

if (-not [regex]::IsMatch($oc, $networkPattern)) { throw "NetworkStartUp marker not found" }
$networkReplacement = '$1OpenTTD_UWP_Log("before NetworkStartUp");' + $nl + '$1NetworkStartUp(); // initialize network-core' + $nl + '$1OpenTTD_UWP_Log("after NetworkStartUp");'
$oc = [regex]::Replace($oc, $networkPattern, $networkReplacement, 1)
$bootstrapPattern = '(?m)^([ \t]*)if \(!HandleBootstrap\(\)\) \{$'
if (-not [regex]::IsMatch($oc, $bootstrapPattern)) { throw "HandleBootstrap marker not found" }
$oc = [regex]::Replace($oc, $bootstrapPattern, '$1OpenTTD_UWP_Log("before HandleBootstrap");' + $nl + '$1if (!HandleBootstrap()) {', 1)
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(sounddriver, Driver::DT_SOUND);" "sound driver selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(musicdriver, Driver::DT_MUSIC);" "music driver selection"
$oc = Add-LogAround $oc "LoadIntroGame(false);" "LoadIntroGame"
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->MainLoop();" "VideoDriver MainLoop"
Set-Content -Path $o -Value $oc -NoNewline

    if (-not [regex]::IsMatch($source, $pattern)) { throw "Marco OpenTTD não encontrado como linha inteira: $needle" }
    $replacement = '$1OpenTTD_UWP_Log("before ' + $label + '");' + $nl + '$1' + $needle + $nl + '$1OpenTTD_UWP_Log("after ' + $label + '");'
    return [regex]::Replace($source, $pattern, $replacement, 1)
}
$oc = Add-LogAround $oc "LoadFromConfig(true);" "LoadFromConfig"
$oc = Add-LogAround $oc "InitializeLanguagePacks();" "InitializeLanguagePacks"
$oc = Add-LogAround $oc "InitFreeType(false);" "InitFreeType"
$oc = Add-LogAround $oc "InitWindowSystem();" "InitWindowSystem"
$oc = Add-LogAround $oc 'DEBUG(misc, 1, "Loading blitter...");' "blitter selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(videodriver, Driver::DT_VIDEO);" "video driver selection"
$networkPattern = '(?m)^([ \t]*)NetworkStartUp\(\); // initialize network-core$'
if (-not [regex]::IsMatch($oc, $networkPattern)) { throw "NetworkStartUp marker not found" }
$networkReplacement = '$1OpenTTD_UWP_Log("before NetworkStartUp");' + $nl + '$1NetworkStartUp(); // initialize network-core' + $nl + '$1OpenTTD_UWP_Log("after NetworkStartUp");'
$oc = [regex]::Replace($oc, $networkPattern, $networkReplacement, 1)
$bootstrapPattern = '(?m)^([ \t]*)if \(!HandleBootstrap\(\)\) \{$'
if (-not [regex]::IsMatch($oc, $bootstrapPattern)) { throw "HandleBootstrap marker not found" }
$oc = [regex]::Replace($oc, $bootstrapPattern, '$1OpenTTD_UWP_Log("before HandleBootstrap");' + $nl + '$1if (!HandleBootstrap()) {', 1)
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(sounddriver, Driver::DT_SOUND);" "sound driver selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(musicdriver, Driver::DT_MUSIC);" "music driver selection"
$oc = Add-LogAround $oc "LoadIntroGame(false);" "LoadIntroGame"
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->MainLoop();" "VideoDriver MainLoop"
Set-Content -Path $o -Value $oc -NoNewline


# No build UWP ARM só compilar a camada Windows que foi adaptada; crashlog_win.cpp usa assembly x86.
$uwpWindowsCmake = @'
add_files(
    win32.cpp
    win32.h
    uwp_stubs.cpp
)
'@
Set-Content -Path "openttd/src/os/windows/CMakeLists.txt" -Value $uwpWindowsCmake -NoNewline
