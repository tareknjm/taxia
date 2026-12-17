# Prépare les deux apps web pour les ouvrir depuis un téléphone sur le même Wi-Fi.
# Usage : .\scripts\demo-telephone.ps1 [-Ip 192.168.1.6] [-Lang fr|ar]
param(
  [string]$Ip = '',
  [string]$Lang = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

if (-not $Ip) {
  $Ip = (Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.InterfaceAlias -match 'Wi-?Fi|Wireless|Ethernet' -and $_.IPAddress -like '192.168.*' -and $_.IPAddress -notlike '192.168.56.*' } |
    Select-Object -First 1).IPAddress
}
if (-not $Ip) { throw "Adresse du PC introuvable : relance avec -Ip <adresse>." }
Write-Host "Adresse du PC : $Ip"

$defines = @("--dart-define=API_URL=http://${Ip}:3100", "--dart-define=SIMULATE_DRIVING=true")
if ($Lang) { $defines += "--dart-define=BLASA_LANG=$Lang" }

foreach ($app in 'client_app', 'driver_app') {
  Write-Host "Compilation de $app ..."
  Push-Location "$root\apps\$app"
  flutter build web --no-wasm-dry-run @defines
  Pop-Location
}

# L'API accepte les pages servies depuis le PC.
$env:CORS_ORIGINS = "http://${Ip}:5001,http://${Ip}:5002,http://localhost:5001,http://localhost:5002"
Write-Host "Démarrage de l'API (base de données Docker déjà lancée) ..."
$api = Start-Process npm -ArgumentList '--prefix', "$root\apps\api", 'run', 'dev' -PassThru -WindowStyle Minimized
$client = Start-Process python -ArgumentList '-m', 'http.server', '5001', '--bind', '0.0.0.0', '-d', "$root\apps\client_app\build\web" -PassThru -WindowStyle Minimized
$driver = Start-Process python -ArgumentList '-m', 'http.server', '5002', '--bind', '0.0.0.0', '-d', "$root\apps\driver_app\build\web" -PassThru -WindowStyle Minimized

Write-Host ""
Write-Host "Sur le téléphone (même Wi-Fi) :"
Write-Host "  Client    : http://${Ip}:5001"
Write-Host "  Chauffeur : http://${Ip}:5002"
Write-Host ""
Write-Host "Appuie sur Entrée ici pour tout arrêter."
Read-Host | Out-Null
foreach ($p in $api, $client, $driver) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
