# Compila la versión web de Finance y la publica en GitHub Pages:
#   https://warroyofinance.github.io/Finance-App/
# (rama gh-pages del mismo repositorio público de las versiones de Windows; solo la app
# compilada, nunca datos). Usa el token GH_TOKEN de las variables de entorno del usuario.
#
#   powershell -ExecutionPolicy Bypass -File tool\publicar_web.ps1 [-SinCompilar]
param([switch]$SinCompilar)

$ErrorActionPreference = 'Stop'
$raiz = Split-Path $PSScriptRoot -Parent
Set-Location $raiz

if (-not $SinCompilar) {
  & D:\flutter\bin\flutter.bat build web --release --base-href /Finance-App/
  if ($LASTEXITCODE -ne 0) { throw 'Error al compilar la version web' }
}

$token = [Environment]::GetEnvironmentVariable('GH_TOKEN', 'User')
if (-not $token) { throw 'Falta GH_TOKEN' }
$auth = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("x-access-token:$token"))

$tmp = Join-Path $env:TEMP 'finance-web-publicar'
if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
Copy-Item -Recurse build\web $tmp
New-Item -ItemType File (Join-Path $tmp '.nojekyll') | Out-Null

Push-Location $tmp
git init -q -b gh-pages
git add -A
git -c user.name='Finance' -c user.email='finance@localhost' commit -q -m 'Finance web'
# El token va solo en el encabezado de este push (no queda guardado en ninguna configuracion).
git -c "http.https://github.com/.extraheader=AUTHORIZATION: basic $auth" push -q -f https://github.com/warroyofinance/Finance-App.git gh-pages
$ok = $LASTEXITCODE
Pop-Location
Remove-Item -Recurse -Force $tmp
if ($ok -ne 0) { throw 'Error al publicar' }
'Publicado en https://warroyofinance.github.io/Finance-App/'
