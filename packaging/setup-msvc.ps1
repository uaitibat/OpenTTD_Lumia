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

    # UWP ARM32 (host x86 -> alvo arm), toolset v142
    $tmp = $env:RUNNER_TEMP
    $bat = Join-Path $tmp "ottd_vcvars.bat"
    $out = Join-Path $tmp "ottd_env.txt"
    @(
        '@echo off'
        ('call "{0}" x86_arm uwp -vcvars_ver=14.29' -f $vc)
        ('set > "{0}"' -f $out)
    ) | Set-Content -Path $bat -Encoding ASCII
    & cmd /c $bat | Out-Null
    if (-not (Test-Path $out)) { Fail "arquivo de ambiente não gerado" }

    $raw = Get-Content $out
    Write-Host "::warning::setup-msvc: linhas=$($raw.Count) primeiras=$(($raw | Select-Object -First 3) -join ' | ')"

    $keep = '^(PATH|INCLUDE|LIB|LIBPATH|VSINSTALLDIR|VCINSTALLDIR|VCToolsInstallDir|VSCMD_VER|VSCMD_ARG_TGT_ARCH|VSCMD_ARG_HOST_ARCH|WindowsSdkDir|WindowsSDKVersion|WindowsSdkVerBinPath|WindowsSDKLibVersion|UCRTSDKDIR|UniversalCRTSdkDir|UniversalCRTSdkDir_10|Platform|DevEnvDir|FrameworkDir|FrameworkVersion|LINK)$'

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
    $erros = ($raw | Where-Object { $_ -match '(?i)error|invalid' } | Select-Object -First 3) -join ' | '
    Write-Host "::warning::setup-msvc: nomes=$($names -join ',') erros=$erros"
    if ($count -lt 3) { Fail "poucas variaveis exportadas ($count)" }
    Write-Host "::warning::setup-msvc: exportadas $count variaveis"
}
catch {
    Fail "excecao: $($_.Exception.Message)"
}
