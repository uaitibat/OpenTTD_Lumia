$ErrorActionPreference = "Stop"

$path = "openttd/CMakeLists.txt"
$c = Get-Content $path -Raw

# UWP (WINAPI_FAMILY_APP) não tem winmm/imm32. Mantém só ws2_32.
$c = $c.Replace("        ws2_32`r`n        winmm`r`n        imm32`r`n", "        ws2_32`r`n")
$c = $c.Replace("        ws2_32`n        winmm`n        imm32`n", "        ws2_32`n")

# UWP usa o layout Unicode fallback; Uniscribe não faz parte do contrato WindowsStore.
$c = $c.Replace("        -DWITH_UNISCRIBE`r`n", "")
$c = $c.Replace("        -DWITH_UNISCRIBE`n", "")

# Não injetar o manifesto desktop de DPI dentro do binário UWP.
$c = $c.Replace("if(MSVC)`r`n    # Add DPI manifest", "if(MSVC AND NOT WINDOWS_STORE)`r`n    # Add DPI manifest")
$c = $c.Replace("if(MSVC)`n    # Add DPI manifest", "if(MSVC AND NOT WINDOWS_STORE)`n    # Add DPI manifest")

# Garante a partição de API UWP / Windows 10.
$old = "if(WIN32)`r`n    add_definitions(`r`n        -DUNICODE"
$new = "if(WIN32)`r`n    if(WINDOWS_STORE)`r`n        add_definitions(-DWINAPI_FAMILY=WINAPI_FAMILY_APP -D_WIN32_WINNT=0x0A00 -DOTTD_UWP)`r`n    endif()`r`n    add_definitions(`r`n        -DUNICODE"
$c = $c.Replace($old, $new)
$old = "if(WIN32)`n    add_definitions(`n        -DUNICODE"
$new = "if(WIN32)`n    if(WINDOWS_STORE)`n        add_definitions(-DWINAPI_FAMILY=WINAPI_FAMILY_APP -D_WIN32_WINNT=0x0A00 -DOTTD_UWP)`n    endif()`n    add_definitions(`n        -DUNICODE"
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

