$ErrorActionPreference = "Stop"

# Lumia/OpenTTD mobile: tratar toque como mouse na posição tocada, não como "mover cursor + clicar".
$ptr = "sdl2-src/src/video/winrt/SDL_winrtpointerinput.cpp"
$pt = (Get-Content $ptr -Raw).Replace("`r`n", "`n")
$old = @"
static bool WINRT_IsTouchEvent(Windows::UI::Input::PointerPoint ^ pointerPoint)
{
#if SDL_WINAPI_FAMILY_PHONE
    return true;
#else
    using namespace Windows::Devices::Input;
    switch (pointerPoint->PointerDevice->PointerDeviceType) {
    case PointerDeviceType::Touch:
    case PointerDeviceType::Pen:
        return true;
    default:
        return false;
    }
#endif
}
"@
$new = @"
static bool WINRT_IsTouchEvent(Windows::UI::Input::PointerPoint ^ pointerPoint)
{
    // UWP/OpenTTD no Lumia: entregar toque como mouse, sem cursor separado.
    return false;
}
"@
if (-not $pt.Contains($old)) { throw "WINRT_IsTouchEvent não encontrado" }
$pt = $pt.Replace($old, $new)
Set-Content -Path $ptr -Value $pt -NoNewline
