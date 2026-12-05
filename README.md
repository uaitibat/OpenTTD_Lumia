# OpenTTD Lumia (UWP ARM)

Build automático do OpenTTD 1.11.2 como app UWP **ARM32** para Windows 10 Mobile 1703 (Lumia 640 LTE).

## Como funciona

O workflow `.github/workflows/build-appx.yml` roda em `windows-latest` (GitHub Actions):

1. Baixa o fonte do OpenTTD 1.11.2.
2. Aplica `packaging/patch-source.ps1` (remove `winmm`/`imm32`, que não existem na partição de API UWP).
3. Compila com MSVC **ARM + UWP**, CMake `WindowsStore`, vcpkg triplet `arm-uwp`.
4. Gera os assets da Store e empacota/signa o `.appx` com `makeappx` + `signtool`.
5. Publica **sempre no mesmo release** (`lumia-latest`), sobrescrevendo os assets antigos.

## Disparar build

GitHub → aba **Actions** → **Build OpenTTD UWP (ARM) -> Release** → **Run workflow**.
Ou dar push em `main`/`master` (o push com o commit raiz não dispara; faça um push seguinte).

## Baixar e instalar

Release: `https://github.com/uaitibat/OpenTTD_Lumia/releases/tag/lumia-latest`

- Baixe `OpenTTD-Lumia-arm.appx` e `cert.cer`.
- No Lumia: **Developer Mode** ligado.
- Instale o `.cer` (Device Portal → Certificates, ou abra o arquivo).
- Instale o `.appx` pelo Device Portal ou `WinAppDeployCmd.exe install ...`.

## Status / avisos

Este é o **primeiro iteratedo**. Pontos que provavelmente vão precisar de ajuste após o
primeiro build (acompanhe o log do Actions):

- O OpenTTD foi escrito para Win32 desktop. Mesmo compilando com `WINAPI_FAMILY_APP`,
  algumas chamadas (`imm32`, `winmm`, `psapi`, filesystem) podem não estar na API UWP.
  Se o link ou a execução falhar, o próximo passo é habilitar o backend SDL2 no
  CMake e trocar o entrypoint por um `App` C++/CX (como o PPSSPP faz).
- O entrypoint do manifesto está como `openttd.exe`. Se o `makeappx`/deploy rejeitar,
  troque para uma classe `App` C++/CX.
- O app precisa gravar saves/config. Em UWP isso deve ir para `ApplicationData`,
  não para a pasta de instalação.

Os erros reais só aparecem no log do GitHub Actions — mande o trecho que eu ajusto
o pipeline/patch.
