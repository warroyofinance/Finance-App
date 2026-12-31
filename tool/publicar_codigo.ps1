# Publica el codigo fuente (lo pide la licencia GPL-3.0 de Cashew) en la rama "codigo" del
# repositorio publico. Sube solo los archivos del ultimo commit, sin historial ni datos.
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
if (git status --porcelain) { throw 'Hay cambios sin commit' }

# Nunca publicar correos personales, llaves ni datos.
$malo = git grep -nIiE '@gmail\.com|@outlook\.com|@hotmail\.com|ghp_[0-9a-z]{20}|github_pat_|PRIVATE KEY' -- . ':!tool/publicar_codigo.ps1' ':!LICENSE'
if ($malo) { $malo; throw 'Hay datos que no se deben publicar' }

$token = [Environment]::GetEnvironmentVariable('GH_TOKEN', 'User')
if (-not $token) { throw 'Falta GH_TOKEN' }
$auth = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("x-access-token:$token"))

$tmp = Join-Path $env:TEMP 'finance-codigo-publicar'
if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
New-Item -ItemType Directory $tmp | Out-Null
git archive --format=zip -o "$tmp.zip" HEAD
Expand-Archive "$tmp.zip" $tmp
Remove-Item "$tmp.zip"

Push-Location $tmp
git init -q -b codigo
git add -A
git -c user.name='Finance' -c user.email='finance@localhost' commit -q -m 'Codigo fuente de Finance'
git -c "http.https://github.com/.extraheader=AUTHORIZATION: basic $auth" push -q -f https://github.com/warroyofinance/Finance-App.git codigo
$ok = $LASTEXITCODE
Pop-Location
Remove-Item -Recurse -Force $tmp
if ($ok -ne 0) { throw 'Error al publicar' }
'Publicado en https://github.com/warroyofinance/Finance-App/tree/codigo'
