#Requires -Version 5.1
<#
    scripts/restore.ps1
    Entrypoint: restaura carpetas de un respaldo local hacia el dispositivo conectado.
    Nunca sobrescribe en el dispositivo sin confirmacion (salvo -Force).
#>

param(
    [Parameter(Mandatory)]
    [string]$BackupPath,

    [Parameter(Mandatory)]
    [string[]]$Folders,

    [switch]$Force
)

$root = Split-Path -Path $PSScriptRoot -Parent

Import-Module (Join-Path $root "modules\settings.psm1") -Force
Import-Module (Join-Path $root "modules\adb.psm1") -Force
Import-Module (Join-Path $root "modules\restore.psm1") -Force

$settings = Get-Settings

$adbPath = Get-AdbPath -ConfiguredPath $settings.adbPath

if (-not (Test-Adb -AdbPath $adbPath)) {
    throw "adb.exe encontrado pero no responde correctamente ($adbPath)."
}

$serial = Get-SerialNumber -AdbPath $adbPath

$results = Restore-Backup -AdbPath $adbPath -Serial $serial -BackupPath $BackupPath -Folders $Folders -Force:$Force

Write-Host ""
foreach ($result in $results) {
    $status = if ($result.Skipped) { "omitido" } elseif ($result.Success) { "OK" } else { "ERROR" }
    Write-Host "$($result.Folder): $status"
}
