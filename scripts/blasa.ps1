# Lance Blasa en une commande : l'application (passager + chauffeur) et l'API, à la même adresse.
# Usage : .\scripts\blasa.ps1 [-Build] [-Lang fr|ar]
#   -Build : recompile l'application (automatique au premier lancement).
# Prérequis : la base PostgreSQL (Docker) est démarrée.
param(
  [switch]$Build,
  [string]$Lang = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$web = "$root\apps\blasa_app\build\web"

if ($Build -or -not (Test-Path "$web\index.html")) {
  Write-Host "Compilation de l'application Blasa ..."
  $defines = @('--dart-define=SIMULATE_DRIVING=true')
  if ($Lang) { $defines += "--dart-define=BLASA_LANG=$Lang" }
  Push-Location "$root\apps\blasa_app"
  flutter build web @defines
  Pop-Location
}

Push-Location "$root\apps\api"
npm run -s migrate
npm run -s seed

$ip = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
  Where-Object { $_.InterfaceAlias -match 'Wi-?Fi|Wireless|Ethernet' -and $_.IPAddress -like '192.168.*' -and $_.IPAddress -notlike '192.168.56.*' } |
  Select-Object -First 1).IPAddress

Write-Host ""
Write-Host "Blasa sur ce PC       : http://localhost:3100"
if ($ip) { Write-Host "Blasa sur le téléphone : http://${ip}:3100  (même Wi-Fi)" }
Write-Host "Comptes : cliente@demo.test / demo-cliente  ·  chauffeur@demo.test / demo-chauffeur"
Write-Host "Ctrl+C pour arrêter."
Write-Host ""
npm run -s start
Pop-Location
