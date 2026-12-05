# OpenTTD Lumia (UWP ARM)

Build automático do OpenTTD 1.11.2 como app UWP **ARM32** para Windows 10 Mobile 1703 (Lumia 640 LTE).

## Status

✅ Build ARM/UWP funcionando (GitHub Actions, `windows-2022`, VS2022, `x86_arm uwp`, SDK 19041)
✅ SDL2 2.32.8 compilado como estático UWP ARM com `/ZW` (backend de vídeo WinRT/D3D11)
✅ `openttd.exe` linkado com sucesso
✅ `.appx` assinado publicado no release único

## Download

https://github.com/uaitibat/OpenTTD_Lumia/releases/tag/lumia-latest

- `OpenTTD-Lumia-arm.appx`
- `cert.cer`

## Instalação no Lumia

1. Ativar **Developer Mode**.
2. Instalar o `cert.cer` (Device Portal → Certificates, ou abrir o arquivo no celular).
3. Instalar o `.appx` via Device Portal ou `WinAppDeployCmd.exe install ...`.

## Como funciona

`.github/workflows/build-appx.yml` ( disparado por push em `main` ou `workflow_dispatch` ):

1. Clona OpenTTD 1.11.2 e aplica `packaging/patch-source.ps1`.
2. Compila `strgen`/`settingsgen` como ferramentas host x64.
3. Exporta o ambiente MSVC ARM/UWP (`packaging/setup-msvc.ps1`).
4. Compila SDL2 2.32.8 estático para UWP ARM e instala em `sdl2-install`.
5. Configura OpenTTD com CMake/Ninja (`WindowsStore`, ARM, SDL2).
6. Compila e linka `openttd.exe` (com `packaging/SDL_winrt_main_NonXAML.cpp`).
7. Gera assets da Store, empacota e assina o `.appx` com `makeappx`/`signtool`.
8. Publica **sempre no mesmo release** `lumia-latest` (`softprops/action-gh-release` com `overwrite_files: true`) — sem acumular releases.

## Por que o OpenTTD precisou de patches

O OpenTTD 1.11.2 foi escrito para Win32 desktop. O `patch-source.ps1` desabilita/substitui:
- `winmm`/`imm32`/Uniscribe/DirectMusic/waveout (ausentes no UWP)
- GDI (`font_win32.cpp`), crashlog do Windows, shell API
- `CreateFile` → `CreateFile2`
- `_WIN32_WINNT` de XP para Windows 10 (`ws2tcpip.h`)
- Winsock/desktop video drivers (mantido apenas SDL2 WinRT)

Os símbolos órfãos são supridos por `uwp_stubs.cpp` gerado pelo patch.

## Limits conhecidos

- Sem zlib/libpng/liblzma/lzo (vcpkg não funciona no runner): savegames antigos e downloads de conteúdo podem não funcionar.
- Áudio segue pelo driver `null` (XAudio2/waveout foram desabilitados).
- Fonte: usa a fonte sprite embutida (sem GDI/FreeType do sistema).
