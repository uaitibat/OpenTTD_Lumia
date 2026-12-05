$ErrorActionPreference = "Stop"

$name = $env:ASSET_NAME
if (-not $name) { $name = "OpenTTD-Lumia-arm.appx" }

# Localiza as ferramentas do Windows SDK (makeappx / signtool).
$sdkRoot = "C:\Program Files (x86)\Windows Kits\10\bin"
$ver = Get-ChildItem $sdkRoot -Directory | Where-Object { $_.Name -match '^10\.' } | Sort-Object Name -Descending | Select-Object -First 1
if (-not $ver) { throw "Windows SDK não encontrado em $sdkRoot" }
$makeappx = Join-Path $ver.FullName "x86\makeappx.exe"
$signtool = Join-Path $ver.FullName "x86\signtool.exe"

New-Item -ItemType Directory -Force output, staging | Out-Null
Remove-Item staging\* -Recurse -Force -ErrorAction SilentlyContinue

# Binário
$exe = Get-ChildItem -Path build -Filter openttd.exe -Recurse | Select-Object -First 1
if (-not $exe) { throw "openttd.exe não encontrado em build/" }
Copy-Item $exe.FullName staging/openttd.exe -Force

# Dados do jogo
foreach ($dir in @("lang")) {
    if (Test-Path "build/$dir") { Copy-Item "build/$dir" staging/$dir -Recurse -Force }
}
foreach ($dir in @("ai", "game")) {
    if (Test-Path "openttd/bin/$dir") { Copy-Item "openttd/bin/$dir" staging/$dir -Recurse -Force }
}

# OpenGFX (baseset) - necessário para o jogo iniciar
New-Item -ItemType Directory -Force staging/baseset | Out-Null
$zip = "opengfx.zip"
Invoke-WebRequest -Uri "https://cdn.openttd.org/opengfx-releases/0.6.0/opengfx-0.6.0-all.zip" -OutFile $zip -UseBasicParsing
Expand-Archive $zip -Force
$tar = Get-ChildItem . -Recurse -Filter *.tar | Where-Object { $_.FullName -notlike '*staging*' } | Select-Object -First 1
if ($tar) {
    & tar -xf $tar.FullName -C staging/baseset
    # Achata subpastas para a raiz de baseset
    Get-ChildItem staging/baseset -Directory | ForEach-Object {
        $d = $_
        Get-ChildItem $d.FullName -Force | ForEach-Object { Move-Item $_.FullName staging/baseset -Force }
        Remove-Item $d.FullName -Recurse -Force
    }
}

# Assets + manifesto
Copy-Item packaging/assets staging/Assets -Recurse -Force
Copy-Item packaging/Package.appxmanifest staging/Package.appxmanifest -Force

# Certificado de teste
$pwd = ConvertTo-SecureString -String "password" -Force -AsPlainText
$cert = New-SelfSignedCertificate -Type Custom `
    -Subject "CN=uaitibat" `
    -KeyUsage DigitalSignature `
    -FriendlyName "OpenTTD Lumia test" `
    -CertStoreLocation "Cert:\CurrentUser\My" `
    -TextExtension @("2.5.29.37={text}1.3.6.1.5.5.7.3.3")
Export-PfxCertificate -Cert $cert -FilePath output/cert.pfx -Password $pwd | Out-Null
Export-Certificate -Cert $cert -FilePath output/cert.cer -Force | Out-Null

# Empacota e assina
& $makeappx pack /v /d staging /p "output/$name"
if ($LASTEXITCODE -ne 0) { throw "makeappx falhou" }
& $signtool sign /fd sha256 /a /f output/cert.pfx /p password "output/$name"
if ($LASTEXITCODE -ne 0) { throw "signtool falhou" }

Write-Host "APPX pronto: output/$name"
