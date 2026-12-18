# Restaure une sauvegarde dans une base NEUVE (jamais par-dessus la base en service).
# Usage : .\scripts\restore-db.ps1 -File backups\blasa-20261218-030000.dump [-Target taxi_restore]
param(
  [Parameter(Mandatory = $true)][string]$File,
  [string]$Container = 'grand-taxi-db-1',
  [string]$Target = 'taxi_restore'
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $File)) { throw "Fichier introuvable : $File" }
if ($Target -eq 'taxi') { throw "Refusé : restaure dans une autre base, puis bascule après vérification." }

docker cp $File "${Container}:/tmp/restore.dump"
docker exec $Container psql -U taxi -d postgres -c "DROP DATABASE IF EXISTS $Target"
docker exec $Container psql -U taxi -d postgres -c "CREATE DATABASE $Target"
docker exec $Container pg_restore -U taxi -d $Target --no-owner /tmp/restore.dump
$code = $LASTEXITCODE
docker exec $Container rm -f /tmp/restore.dump
if ($code -ne 0) { throw "pg_restore a signalé des erreurs (code $code)" }
$n = docker exec $Container psql -U taxi -d $Target -tAc "SELECT count(*) FROM users"
Write-Host "Base $Target restaurée : $n comptes. Pour l'utiliser : DATABASE_URL=postgres://taxi:...@.../$Target"
