# Publica en GitHub la version para Windows (la app se actualiza sola desde ahi).
#   powershell -ExecutionPolicy Bypass -File tool\publicar_release.ps1 -Ver 0.34.0 -Notas "..."
param([Parameter(Mandatory)][string]$Ver, [Parameter(Mandatory)][string]$Notas)
$ErrorActionPreference = 'Stop'
$token = [Environment]::GetEnvironmentVariable('GH_TOKEN', 'User')
if (-not $token) { throw 'Falta GH_TOKEN' }
$h = @{ Authorization = "Bearer $token"; Accept = 'application/vnd.github+json'; 'User-Agent' = 'finance-release' }
$archivo = Join-Path (Split-Path $PSScriptRoot -Parent) "installer\Finance-Setup-$Ver.exe"
if (-not (Test-Path $archivo)) { throw "No existe $archivo" }
# Primero como borrador: nadie recibe el aviso hasta que el instalador este completo.
$json = @{ tag_name = "flutter-v$Ver"; target_commitish = 'codigo'; name = "Finance $Ver"; body = $Notas; draft = $true; make_latest = 'false' } | ConvertTo-Json
$r = Invoke-RestMethod -Method Post -Headers $h -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($json)) -Uri 'https://api.github.com/repos/warroyofinance/Finance-App/releases'
$url = "https://uploads.github.com/repos/warroyofinance/Finance-App/releases/$($r.id)/assets?name=Finance-Setup-$Ver.exe"
$a = Invoke-RestMethod -Method Post -Headers $h -ContentType 'application/octet-stream' -InFile $archivo -Uri $url
if ($a.size -ne (Get-Item $archivo).Length) { throw 'El instalador no subio completo' }
$p = Invoke-RestMethod -Method Patch -Headers $h -ContentType 'application/json' -Body '{"draft":false,"make_latest":"false"}' -Uri $r.url
"$($p.html_url) draft=$($p.draft) $($a.name) $($a.size)"
