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

Set-Content -Path $path -Value $c -NoNewline

Write-Host "Patch aplicado. winmm/imm32 removidos: $(-not $c.Contains('        imm32'))"
