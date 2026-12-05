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

"@
$wc = $wc.Replace("#include <windows.h>`n", "#include <windows.h>`n" + $stub)
$wc = $wc.Replace("#include <windows.h>`r`n", "#include <windows.h>`r`n" + $stub)
Set-Content -Path $w -Value $wc -NoNewline

Write-Host "Patch aplicado. winmm/imm32 removidos: $(-not $c.Contains('        imm32'))"
Write-Host "stubs UWP em win32.cpp: $($wc.Contains('WINDOWS_STORE'))"
Write-Host "dmusic desabilitado: $($mc.Contains('NOT WINDOWS_STORE'))"
Write-Host "stdafx.h NTDDI_WIN10: $($s.Contains('NTDDI_WIN10'))"
