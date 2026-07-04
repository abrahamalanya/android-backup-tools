#Requires -Version 5.1
<#
    scripts/verify.ps1
    Entrypoint: verifica un respaldo contra su inventory.csv.
    -Deep recalcula hashes y detecta archivos faltantes/modificados (mas lento).
#>

param(
    [Parameter(Mandatory)]
    [string]$BackupPath,

    [switch]$Deep
)

$root = Split-Path -Path $PSScriptRoot -Parent
Import-Module (Join-Path $root "modules\verify.psm1") -Force
Import-Module (Join-Path $root "modules\inventory.psm1") -Force

$inventoryCsv = Join-Path $BackupPath "inventory.csv"

if (-not (Test-Path $inventoryCsv)) {
    throw "No se encontro inventory.csv en $BackupPath. Ejecuta scripts/inventory.ps1 primero."
}

$reference = Import-Csv -Path $inventoryCsv
foreach ($item in $reference) {
    $item.Tamano = [long]$item.Tamano
}

$expectedCount = $reference.Count
$expectedSize = ($reference | Measure-Object -Property Tamano -Sum).Sum

$quickResult = Test-BackupIntegrity -BackupPath $BackupPath -ExpectedFileCount $expectedCount -ExpectedTotalSize $expectedSize

Write-Host ""
Write-Host "Verificacion rapida: $(if ($quickResult.Passed) { 'OK' } else { 'DIFERENCIAS DETECTADAS' })"
Write-Host "Archivos esperados: $($quickResult.ExpectedFileCount) | actuales: $($quickResult.ActualFileCount)"
Write-Host "Tamano esperado: $($quickResult.ExpectedTotalSize) | actual: $($quickResult.ActualTotalSize)"

if ($Deep) {
    $tempCsv = Join-Path ([System.IO.Path]::GetTempPath()) "verify_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
    $current = New-Inventory -BackupPath $BackupPath -OutputCsv $tempCsv -CalculateHash

    $comparison = Compare-Inventories -ReferenceItems $reference -CurrentItems $current

    Write-Host ""
    Write-Host "Verificacion profunda (SHA256):"
    Write-Host "Faltantes: $($comparison.Missing.Count)"
    Write-Host "Modificados: $($comparison.Changed.Count)"
    Write-Host "Nuevos (no estaban en el inventario original): $($comparison.Extra.Count)"

    Remove-Item -Path $tempCsv -ErrorAction SilentlyContinue
}
