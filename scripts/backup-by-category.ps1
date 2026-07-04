#Requires -Version 5.1
<#
    scripts/backup-by-category.ps1
    Entrypoint: respalda el telefono organizado por tipo de archivo
    (Fotos/Videos/Musica/Documentos) en vez de espejar la estructura de carpetas
    del telefono. Modo aparte de scripts/backup.ps1 (que sigue respaldando
    DCIM/Pictures/etc tal cual).
#>

param(
    [ValidateSet("Fotos", "Videos", "Musica", "Documentos")]
    [string[]]$Categories = @("Fotos", "Videos", "Musica", "Documentos")
)

$root = Split-Path -Path $PSScriptRoot -Parent

Import-Module (Join-Path $root "modules\settings.psm1") -Force
Import-Module (Join-Path $root "modules\backup.psm1") -Force
Import-Module (Join-Path $root "modules\inventory.psm1") -Force
Import-Module (Join-Path $root "modules\verify.psm1") -Force
Import-Module (Join-Path $root "modules\duplicates.psm1") -Force
Import-Module (Join-Path $root "modules\report.psm1") -Force

$settings = Get-Settings

$backupResult = Backup-ByCategory -Categories $Categories

if ($settings.verifyBackup) {
    # Se verifica carpeta de categoria por carpeta de categoria, no todo BackupPath:
    # la carpeta del dispositivo puede convivir con un respaldo espejo (scripts/backup.ps1)
    # de una corrida anterior, y contar todo el directorio inflaria el "actual" con
    # archivos que esta corrida nunca toco.
    foreach ($cat in $Categories) {
        $categoryPath = Join-Path $backupResult.BackupPath $cat
        Test-BackupIntegrity -BackupPath $categoryPath -ExpectedFileCount $backupResult.MovedByCategory[$cat] -ExpectedTotalSize $backupResult.BytesByCategory[$cat] | Out-Null
    }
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

    New-HtmlReport -Stats $stats -DeviceInfo $deviceInfo -Duration $backupResult.Duration -Errors @() -Duplicates $duplicates -OutputPath $reportPath
}

Write-Host ""
Write-Host "Proceso terminado. Respaldo por categoria en: $($backupResult.BackupPath)"
foreach ($cat in $Categories) {
    Write-Host "  $cat -> $($backupResult.MovedByCategory[$cat]) archivos"
}
if ($backupResult.Skipped -gt 0) {
    Write-Host "  ($($backupResult.Skipped) archivos omitidos por no pertenecer a las categorias elegidas)"
}
