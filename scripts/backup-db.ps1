# Sauvegarde la base dans backups\blasa-AAAAMMJJ-HHMMSS.dump (format compressé de pg_dump).
# Usage : .\scripts\backup-db.ps1 [-Container grand-taxi-db-1] [-Keep 14]
param(
  [string]$Container = 'grand-taxi-db-1',
  [string]$Database = 'taxi',
  [int]$Keep = 14
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $root 'backups'
New-Item -ItemType Directory -Force $dir | Out-Null
$file = Join-Path $dir ("blasa-{0:yyyyMMdd-HHmmss}.dump" -f (Get-Date))

# Dans le conteneur, puis copié : évite qu'un tube PowerShell abîme le binaire.
docker exec $Container pg_dump -U taxi -d $Database -Fc -f /tmp/blasa.dump
if ($LASTEXITCODE -ne 0) { throw "pg_dump a échoué (le conteneur $Container tourne-t-il ?)" }
docker cp "${Container}:/tmp/blasa.dump" $file
docker exec $Container rm -f /tmp/blasa.dump

if (-not (Test-Path $file) -or (Get-Item $file).Length -lt 1024) { throw "Sauvegarde vide ou absente : $file" }
Write-Host ("Sauvegarde : {0} ({1:N0} Ko)" -f $file, ((Get-Item $file).Length / 1KB))

# Rotation : on garde les $Keep dernières.
Get-ChildItem $dir -Filter 'blasa-*.dump' | Sort-Object LastWriteTime -Descending | Select-Object -Skip $Keep | Remove-Item -Force
