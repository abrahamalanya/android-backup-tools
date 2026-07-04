#Requires -Version 5.1
<#
    scripts/backup.ps1
    Entrypoint: ejecuta el flujo completo de respaldo
    (ADB -> dispositivo -> copiar carpetas -> inventario -> verificacion -> reporte).
#>

$root = Split-Path -Path $PSScriptRoot -Parent

Import-Module (Join-Path $root "modules\settings.psm1") -Force
Import-Module (Join-Path $root "modules\backup.psm1") -Force
Import-Module (Join-Path $root "modules\inventory.psm1") -Force
Import-Module (Join-Path $root "modules\verify.psm1") -Force
Import-Module (Join-Path $root "modules\duplicates.psm1") -Force
Import-Module (Join-Path $root "modules\report.psm1") -Force

$settings = Get-Settings

$backupResult = Start-Backup

# La verificacion corre antes de generar inventory.csv/report.html: ambos se guardan
# dentro de BackupPath, y si se generaran antes inflarian el conteo de archivos que
# Start-Backup ya midio justo despues de copiar.
if ($settings.verifyBackup) {
    Test-BackupIntegrity -BackupPath $backupResult.BackupPath -ExpectedFileCount $backupResult.TotalFiles -ExpectedTotalSize $backupResult.TotalBytes | Out-Null
}

$items = @()
if ($settings.generateInventory) {
    $inventoryCsv = Join-Path $backupResult.BackupPath "inventory.csv"
    $items = New-Inventory -BackupPath $backupResult.BackupPath -OutputCsv $inventoryCsv -CalculateHash:$settings.calculateHash
}

$duplicates = @()
if ($items.Count -gt 0 -and $settings.calculateHash) {
    $duplicates = Find-DuplicateFiles -InventoryItems $items
}

if ($settings.generateReport -and $items.Count -gt 0) {
    $stats = Get-InventoryStatistics -Items $items
    $reportPath = Join-Path $backupResult.BackupPath "report.html"
    $deviceInfo = [PSCustomObject]@{ Model = $backupResult.Model; Serial = $backupResult.Serial }

    New-HtmlReport -Stats $stats -DeviceInfo $deviceInfo -Duration $backupResult.Duration -Errors $backupResult.Errors -Duplicates $duplicates -OutputPath $reportPath
}

Write-Host ""
Write-Host "Proceso terminado. Respaldo en: $($backupResult.BackupPath)"