# Registra a varredura e as causas de encerramento do bootstrap.
$oc = $oc.Replace("TarScanner::DoScan(TarScanner::BASESET);", 'OpenTTD_UWP_Log("BASESET scan begin");' + $nl + 'TarScanner::DoScan(TarScanner::BASESET);' + $nl + 'OpenTTD_UWP_Log("BASESET scan returned");')
$oc = $oc.Replace('#include "safeguards.h"', '#include "safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$oc = $oc.Replace("ShowOSErrorBox(buf, false);", 'OpenTTD_UWP_Log(buf);' + $nl + 'ShowOSErrorBox(buf, false);')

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


# Instrumenta as fases de openttd_main no pacote UWP para localizar o fechamento.
$o = "openttd/src/openttd.cpp"
$oc = Get-Content $o -Raw
$nl = [Environment]::NewLine
$decl = 'extern "C" void OpenTTD_UWP_Log(const char *);' + $nl + 'extern uint _sprite_cache_size;' + $nl + 'extern Dimension _cur_resolution;' + $nl + 'extern bool _fullscreen;' + $nl + 'extern char _savegame_format[8];' + $nl + $nl
$signature = "int openttd_main(int argc, char *argv[])" + $nl + "{"
if (-not $oc.Contains($signature)) { throw "openttd_main não encontrado" }
$oc = $oc.Replace($signature, $decl + $signature + $nl + '    OpenTTD_UWP_Log("openttd_main entered");')

function Add-LogAround([string]$source, [string]$needle, [string]$label) {
    $pattern = '(?m)^([ \t]*)' + [regex]::Escape($needle) + '\r?$'
    if (-not [regex]::IsMatch($source, $pattern)) { throw "Marco OpenTTD não encontrado como linha inteira: $needle" }
    $evaluator = [System.Text.RegularExpressions.MatchEvaluator]{
        param($m)
        $indent = $m.Groups[1].Value
        return $indent + 'OpenTTD_UWP_Log("before ' + $label + '");' + $nl + $indent + $needle + $nl + $indent + 'OpenTTD_UWP_Log("after ' + $label + '");'
    }
    return [regex]::Replace($source, $pattern, $evaluator, 1)
}
function Add-LogBefore([string]$source, [string]$needle, [string]$label) {
    $pattern = '(?m)^([ \t]*)' + [regex]::Escape($needle) + '\r?$'
    if (-not [regex]::IsMatch($source, $pattern)) { throw "Marco OpenTTD não encontrado: $needle" }
    $evaluator = [System.Text.RegularExpressions.MatchEvaluator]{
        param($m)
        $indent = $m.Groups[1].Value
        return $indent + 'OpenTTD_UWP_Log("before ' + $label + '");' + $nl + $m.Value.TrimStart()
    }
    return [regex]::Replace($source, $pattern, $evaluator, 1)
}
$oc = Add-LogAround $oc "LoadFromConfig(true);" "LoadFromConfig"
$oc = $oc.Replace('OpenTTD_UWP_Log("after LoadFromConfig");', 'OpenTTD_UWP_Log("after LoadFromConfig");' + $nl + '    _sprite_cache_size = 4; // UWP ARM: 4 * 8 / 8 = 4 MiB com blitter 8bpp' + $nl + '    OpenTTD_UWP_Log("UWP sprite cache capped to 4");' + $nl + '    blitter = "8bpp-optimized";' + $nl + '    OpenTTD_UWP_Log("UWP blitter 8bpp-optimized");' + $nl + '    _cur_resolution.width = 1280;' + $nl + '    _cur_resolution.height = 720;' + $nl + '    _fullscreen = true;' + $nl + '    OpenTTD_UWP_Log("UWP resolution 1280x720");' + $nl + '    _savegame_format[0] = (char)''n''; _savegame_format[1] = (char)''o''; _savegame_format[2] = (char)''n''; _savegame_format[3] = (char)''e''; _savegame_format[4] = 0;' + $nl + '    OpenTTD_UWP_Log("UWP save format none");')
$oc = Add-LogAround $oc "InitializeLanguagePacks();" "InitializeLanguagePacks"
$oc = Add-LogAround $oc "InitFreeType(false);" "InitFreeType"
$oc = Add-LogAround $oc "InitWindowSystem();" "InitWindowSystem"
$oc = Add-LogAround $oc 'DEBUG(misc, 1, "Loading blitter...");' "blitter selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(videodriver, Driver::DT_VIDEO);" "video driver selection"
$oc = Add-LogAround $oc "NetworkStartUp(); // initialize network-core" "NetworkStartUp"
$oc = $oc.Replace("if (!HandleBootstrap()) {", 'OpenTTD_UWP_Log("HandleBootstrap call begin");' + $nl + 'bool uwp_bootstrap_continue = HandleBootstrap();' + $nl + 'OpenTTD_UWP_Log("HandleBootstrap call returned");' + $nl + 'if (!uwp_bootstrap_continue) {')
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->ClaimMousePointer();" "ClaimMousePointer"
$oc = Add-LogAround $oc "InitializeScreenshotFormats();" "InitializeScreenshotFormats"
$oc = Add-LogAround $oc "BaseSounds::FindSets();" "BaseSounds FindSets"
$oc = Add-LogAround $oc "BaseMusic::FindSets();" "BaseMusic FindSets"
$oc = $oc.Replace("if (!BaseSounds::SetSet(sounds_set)) {", 'OpenTTD_UWP_Log("BaseSounds::SetSet begin");' + $nl + 'bool uwp_sounds_set_ok = BaseSounds::SetSet(sounds_set);' + $nl + 'OpenTTD_UWP_Log(uwp_sounds_set_ok ? "BaseSounds set selected" : "BaseSounds set missing");' + $nl + 'OpenTTD_UWP_Log("BaseSounds::SetSet returned");' + $nl + 'if (!uwp_sounds_set_ok) {')
$oc = $oc.Replace("if (!BaseMusic::SetSet(music_set)) {", 'OpenTTD_UWP_Log("BaseMusic::SetSet begin");' + $nl + 'bool uwp_music_set_ok = BaseMusic::SetSet(music_set);' + $nl + 'OpenTTD_UWP_Log(uwp_music_set_ok ? "BaseMusic set selected" : "BaseMusic set missing");' + $nl + 'OpenTTD_UWP_Log("BaseMusic::SetSet returned");' + $nl + 'if (!uwp_music_set_ok) {')
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(sounddriver, Driver::DT_SOUND);" "sound driver selection"
$oc = Add-LogAround $oc "DriverFactoryBase::SelectDriver(musicdriver, Driver::DT_MUSIC);" "music driver selection"
$oc = Add-LogAround $oc "GenerateWorld(GWM_EMPTY, 64, 64); // Make the viewport initialization happy" "GenerateWorld empty map"
$oc = Add-LogAround $oc "LoadIntroGame(false);" "LoadIntroGame"
$oc = Add-LogBefore $oc 'if (SaveOrLoad("opntitle.dat", SLO_LOAD, DFT_GAME_FILE, BASESET_DIR) != SL_OK) {' "intro title load"
$oc = $oc.Replace('GenerateWorld(GWM_EMPTY, 64, 64); // if failed loading, make empty world.', 'OpenTTD_UWP_Log("intro fallback empty world");' + $nl + 'GenerateWorld(GWM_EMPTY, 64, 64); // if failed loading, make empty world.')
# Menu mais leve: sem simulacao do jogo de introducao e com zoom mais afastado.
$introPattern = 'FixTitleGameZoom\(\);\r?\n[ \t]*_pause_mode = PM_UNPAUSED;'
$introRepl = '    FixTitleGameZoom();' + $nl + '    _pause_mode = PM_PAUSED_NORMAL;' + $nl + '    OpenTTD_UWP_Log("UWP intro paused");'
if (-not [regex]::IsMatch($oc, $introPattern)) { throw "LoadIntroGame pause pattern não encontrado" }
$oc = [regex]::Replace($oc, $introPattern, $introRepl)

$oc = Add-LogAround $oc "CheckForMissingGlyphs();" "CheckForMissingGlyphs"
$oc = Add-LogAround $oc "RequestNewGRFScan(scanner.release());" "RequestNewGRFScan"
$oc = Add-LogAround $oc "VideoDriver::GetInstance()->MainLoop();" "VideoDriver MainLoop"
$oc = $oc.Replace('#include "safeguards.h"', '#include "safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$oc = $oc.Replace("ShowOSErrorBox(buf, false);", 'OpenTTD_UWP_Log(buf);' + $nl + 'ShowOSErrorBox(buf, false);')
Set-Content -Path $o -Value $oc -NoNewline

# O log parou em "before GenerateWorld empty map": instrumenta o interior de GenerateWorld.
$gw = "openttd/src/genworld.cpp"
$gc = Get-Content $gw -Raw
$gc = $gc.Replace('#include "safeguards.h"', '#include "safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$gc = Add-LogAround $gc "InitializeGame(_gw.size_x, _gw.size_y, true, reset_settings);" "GW InitializeGame"
$gc = Add-LogAround $gc "PrepareGenerateWorldProgress();" "GW PrepareGenerateWorldProgress"
$gc = Add-LogAround $gc "GfxLoadSprites();" "GW GfxLoadSprites"
$gc = Add-LogAround $gc "LoadStringWidthTable();" "GW LoadStringWidthTable"
$gc = Add-LogAround $gc "ResetWindowSystem();" "GW ResetWindowSystem"
$gc = Add-LogAround $gc "SetupColoursAndInitialWindow();" "GW SetupColoursAndInitialWindow"
$gc = Add-LogAround $gc "ShowGenerateWorldProgress();" "GW ShowGenerateWorldProgress"
$gc = Add-LogAround $gc "_GenerateWorld();" "GW _GenerateWorld"
$gc = Add-LogAround $gc "BasePersistentStorageArray::SwitchMode(PSM_ENTER_GAMELOOP);" "GW SwitchMode"
$gc = Add-LogAround $gc "StartupEconomy();" "GW StartupEconomy"
$gc = Add-LogAround $gc "ConvertGroundTilesIntoWaterTiles();" "GW ConvertGroundTilesIntoWaterTiles"
$gc = Add-LogAround $gc "StartupCompanies();" "GW StartupCompanies"
$gc = Add-LogAround $gc "StartupEngines();" "GW StartupEngines"
$gc = Add-LogAround $gc "StartupDisasters();" "GW StartupDisasters"
Set-Content -Path $gw -Value $gc -NoNewline

# O log parou em "before GW GfxLoadSprites": instrumenta as etapas internas.
$gi = "openttd/src/gfxinit.cpp"
$gic = Get-Content $gi -Raw
$gic = $gic.Replace('#include "safeguards.h"', '#include "safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$gic = Add-LogAround $gic "SwitchNewGRFBlitter();" "GFX SwitchNewGRFBlitter"
$gic = Add-LogAround $gic "VideoDriver::GetInstance()->ClearSystemSprites();" "GFX ClearSystemSprites"
$gic = Add-LogAround $gic "ClearFontCache();" "GFX ClearFontCache"
$gic = Add-LogAround $gic "GfxInitSpriteMem();" "GFX GfxInitSpriteMem"
$gic = Add-LogAround $gic "LoadSpriteTables();" "GFX LoadSpriteTables"
$gic = Add-LogAround $gic "GfxInitPalettes();" "GFX GfxInitPalettes"
$gic = Add-LogAround $gic "UpdateCursorSize();" "GFX UpdateCursorSize"
Set-Content -Path $gi -Value $gic -NoNewline

# O log parou em "before GFX GfxInitSpriteMem": instrumenta a alocacao do cache de sprites.
$sc = "openttd/src/spritecache.cpp"
$scc = Get-Content $sc -Raw
$scc = $scc.Replace('#include "safeguards.h"', '#include "safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$scc = Add-LogAround $scc "int bpp = BlitterFactory::GetCurrentBlitter()->GetScreenDepth();" "SC bpp"
$targetLine = 'uint target_size = (bpp > 0 ? _sprite_cache_size * bpp / 8 : 1) * 1024 * 1024;'
$scc = $scc.Replace($targetLine, $targetLine + $nl + 'if (target_size > 32u * 1024u * 1024u) target_size = 32u * 1024u * 1024u;' + $nl + 'char uwp_sc_buf_target[128]; sprintf_s(uwp_sc_buf_target, sizeof(uwp_sc_buf_target), "SC bpp=%d target=%u", bpp, target_size); OpenTTD_UWP_Log(uwp_sc_buf_target);')
$scc = Add-LogAround $scc "delete[] reinterpret_cast<byte *>(_spritecache_ptr);" "SC delete old cache"
$scc = Add-LogAround $scc "_allocated_sprite_cache_size = target_size;" "SC set target"
$scc = Add-LogBefore $scc "do {" "SC do alloc loop"
$scc = Add-LogAround $scc "_spritecache_ptr = reinterpret_cast<MemBlock *>(new byte[_allocated_sprite_cache_size + _allocated_sprite_cache_size / 2]);" "SC alloc 150pct"
$scc = Add-LogBefore $scc "} catch (std::bad_alloc &) {" "SC bad_alloc"
$scc = Add-LogAround $scc "_spritecache_ptr = nullptr;" "SC set null"
$scc = Add-LogAround $scc "delete[] reinterpret_cast<byte *>(_spritecache_ptr);" "SC delete oversize"
$scc = Add-LogAround $scc "_spritecache_ptr = reinterpret_cast<MemBlock *>(new byte[_allocated_sprite_cache_size]);" "SC alloc target"
$scc = Add-LogAround $scc 'usererror("Cannot allocate spritecache");' "SC usererror"
$scc = Add-LogAround $scc "_allocated_sprite_cache_size >>= 1;" "SC halve size"
$scc = Add-LogAround $scc "_spritecache_ptr->size = (_allocated_sprite_cache_size - sizeof(MemBlock)) | S_FREE_MASK;" "SC write heap header"
$scc = Add-LogAround $scc "NextBlock(_spritecache_ptr)->size = 0;" "SC write sentinel"
$scc = Add-LogAround $scc "free(_spritecache);" "SC free pool"
Set-Content -Path $sc -Value $scc -NoNewline

# Configuração persistida também pode trazer 128 px de cache (512 MiB com 32 bpp).
$mi = "openttd/src/table/misc_settings.ini"
$mic = Get-Content $mi -Raw
$mic = $mic.Replace("def      = 128", "def      = 8")
Set-Content -Path $mi -Value $mic -NoNewline

# Lumia 640: resolver sempre 1280x720 em paisagem no backend SDL2.
$sv = "openttd/src/video/sdl2_v.cpp"
$svc = Get-Content $sv -Raw
$svc = $svc.Replace('#include "safeguards.h"', '#include "safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$modeNeedle = 'static void GetAvailableVideoMode(uint *w, uint *h)'
$modeLf = $modeNeedle + "`n" + '{'
$modeCr = $modeNeedle + "`r`n" + '{'
$modeRepl = $modeLf + $nl + '#ifdef OTTD_UWP' + $nl + '    *w = 1280; *h = 720;' + $nl + '    char uwp_mode_buf[128]; sprintf_s(uwp_mode_buf, sizeof(uwp_mode_buf), "UWP mode forced %ux%u", *w, *h); OpenTTD_UWP_Log(uwp_mode_buf);' + $nl + '    return;' + $nl + '#endif'
if ($svc.Contains($modeLf)) { $svc = $svc.Replace($modeLf, $modeRepl) }
elseif ($svc.Contains($modeCr)) { $svc = $svc.Replace($modeCr, $modeRepl) }
else { throw "GetAvailableVideoMode não encontrado" }
Set-Content -Path $sv -Value $svc -NoNewline

# O crashlog desktop usa assembly x86; o UWP ARM só precisa da camada Windows e dos stubs.
$uwpWindowsCmake = @'
add_files(
    win32.cpp
    win32.h
    uwp_stubs.cpp
)
'@
Set-Content -Path "openttd/src/os/windows/CMakeLists.txt" -Value $uwpWindowsCmake -NoNewline


# Registra a seleção de driver e a inicialização da janela SDL.
$nl = [Environment]::NewLine
$drv = "openttd/src/driver.cpp"
$dc = Get-Content $drv -Raw
$dc = $dc.Replace('#include "safeguards.h"', '#include "safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$dc = $dc.Replace("if (GetDrivers().size() == 0) return false;", 'OpenTTD_UWP_Log("SelectDriverImpl entered");' + $nl + 'if (GetDrivers().size() == 0) { OpenTTD_UWP_Log("no registered drivers"); return false; }')
$dc = $dc.Replace("Driver *newd = d->CreateInstance();", 'OpenTTD_UWP_Log("driver CreateInstance begin");' + $nl + 'Driver *newd = d->CreateInstance();' + $nl + 'OpenTTD_UWP_Log("driver CreateInstance returned");')
$dc = $dc.Replace("const char *err = newd->Start({});", 'OpenTTD_UWP_Log("driver Start begin");' + $nl + 'const char *err = newd->Start({});' + $nl + 'OpenTTD_UWP_Log("driver Start returned");' + $nl + 'if (err != nullptr) OpenTTD_UWP_Log(err);')
$dc = $dc.Replace('usererror("Couldn''t find any suitable %s driver", GetDriverTypeName(type));', 'OpenTTD_UWP_Log("no suitable driver; usererror follows");' + $nl + 'usererror("Couldn''t find any suitable %s driver", GetDriverTypeName(type));')
$dc = $dc.Replace('usererror("No such %s driver: %s\n", GetDriverTypeName(type), dname.c_str());', 'OpenTTD_UWP_Log("requested driver name was not found; usererror follows");' + $nl + 'usererror("No such %s driver: %s\n", GetDriverTypeName(type), dname.c_str());')
Set-Content -Path $drv -Value $dc -NoNewline

$sv = "openttd/src/video/sdl2_v.cpp"
$sc = Get-Content $sv -Raw
$sc = $sc.Replace('#include "../safeguards.h"', '#include "../safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$sc = $sc.Replace("static const char *InitializeSDL()", 'static const char *InitializeSDL()')
$sc = $sc.Replace("if (SDL_InitSubSystem(SDL_INIT_VIDEO) < 0) return SDL_GetError();", 'OpenTTD_UWP_Log("SDL_InitSubSystem video begin");' + $nl + 'int init_result = SDL_InitSubSystem(SDL_INIT_VIDEO);' + $nl + 'OpenTTD_UWP_Log("SDL_InitSubSystem video returned");' + $nl + 'if (init_result < 0) { OpenTTD_UWP_Log(SDL_GetError()); return SDL_GetError(); }')
$sc = $sc.Replace("const char *VideoDriver_SDL_Base::Start(const StringList &param)", 'const char *VideoDriver_SDL_Base::Start(const StringList &param)')
$sc = $sc.Replace("const char *error = this->Initialize();", 'OpenTTD_UWP_Log("SDL video Initialize begin");' + $nl + 'const char *error = this->Initialize();' + $nl + 'OpenTTD_UWP_Log("SDL video Initialize returned");' + $nl + 'if (error != nullptr) OpenTTD_UWP_Log(error);')
$sc = $sc.Replace('this->startup_display = FindStartupDisplay(GetDriverParamInt(param, "display", -1));', 'OpenTTD_UWP_Log("SDL FindStartupDisplay begin");' + $nl + 'this->startup_display = FindStartupDisplay(GetDriverParamInt(param, "display", -1));' + $nl + 'OpenTTD_UWP_Log("SDL FindStartupDisplay returned");')
$sc = $sc.Replace("if (!CreateMainSurface(_cur_resolution.width, _cur_resolution.height, false)) {", 'OpenTTD_UWP_Log("SDL CreateMainSurface begin");' + $nl + 'if (!CreateMainSurface(_cur_resolution.width, _cur_resolution.height, false)) {')
$sc = $sc.Replace("const char *dname = SDL_GetCurrentVideoDriver();", 'OpenTTD_UWP_Log("SDL CreateMainSurface succeeded");' + $nl + 'const char *dname = SDL_GetCurrentVideoDriver();')
$sc = $sc.Replace("this->sdl_window = SDL_CreateWindow(", 'OpenTTD_UWP_Log("SDL_CreateWindow begin");' + $nl + 'this->sdl_window = SDL_CreateWindow(')
$sc = $sc.Replace("if (this->sdl_window == nullptr) {", 'if (this->sdl_window == nullptr) {' + $nl + '        OpenTTD_UWP_Log("SDL_CreateWindow failed");' + $nl + '        OpenTTD_UWP_Log(SDL_GetError());')
$sc = $sc.Replace('std::string icon_path = FioFindFullPath(BASESET_DIR, "openttd.32.bmp");', 'OpenTTD_UWP_Log("SDL_CreateWindow succeeded");' + $nl + 'OpenTTD_UWP_Log("SDL FioFindFullPath icon begin");' + $nl + 'std::string icon_path = FioFindFullPath(BASESET_DIR, "openttd.32.bmp");' + $nl + 'OpenTTD_UWP_Log("SDL FioFindFullPath icon returned");')
$sc = $sc.Replace("if (!icon_path.empty()) {", 'OpenTTD_UWP_Log("SDL icon path check");' + $nl + 'if (!icon_path.empty()) {')
$sc = $sc.Replace("SDL_Surface *icon = SDL_LoadBMP(icon_path.c_str());", 'OpenTTD_UWP_Log("SDL_LoadBMP icon begin");' + $nl + 'SDL_Surface *icon = SDL_LoadBMP(icon_path.c_str());' + $nl + 'OpenTTD_UWP_Log("SDL_LoadBMP icon returned");')
$sc = $sc.Replace("SDL_SetColorKey(icon, SDL_TRUE, rgbmap);", 'OpenTTD_UWP_Log("SDL_SetColorKey begin");' + $nl + 'SDL_SetColorKey(icon, SDL_TRUE, rgbmap);' + $nl + 'OpenTTD_UWP_Log("SDL_SetColorKey returned");')
$sc = $sc.Replace("SDL_SetWindowIcon(this->sdl_window, icon);", 'OpenTTD_UWP_Log("SDL_SetWindowIcon begin");' + $nl + 'SDL_SetWindowIcon(this->sdl_window, icon);' + $nl + 'OpenTTD_UWP_Log("SDL_SetWindowIcon returned");')
$sc = $sc.Replace("if (!this->CreateMainWindow(w, h)) return false;", 'OpenTTD_UWP_Log("CreateMainWindow call begin");' + $nl + 'if (!this->CreateMainWindow(w, h)) return false;' + $nl + 'OpenTTD_UWP_Log("CreateMainWindow returned");')
$sc = $sc.Replace("this->ClientSizeChanged(w, h, true);", 'OpenTTD_UWP_Log("ClientSizeChanged begin");' + $nl + 'this->ClientSizeChanged(w, h, true);' + $nl + 'OpenTTD_UWP_Log("ClientSizeChanged returned");')
$sc = $sc.Replace("if (this->AllocateBackingStore(w, h, force)) {", 'OpenTTD_UWP_Log("AllocateBackingStore begin");' + $nl + 'bool backing_store_changed = this->AllocateBackingStore(w, h, force);' + $nl + 'OpenTTD_UWP_Log("AllocateBackingStore returned");' + $nl + 'if (backing_store_changed) {')
$sc = $sc.Replace("BlitterFactory::GetCurrentBlitter()->PostResize();", 'OpenTTD_UWP_Log("Blitter PostResize begin");' + $nl + 'BlitterFactory::GetCurrentBlitter()->PostResize();' + $nl + 'OpenTTD_UWP_Log("Blitter PostResize returned");')
$sc = $sc.Replace("GameSizeChanged();", 'OpenTTD_UWP_Log("GameSizeChanged begin");' + $nl + 'GameSizeChanged();' + $nl + 'OpenTTD_UWP_Log("GameSizeChanged returned");')
$sc = $sc.Replace("MarkWholeScreenDirty();", 'OpenTTD_UWP_Log("MarkWholeScreenDirty begin");' + $nl + 'MarkWholeScreenDirty();' + $nl + 'OpenTTD_UWP_Log("MarkWholeScreenDirty returned");')
$sc = $sc.Replace("SDL_StopTextInput();", 'OpenTTD_UWP_Log("SDL_StopTextInput begin");' + $nl + 'SDL_StopTextInput();' + $nl + 'OpenTTD_UWP_Log("SDL_StopTextInput returned");')
$sc = $sc.Replace("SDL_ShowCursor(0);", 'OpenTTD_UWP_Log("SDL_ShowCursor begin");' + $nl + 'SDL_ShowCursor(0);' + $nl + 'OpenTTD_UWP_Log("SDL_ShowCursor returned");')
Set-Content -Path $sv -Value $sc -NoNewline
# O SDL no Windows Runtime não oferece SDL_GetWindowSurface.
# O backend UWP usa uma superfície de memória e apresenta os pixels por textura SDL.
$sd = "openttd/src/video/sdl2_default_v.cpp"
$sdc = Get-Content $sd -Raw
$sdc = $sdc.Replace('#include "../safeguards.h"', '#include "../safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$sdc = $sdc.Replace("static SDL_Palette *_sdl_palette;", "static SDL_Palette *_sdl_palette;" + $nl + "#if defined(OTTD_UWP)" + $nl + "static SDL_Renderer *_uwp_renderer;" + $nl + "static SDL_Texture *_uwp_texture;" + $nl + "static Uint32 _uwp_texture_format = SDL_PIXELFORMAT_ARGB8888;" + $nl + "#endif")

function Wrap-CppFunctionForUwp([string]$source, [string]$signature, [string]$uwpDefinition) {
    $start = $source.IndexOf($signature)
    if ($start -lt 0) { throw "Função C++ não encontrada: $signature" }
    $open = $source.IndexOf("{", $start)
    if ($open -lt 0) { throw "Abertura de função não encontrada: $signature" }
    $depth = 0
    $close = -1
    for ($pos = $open; $pos -lt $source.Length; $pos++) {
        if ($source[$pos] -eq "{") {
            $depth++
        } elseif ($source[$pos] -eq "}") {
            $depth--
            if ($depth -eq 0) { $close = $pos; break }
        }
    }
    if ($close -lt 0) { throw "Fechamento de função não encontrado: $signature" }
    $original = $source.Substring($start, $close - $start + 1)
    $wrapped = "#if defined(OTTD_UWP)" + $nl + $uwpDefinition.Trim() + $nl + "#else" + $nl + $original + $nl + "#endif"
    return $source.Substring(0, $start) + $wrapped + $source.Substring($close + 1)
}

$uwpPaint = @'
void VideoDriver_SDL_Default::Paint()
{
    PerformanceMeasurer framerate(PFE_VIDEO);
    if (IsEmptyRect(this->dirty_rect) && _cur_palette.count_dirty == 0) return;

    bool palette_changed = _cur_palette.count_dirty != 0;
    if (palette_changed) {
        Blitter *blitter = BlitterFactory::GetCurrentBlitter();
        switch (blitter->UsePaletteAnimation()) {
            case Blitter::PALETTE_ANIMATION_VIDEO_BACKEND:
                this->UpdatePalette();
                break;
            case Blitter::PALETTE_ANIMATION_BLITTER:
                blitter->PaletteAnimate(this->local_palette);
                break;
            case Blitter::PALETTE_ANIMATION_NONE:
                break;
            default:
                NOT_REACHED();
        }
        _cur_palette.count_dirty = 0;
        if (_sdl_surface != _sdl_real_surface) {
            this->dirty_rect.left = 0;
            this->dirty_rect.top = 0;
            this->dirty_rect.right = static_cast<int>(_screen.width);
            this->dirty_rect.bottom = static_cast<int>(_screen.height);
        }
    }

    SDL_Rect r = { this->dirty_rect.left, this->dirty_rect.top, this->dirty_rect.right - this->dirty_rect.left, this->dirty_rect.bottom - this->dirty_rect.top };
    if (!IsEmptyRect(this->dirty_rect)) {
        if (_sdl_surface != _sdl_real_surface && SDL_BlitSurface(_sdl_surface, &r, _sdl_real_surface, &r) != 0) {
            OpenTTD_UWP_Log("SDL_BlitSurface failed");
            OpenTTD_UWP_Log(SDL_GetError());
            return;
        }
        const Uint8 *pixels = static_cast<const Uint8 *>(_sdl_real_surface->pixels);
        pixels += r.y * _sdl_real_surface->pitch + r.x * 4;
        if (SDL_UpdateTexture(_uwp_texture, &r, pixels, _sdl_real_surface->pitch) != 0) {
            OpenTTD_UWP_Log("SDL_UpdateTexture failed");
            OpenTTD_UWP_Log(SDL_GetError());
            return;
        }
    }

    if (SDL_RenderClear(_uwp_renderer) != 0) {
        OpenTTD_UWP_Log("SDL_RenderClear failed");
        OpenTTD_UWP_Log(SDL_GetError());
        return;
    }
    if (SDL_RenderCopy(_uwp_renderer, _uwp_texture, nullptr, nullptr) != 0) {
        OpenTTD_UWP_Log("SDL_RenderCopy failed");
        OpenTTD_UWP_Log(SDL_GetError());
        return;
    }
    SDL_RenderPresent(_uwp_renderer);
    this->dirty_rect = {};
}
'@

$uwpAllocate = @'
bool VideoDriver_SDL_Default::AllocateBackingStore(int w, int h, bool force)
{
    int bpp = BlitterFactory::GetCurrentBlitter()->GetScreenDepth();
    OpenTTD_UWP_Log("UWP SDL renderer setup begin");

    if (_uwp_renderer == nullptr) {
        _uwp_renderer = SDL_CreateRenderer(this->sdl_window, -1, SDL_RENDERER_ACCELERATED);
        if (_uwp_renderer == nullptr) {
            OpenTTD_UWP_Log("SDL_CreateRenderer failed");
            OpenTTD_UWP_Log(SDL_GetError());
            usererror("SDL2: Couldn't create a UWP renderer: %s", SDL_GetError());
        }
        SDL_RendererInfo renderer_info = {};
        if (SDL_GetRendererInfo(_uwp_renderer, &renderer_info) == 0 && renderer_info.name != nullptr) {
            OpenTTD_UWP_Log(renderer_info.name);
        }
        SDL_SetRenderDrawColor(_uwp_renderer, 0, 0, 0, 255);
    }

    if (!force && _sdl_real_surface != nullptr && w == _sdl_real_surface->w && h == _sdl_real_surface->h) return false;

    if (_uwp_texture != nullptr) {
        SDL_DestroyTexture(_uwp_texture);
        _uwp_texture = nullptr;
    }
    if (_sdl_surface == _sdl_real_surface) _sdl_surface = nullptr;
    if (_sdl_rgb_surface != nullptr) {
        SDL_FreeSurface(_sdl_rgb_surface);
        _sdl_rgb_surface = nullptr;
    }
    if (_sdl_real_surface != nullptr) {
        SDL_FreeSurface(_sdl_real_surface);
        _sdl_real_surface = nullptr;
    }

    _uwp_texture_format = SDL_PIXELFORMAT_ARGB8888;
    _uwp_texture = SDL_CreateTexture(_uwp_renderer, _uwp_texture_format, SDL_TEXTUREACCESS_STREAMING, w, h);
    if (_uwp_texture == nullptr) {
        OpenTTD_UWP_Log("SDL_CreateTexture ARGB8888 failed");
        OpenTTD_UWP_Log(SDL_GetError());
        _uwp_texture_format = SDL_PIXELFORMAT_ABGR8888;
        _uwp_texture = SDL_CreateTexture(_uwp_renderer, _uwp_texture_format, SDL_TEXTUREACCESS_STREAMING, w, h);
    }
    if (_uwp_texture == nullptr) {
        OpenTTD_UWP_Log("SDL_CreateTexture ABGR8888 failed");
        OpenTTD_UWP_Log(SDL_GetError());
        usererror("SDL2: Couldn't create a UWP texture: %s", SDL_GetError());
    }
    SDL_SetTextureBlendMode(_uwp_texture, SDL_BLENDMODE_NONE);

    _sdl_real_surface = SDL_CreateRGBSurfaceWithFormat(0, w, h, 32, _uwp_texture_format);
    if (_sdl_real_surface == nullptr) {
        OpenTTD_UWP_Log("SDL_CreateRGBSurfaceWithFormat failed");
        OpenTTD_UWP_Log(SDL_GetError());
        usererror("SDL2: Couldn't allocate UWP texture buffer: %s", SDL_GetError());
    }

    if (bpp == 8) {
        _sdl_rgb_surface = SDL_CreateRGBSurface(0, w, h, 8, 0, 0, 0, 0);
        if (_sdl_rgb_surface == nullptr) {
            OpenTTD_UWP_Log("SDL_CreateRGBSurface 8bpp failed");
            OpenTTD_UWP_Log(SDL_GetError());
            usererror("SDL2: Couldn't allocate 8bpp shadow surface: %s", SDL_GetError());
        }
        _sdl_surface = _sdl_rgb_surface;
    } else if (bpp == 32) {
        _sdl_surface = _sdl_real_surface;
    } else {
        OpenTTD_UWP_Log("unsupported UWP blitter depth");
        usererror("SDL2: UWP renderer requires an 8bpp or 32bpp blitter");
    }

    this->dirty_rect = {};
    _screen.width = _sdl_surface->w;
    _screen.height = _sdl_surface->h;
    _screen.pitch = _sdl_surface->pitch / (bpp / 8);
    _screen.dst_ptr = this->GetVideoPointer();
    this->MakePalette();
    OpenTTD_UWP_Log("UWP SDL renderer setup returned");
    return true;
}
'@

# Toque estilo celular: tap, arrasto de um dedo, long-press e rolagem com dois dedos.
$touchHelper = @'
#ifdef OTTD_UWP
extern "C" void OpenTTD_UWP_Log(const char *);
struct UwpTouchFinger {
    SDL_FingerID id;
    Uint32 down_ms;
    int last_x;
    int last_y;
    bool moved;
    bool button_down;
};
static UwpTouchFinger _uwp_touch_fingers[8];
static int _uwp_touch_count = 0;
static int _uwp_two_finger_last_y = -1;

static UwpTouchFinger *UwpFindTouch(SDL_FingerID id)
{
    for (int i = 0; i < _uwp_touch_count; i++) {
        if (_uwp_touch_fingers[i].id == id) return &_uwp_touch_fingers[i];
    }
    return nullptr;
}

static void UwpAddTouch(SDL_FingerID id, Uint32 now, int x, int y)
{
    if (_uwp_touch_count >= 8) return;
    UwpTouchFinger &f = _uwp_touch_fingers[_uwp_touch_count++];
    f.id = id; f.down_ms = now; f.last_x = x; f.last_y = y;
    f.moved = false; f.button_down = false;
}

static void UwpRemoveTouch(SDL_FingerID id)
{
    for (int i = 0; i < _uwp_touch_count; i++) {
        if (_uwp_touch_fingers[i].id == id) {
            for (int j = i + 1; j < _uwp_touch_count; j++) _uwp_touch_fingers[j - 1] = _uwp_touch_fingers[j];
            _uwp_touch_count--;
            return;
        }
    }
}
#endif
'@
$sdb = "openttd/src/video/sdl2_v.cpp"
$sdbc = Get-Content $sdb -Raw
$pollOld = 'bool VideoDriver_SDL_Base::PollEvent()'
if (-not $sdbc.Contains($pollOld)) { throw "PollEvent não encontrado" }
$sdbc = $sdbc.Replace($pollOld, $touchHelper + $nl + $pollOld)

$touchCases = @'
#ifdef OTTD_UWP
		case SDL_FINGERDOWN: {
			int win_w = 0, win_h = 0;
			SDL_GetWindowSize(this->sdl_window, &win_w, &win_h);
			int x = (int)(ev.tfinger.x * win_w);
			int y = (int)(ev.tfinger.y * win_h);
			UwpAddTouch(ev.tfinger.fingerId, SDL_GetTicks(), x, y);
			if (_uwp_touch_count == 2) _uwp_two_finger_last_y = y;
			_cursor.UpdateCursorPosition(x, y, true);
			{
				char uwp_log[128]; seprintf(uwp_log, lastof(uwp_log), "UWP finger down id=%llu count=%d x=%d y=%d", (unsigned long long)ev.tfinger.fingerId, _uwp_touch_count, x, y); OpenTTD_UWP_Log(uwp_log);
			}
			HandleMouseEvents();
			break;
		}

		case SDL_FINGERMOTION: {
			int win_w = 0, win_h = 0;
			SDL_GetWindowSize(this->sdl_window, &win_w, &win_h);
			int x = (int)(ev.tfinger.x * win_w);
			int y = (int)(ev.tfinger.y * win_h);
			UwpTouchFinger *f = UwpFindTouch(ev.tfinger.fingerId);
			if (f != nullptr && !f->moved && (abs(x - f->last_x) > 4 || abs(y - f->last_y) > 4)) f->moved = true;
			if (f != nullptr) { f->last_x = x; f->last_y = y; }
			if (_uwp_touch_count >= 2) {
				int cx = 0, cy = 0;
				for (int i = 0; i < _uwp_touch_count; i++) { cx += _uwp_touch_fingers[i].last_x; cy += _uwp_touch_fingers[i].last_y; }
				cx /= _uwp_touch_count; cy /= _uwp_touch_count;
				int dy = 0;
				if (_uwp_two_finger_last_y >= 0) {
					dy = cy - _uwp_two_finger_last_y;
					if (dy > 3) _cursor.wheel += dy / 4;
					else if (dy < -3) _cursor.wheel -= (-dy) / 4;
				}
				_uwp_two_finger_last_y = cy;
				char uwp_log[128]; seprintf(uwp_log, lastof(uwp_log), "UWP two-finger centroid=%d,%d dy=%d wheel=%d", cx, cy, dy, (int)_cursor.wheel); OpenTTD_UWP_Log(uwp_log);
				HandleMouseEvents();
			} else if (f != nullptr) {
				if (f->moved) {
					if (!f->button_down) {
						_left_button_down = true;
						f->button_down = true;
					}
					_cursor.UpdateCursorPosition(x, y, true);
					char uwp_log[128]; seprintf(uwp_log, lastof(uwp_log), "UWP drag motion moved=%d x=%d y=%d", f->moved ? 1 : 0, x, y); OpenTTD_UWP_Log(uwp_log);
					HandleMouseEvents();
				}
				f->last_x = x;
				f->last_y = y;
			}
			break;
		}

		case SDL_FINGERUP: {
			UwpTouchFinger *f = UwpFindTouch(ev.tfinger.fingerId);
			if (f != nullptr) {
				Uint32 held = SDL_GetTicks() - f->down_ms;
				{
					char uwp_log[128]; seprintf(uwp_log, lastof(uwp_log), "UWP finger up held=%u moved=%d button=%d count=%d", held, f->moved ? 1 : 0, f->button_down ? 1 : 0, _uwp_touch_count); OpenTTD_UWP_Log(uwp_log);
				}
				if (f->button_down) {
					_left_button_down = false;
					_left_button_clicked = false;
				} else if (!f->moved && held < 500) {
					_left_button_down = true;
					HandleMouseEvents();
					_left_button_down = false;
					_left_button_clicked = false;
				} else if (!f->moved && held >= 500) {
					_right_button_down = true;
					_right_button_clicked = true;
					HandleMouseEvents();
					_right_button_down = false;
				}
				UwpRemoveTouch(ev.tfinger.fingerId);
			}
			if (_uwp_touch_count < 2) _uwp_two_finger_last_y = -1;
			HandleMouseEvents();
			break;
		}
#endif
'@
$switchOld = '	switch (ev.type) {' + $nl + '		case SDL_MOUSEMOTION:'
if (-not $sdbc.Contains($switchOld)) { throw "PollEvent switch não encontrado (LF)" }
$sdbc = $sdbc.Replace($switchOld, '	switch (ev.type) {' + $nl + $touchCases + $nl + '		case SDL_MOUSEMOTION:')
Set-Content -Path $sdb -Value $sdbc -NoNewline

$sdc = Wrap-CppFunctionForUwp $sdc "void VideoDriver_SDL_Default::Paint()" $uwpPaint
$sdc = Wrap-CppFunctionForUwp $sdc "bool VideoDriver_SDL_Default::AllocateBackingStore(int w, int h, bool force)" $uwpAllocate
Set-Content -Path $sd -Value $sdc -NoNewline


$bg = "openttd/src/bootstrap_gui.cpp"
$bgc = Get-Content $bg -Raw
$bgc = $bgc.Replace("bool HandleBootstrap()", 'extern "C" void OpenTTD_UWP_Log(const char *);' + $nl + 'bool HandleBootstrap()')
$bgc = $bgc.Replace("if (BaseGraphics::GetUsedSet() != nullptr) return true;", 'OpenTTD_UWP_Log("HandleBootstrap entered");' + $nl + 'if (BaseGraphics::GetUsedSet() != nullptr) { OpenTTD_UWP_Log("HandleBootstrap graphics set active"); return true; }' + $nl + 'OpenTTD_UWP_Log("HandleBootstrap has no active graphics set");' + $nl + 'char uwp_graphics_sets[2048] = {};' + $nl + 'char *uwp_graphics_sets_end = BaseGraphics::GetSetsList(uwp_graphics_sets, lastof(uwp_graphics_sets));' + $nl + "*uwp_graphics_sets_end = '\0';" + $nl + 'OpenTTD_UWP_Log(uwp_graphics_sets);')
Set-Content -Path $bg -Value $bgc -NoNewline

# Garantir que save/autosave funcionem: criar diretório de saída e logar falhas.
$fio = "openttd/src/fileio.cpp"
$fioTxt = Get-Content $fio -Raw
$fioTxt = $fioTxt.Replace('#include "safeguards.h"', '#include "safeguards.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$fioOld = '	f = fopen(buf.c_str(), mode);'
$fioNew = '	if (mode[0] == ''w'' || mode[0] == ''a'') {' + $nl + '		size_t uwp_pos = buf.find_last_of(PATHSEPCHAR);' + $nl + '		if (uwp_pos != std::string::npos) FioCreateDirectory(buf.substr(0, uwp_pos));' + $nl + '		OpenTTD_UWP_Log(buf.c_str());' + $nl + '	}' + $nl + '	f = fopen(buf.c_str(), mode);'
if (-not $fioTxt.Contains($fioOld)) { throw "FioFOpenFileSp fopen não encontrado" }
$fioTxt = $fioTxt.Replace($fioOld, $fioNew)
# Saída sempre na pasta gravável do app, nunca no pacote somente-leitura.
$fioLoopOld = '	FOR_ALL_SEARCHPATHS(sp) {' + $nl + '		f = FioFOpenFileSp(filename, mode, sp, subdir, filesize);' + $nl + '		if (f != nullptr || subdir == NO_DIRECTORY) break;' + $nl + '	}'
$fioLoopNew = '	if (mode[0] == ''w'' || mode[0] == ''a'') {' + $nl + '		extern std::string _personal_dir;' + $nl + '		std::string uwp_out = _personal_dir + (subdir == NO_DIRECTORY ? "" : _subdirs[subdir]) + filename;' + $nl + '		f = FioFOpenFileSp(uwp_out, mode, SP_WORKING_DIR, NO_DIRECTORY, filesize);' + $nl + '	} else {' + $nl + '		FOR_ALL_SEARCHPATHS(sp) {' + $nl + '			f = FioFOpenFileSp(filename, mode, sp, subdir, filesize);' + $nl + '			if (f != nullptr || subdir == NO_DIRECTORY) break;' + $nl + '		}' + $nl + '	}'
if (-not $fioTxt.Contains($fioLoopOld)) { throw "FioFOpenFile loop não encontrado" }
$fioTxt = $fioTxt.Replace($fioLoopOld, $fioLoopNew)
Set-Content -Path $fio -Value $fioTxt -NoNewline

$save = "openttd/src/saveload/saveload.cpp"
$saveTxt = Get-Content $save -Raw
$saveTxt = $saveTxt.Replace('#include "../stdafx.h"', '#include "../stdafx.h"' + $nl + 'extern "C" void OpenTTD_UWP_Log(const char *);')
$saveErrOld = 'static void SaveFileError()' + $nl + '{' + $nl + '	SetDParamStr(0, GetSaveLoadErrorString());'
$saveErrNew = 'static void SaveFileError()' + $nl + '{' + $nl + '	OpenTTD_UWP_Log("SaveFileError");' + $nl + '	OpenTTD_UWP_Log(GetSaveLoadErrorString());' + $nl + '	SetDParamStr(0, GetSaveLoadErrorString());'
if (-not $saveTxt.Contains($saveErrOld)) { throw "SaveFileError não encontrado" }
$saveTxt = $saveTxt.Replace($saveErrOld, $saveErrNew)
$saveFhOld = '		FILE *fh = (fop == SLO_SAVE) ? FioFOpenFile(filename, "wb", sb) : FioFOpenFile(filename, "rb", sb);'
$saveFhNew = $saveFhOld + $nl + '		if (fop == SLO_SAVE) {' + $nl + '			char uwp_save_buf[256]; seprintf(uwp_save_buf, lastof(uwp_save_buf), "save begin %s fh=%s", filename.c_str(), fh != nullptr ? "ok" : "null"); OpenTTD_UWP_Log(uwp_save_buf);' + $nl + '		}'
if (-not $saveTxt.Contains($saveFhOld)) { throw "SaveOrLoad fh não encontrado" }
$saveTxt = $saveTxt.Replace($saveFhOld, $saveFhNew)
Set-Content -Path $save -Value $saveTxt -NoNewline

# Toque no Lumia: sem cursor desenhado; usa diretamente o ponto tocado.
$gfxCursor = "openttd/src/gfx.cpp"
$gfxCursorText = Get-Content $gfxCursor -Raw
$gfxCursorText = $gfxCursorText.Replace('void DrawMouseCursor()' + $nl + '{', 'void DrawMouseCursor()' + $nl + '{' + $nl + '#ifdef OTTD_UWP' + $nl + '    return;' + $nl + '#endif').Replace('void DrawMouseCursor()' + "`n" + '{', 'void DrawMouseCursor()' + "`n" + '{' + "`n" + '#ifdef OTTD_UWP' + "`n" + '    return;' + "`n" + '#endif')
Set-Content -Path $gfxCursor -Value $gfxCursorText -NoNewline

# Reafirma e valida a lista ARM depois de aplicar todos os diagnósticos.
$windowsCmakePath = "openttd/src/os/windows/CMakeLists.txt"
$windowsCmakeText = @'
add_files(
    win32.cpp
    win32.h
    uwp_stubs.cpp
)
'@
Set-Content -Path $windowsCmakePath -Value $windowsCmakeText -NoNewline
$windowsCmakeCheck = Get-Content $windowsCmakePath -Raw
Write-Host "UWP Windows source list: $windowsCmakeCheck"
if ($windowsCmakeCheck.Contains("crashlog_win.cpp") -or $windowsCmakeCheck.Contains("string_uniscribe.cpp")) { throw "Desktop ARM-incompatible source remained in Windows CMake list" }
