#Requires -Version 5.1
<#
    scripts/report.ps1
    Entrypoint: genera el reporte HTML de un respaldo usando su inventory.csv.
#>

param(
    [Parameter(Mandatory)]
    [string]$BackupPath,

    [string]$Model = "Desconocido",
    [string]$Serial = "Desconocido"
)

$root = Split-Path -Path $PSScriptRoot -Parent
Import-Module (Join-Path $root "modules\inventory.psm1") -Force
Import-Module (Join-Path $root "modules\duplicates.psm1") -Force
Import-Module (Join-Path $root "modules\report.psm1") -Force

$inventoryCsv = Join-Path $BackupPath "inventory.csv"

if (-not (Test-Path $inventoryCsv)) {
    throw "No se encontro inventory.csv en $BackupPath. Ejecuta scripts/inventory.ps1 primero."
}

$items = Import-Csv -Path $inventoryCsv
foreach ($item in $items) {
    $item.Tamano = [long]$item.Tamano
}

$stats = Get-InventoryStatistics -Items $items
$duplicates = Find-DuplicateFiles -InventoryItems $items
$deviceInfo = [PSCustomObject]@{ Model = $Model; Serial = $Serial }
$reportPath = Join-Path $BackupPath "report.html"

New-HtmlReport -Stats $stats -DeviceInfo $deviceInfo -Duration ([TimeSpan]::Zero) -Errors @() -Duplicates $duplicates -OutputPath $reportPath

Write-Host ""
Write-Host "Reporte generado en: $reportPath"
