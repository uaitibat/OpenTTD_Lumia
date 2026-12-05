$ErrorActionPreference = "Stop"
function Fail([string]$m) { Write-Host "::error::host-tools: $m"; exit 1 }

$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vsDir = (& $vswhere -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath | Select-Object -First 1).Trim()
$vc = Join-Path $vsDir "VC\Auxiliary\Build\vcvarsall.bat"
if (-not (Test-Path $vc)) { Write-Host "::error::host-tools: vcvarsall nao encontrado"; exit 1 }

$root = $env:GITHUB_WORKSPACE
$hostDir = Join-Path $root "host-build"
New-Item -ItemType Directory -Force $hostDir | Out-Null

$bat = Join-Path $env:RUNNER_TEMP "ottd_host_tools.bat"
$log = Join-Path $env:RUNNER_TEMP "ottd_host_tools.log"
$lines = @(
    '@echo off'
    ('call "{0}" x64' -f $vc)
    ('cd /d "{0}"' -f $hostDir)
    ('cmake "{0}\openttd" -G Ninja -DOPTION_TOOLS_ONLY=ON -DCMAKE_BUILD_TYPE=Release > "{1}" 2>&1' -f $root, $log)
    ('cmake --build . --config Release >> "{1}" 2>&1' -f $log)
)
($lines -join "`r`n") + "`r`n" | Set-Content -Path $bat -Encoding ASCII -NoNewline
try {
    & cmd /c $bat | Out-Null
}
catch {
    Fail "excecao: $($_.Exception.Message)"
}

$out = ((Get-Content $log -ErrorAction SilentlyContinue) -join "`n")
if ($env:GITHUB_STEP_SUMMARY) {
    Add-Content -Path $env:GITHUB_STEP_SUMMARY -Value "### host-tools`n`````$out`````"
}
Write-Host $out
if ($LASTEXITCODE -ne 0 -or -not (Test-Path (Join-Path $hostDir "strgen.cmake"))) {
    $tail = ($out -replace "`r", '' -replace "`n", ' | ')
    if ($tail.Length -gt 1500) { $tail = $tail.Substring($tail.Length - 1500) }
    Fail "exit=$LASTEXITCODE strgen=$(Test-Path (Join-Path $hostDir 'strgen.cmake')) tail=$tail"
}
Write-Host "::warning::MARKER host-tools: strgen.cmake gerado"
