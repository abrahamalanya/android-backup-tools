#Requires -Version 5.1
<#
    scripts/duplicates.ps1
    Entrypoint: detecta archivos duplicados usando el inventory.csv de un respaldo.
#>

param(
    [Parameter(Mandatory)]
    [string]$BackupPath
)

$root = Split-Path -Path $PSScriptRoot -Parent
Import-Module (Join-Path $root "modules\duplicates.psm1") -Force

$inventoryCsv = Join-Path $BackupPath "inventory.csv"

if (-not (Test-Path $inventoryCsv)) {
    throw "No se encontro inventory.csv en $BackupPath. Ejecuta scripts/inventory.ps1 -CalculateHash primero."
}

$items = Import-Csv -Path $inventoryCsv
foreach ($item in $items) {
    $item.Tamano = [long]$item.Tamano
}

$duplicates = Find-DuplicateFiles -InventoryItems $items

Write-Host ""
if ($duplicates.Count -eq 0) {
    Write-Host "No se encontraron duplicados."
}
else {
    foreach ($group in $duplicates) {
        Write-Host "SHA256 $($group.SHA256) - $($group.Count) copias - $($group.TotalSize) bytes"
        $group.Files | ForEach-Object { Write-Host "  $_" }
    }
}
