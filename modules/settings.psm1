<#
    settings.psm1
    Responsabilidad unica: leer configuracion (config.json, folders.json).
    Ningun otro modulo debe leer estos archivos JSON directamente.
#>

function Get-ProjectRoot {
    Resolve-Path (Join-Path $PSScriptRoot "..")
}

function Get-Settings {
    $configPath = Join-Path (Get-ProjectRoot) "config\config.json"

    if (-not (Test-Path $configPath)) {
        throw "No se encontro config/config.json en $configPath"
    }

    $settings = Get-Content -Path $configPath -Raw | ConvertFrom-Json

    if ($settings.logsRoot -and -not [System.IO.Path]::IsPathRooted($settings.logsRoot)) {
        $settings.logsRoot = Join-Path (Get-ProjectRoot) $settings.logsRoot
    }

    return $settings
}

function Get-BackupFolders {
    $foldersPath = Join-Path (Get-ProjectRoot) "config\folders.json"

    if (-not (Test-Path $foldersPath)) {
        throw "No se encontro config/folders.json en $foldersPath"
    }

    return Get-Content -Path $foldersPath -Raw | ConvertFrom-Json
}

Export-ModuleMember -Function Get-ProjectRoot, Get-Settings, Get-BackupFolders
