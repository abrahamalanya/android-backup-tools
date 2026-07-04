<#
    logger.psm1
    Responsabilidad unica: registrar eventos (INFO, WARNING, ERROR, DEBUG)
    en consola y en el archivo de log activo.
#>

$script:LogFilePath = $null

function Initialize-Logger {
    param(
        [Parameter(Mandatory)]
        [string]$LogPath
    )

    $logDir = Split-Path -Path $LogPath -Parent
    if ($logDir -and -not (Test-Path -Path $logDir)) {
        New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    }

    $script:LogFilePath = $LogPath
}

function Write-Log {
    param(
        [Parameter(Mandatory)]
        [ValidateSet("INFO", "WARNING", "ERROR", "DEBUG")]
        [string]$Level,

        [Parameter(Mandatory)]
        [string]$Message
    )

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "$timestamp [$Level] $Message"

    $color = switch ($Level) {
        "INFO"    { "Gray" }
        "WARNING" { "Yellow" }
        "ERROR"   { "Red" }
        "DEBUG"   { "DarkGray" }
    }

    Write-Host $line -ForegroundColor $color

    if ($script:LogFilePath) {
        Add-Content -Path $script:LogFilePath -Value $line
    }
}

Export-ModuleMember -Function Initialize-Logger, Write-Log
