# Compila Finance en modo release y arma el instalador installer\Finance-Setup-<version>.exe
# con NSIS (el que trae electron-builder en la cache, o uno instalado).
#
#   powershell -ExecutionPolicy Bypass -File tool\crear_instalador.ps1 [-SinCompilar]
param([switch]$SinCompilar)

$ErrorActionPreference = 'Stop'
$raiz = Split-Path $PSScriptRoot -Parent
Set-Location $raiz

$version = (Select-String -Path pubspec.yaml -Pattern '^version:\s*([0-9.]+)').Matches[0].Groups[1].Value

if (-not $SinCompilar) {
  Get-Process Finance, Finance2 -ErrorAction SilentlyContinue | Stop-Process -Force
  & D:\flutter\bin\flutter.bat build windows --release
  if ($LASTEXITCODE -ne 0) { throw 'Error al compilar' }
}

# Bibliotecas de Visual C++ de 64 bits (makensis es de 32 bits y no veria las de System32).
New-Item -ItemType Directory -Force installer\vc | Out-Null
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
  Copy-Item "$env:WINDIR\System32\$dll" installer\vc\ -Force
}

$candidatos = @(
  "$env:LOCALAPPDATA\electron-builder\Cache\nsis\nsis-3.0.4.1\Bin\makensis.exe",
  "${env:ProgramFiles(x86)}\NSIS\makensis.exe",
  "$env:ProgramFiles\NSIS\makensis.exe"
)
$makensis = $candidatos | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $makensis) { throw 'No se encontro makensis.exe (NSIS)' }

& $makensis /V2 "/DVERSION=$version" installer\finance.nsi
if ($LASTEXITCODE -ne 0) { throw 'Error de NSIS' }
Get-Item "installer\Finance-Setup-$version.exe"
