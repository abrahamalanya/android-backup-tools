#Requires -Version 5.1
<#
    scripts/inventory.ps1
    Entrypoint: genera (o regenera) el inventario CSV de un respaldo ya existente.
#>

param(
    [Parameter(Mandatory)]
    [string]$BackupPath,

    [switch]$CalculateHash
)

$root = Split-Path -Path $PSScriptRoot -Parent
Import-Module (Join-Path $root "modules\inventory.psm1") -Force

$outputCsv = Join-Path $BackupPath "inventory.csv"
$items = New-Inventory -BackupPath $BackupPath -OutputCsv $outputCsv -CalculateHash:$CalculateHash

$stats = Get-InventoryStatistics -Items $items

Write-Host ""
Write-Host "Archivos: $($stats.TotalFiles)"
Write-Host "Imagenes: $($stats.TotalImages) | Videos: $($stats.TotalVideos) | Documentos: $($stats.TotalDocuments) | Audios: $($stats.TotalAudio)"
Write-Host "Inventario guardado en: $outputCsv"
