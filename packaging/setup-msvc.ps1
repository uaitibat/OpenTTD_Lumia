$ErrorActionPreference = "Stop"

function Fail([string]$msg) {
    Write-Host "::error::setup-msvc: $msg"
    exit 1
}

try {
    Write-Host "::warning::setup-msvc: iniciando"
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    $vsDir = (& $vswhere -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath | Select-Object -First 1).Trim()
    if (-not $vsDir) { Fail "vswhere não encontrou o Visual Studio" }
    $vc = Join-Path $vsDir "VC\Auxiliary\Build\vcvarsall.bat"
    if (-not (Test-Path $vc)) { Fail "vcvarsall.bat não encontrado: $vc" }
    if (-not $env:GITHUB_ENV) { Fail "GITHUB_ENV não definido" }

    $tmp = $env:RUNNER_TEMP
    $bat = Join-Path $tmp "ottd_vcvars.bat"
    $out = Join-Path $tmp "ottd_env.txt"
    $log = Join-Path $tmp "ottd_vcvars.log"

    $combos = @(
        'x86_arm uwp 10.0.19041.0 -vcvars_ver=14.29',
        'x86_arm uwp 10.0.19041.0',
        'x86_arm uwp -vcvars_ver=14.29',
        'x86_arm uwp',
        'x86_arm -vcvars_ver=14.29',
        'x86_arm',
        'amd64_arm uwp -vcvars_ver=14.29',
        'amd64_arm uwp',
        'arm uwp -vcvars_ver=14.29',
        'arm uwp'
    )

    $chosen = $null
    $raw = @()
    $tried = @()
    foreach ($c in $combos) {
        $lines = @(
            '@echo off'
            ('call "{0}" {1} > "{2}" 2>&1' -f $vc, $c, $log)
            ('set > "{0}"' -f $out)
        )
        ($lines -join "`r`n") + "`r`n" | Set-Content -Path $bat -Encoding ASCII -NoNewline
        Remove-Item $out -Force -ErrorAction SilentlyContinue
        & cmd /c $bat | Out-Null
        $candidate = @(Get-Content $out -ErrorAction SilentlyContinue)
        $hasInclude = ($candidate | Where-Object { $_ -match '^INCLUDE=' }).Count -gt 0
        $tried += "$c=$hasInclude"
        if ($hasInclude) { $chosen = $c; $raw = $candidate; break }
    }
    $logLines = (Get-Content $log -ErrorAction SilentlyContinue | Select-Object -First 6) -join ' | '
    Write-Host "::warning::setup-msvc: log=$logLines"
    Write-Host "::warning::setup-msvc: testados=$($tried -join ' | ') escolhido=$chosen"
    if (-not $chosen) { Fail "nenhuma combinacao vcvarsall definiu INCLUDE" }

    $keep = '^(Path|INCLUDE|LIB|LIBPATH|VSINSTALLDIR|VCINSTALLDIR|VCToolsInstallDir|VSCMD_VER|VSCMD_ARG_TGT_ARCH|VSCMD_ARG_HOST_ARCH|WindowsSdkDir|WindowsSDKVersion|WindowsSdkVerBinPath|WindowsSDKLibVersion|UCRTSDKDIR|UniversalCRTSdkDir|UniversalCRTSdkDir_10|Platform|DevEnvDir|FrameworkDir|FrameworkVersion|LINK)$'

    $count = 0
    $names = @()
    foreach ($line in $raw) {
        if ($line -match '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') {
            $name = $Matches[1]
            $value = $Matches[2]
            if ($name -match $keep -and $value) {
                Add-Content -Path $env:GITHUB_ENV -Value "$name=$value"
                $names += $name
                $count++
            }
        }
    }
    Write-Host "::warning::setup-msvc: exportadas=$count nomes=$($names -join ',')"
    if ($count -lt 3) { Fail "poucas variaveis exportadas ($count)" }
}
catch {
    Fail "excecao: $($_.Exception.Message)"
}
