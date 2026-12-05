$ErrorActionPreference = "Stop"

function Fail([string]$msg) {
    Write-Host "::error::setup-msvc: $msg"
    exit 1
}

try {
    Write-Host "::warning::setup-msvc: iniciando"
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    $vsDir = (& $vswhere -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath | Select-Object -First 1).Trim()
    Write-Host "::warning::setup-msvc: vswhere=$vsDir"
    if (-not $vsDir) { Fail "vswhere não encontrou o Visual Studio" }

    $vc = Join-Path $vsDir "VC\Auxiliary\Build\vcvarsall.bat"
    Write-Host "::warning::setup-msvc: vcvarsall=$vc"
    if (-not (Test-Path $vc)) { Fail "vcvarsall.bat não encontrado: $vc" }
    if (-not $env:GITHUB_ENV) { Fail "GITHUB_ENV não definido" }

    # UWP ARM32 (host x86 -> alvo arm), toolset v142 (único com ferramentas ARM)
    $cmdLine = '"{0}" x86_arm uwp -vcvars_ver=14.29 && set' -f $vc
    $raw = & cmd /c $cmdLine 2>&1

    $keep = '^(PATH|INCLUDE|LIB|LIBPATH|VSINSTALLDIR|VCINSTALLDIR|VCToolsInstallDir|VSCMD_VER|VSCMD_ARG_TGT_ARCH|VSCMD_ARG_HOST_ARCH|WindowsSdkDir|WindowsSDKVersion|WindowsSdkVerBinPath|WindowsSDKLibVersion|UCRTSDKDIR|UniversalCRTSdkDir|UniversalCRTSdkDir_10|Platform|DevEnvDir|FrameworkDir|FrameworkVersion|LINK)$'

    $count = 0
    foreach ($line in $raw) {
        if ($line -match '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') {
            $name = $Matches[1]
            if ($name -match $keep) {
                Add-Content -Path $env:GITHUB_ENV -Value "$name=$($Matches[2])"
                $count++
            }
        }
    }
    Write-Host "::warning::setup-msvc: exportadas $count variaveis"
}
catch {
    Fail "excecao: $($_.Exception.Message)"
}
