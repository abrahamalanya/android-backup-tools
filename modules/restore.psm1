<#
    restore.psm1
    Responsabilidad unica: restaurar informacion desde un respaldo hacia el dispositivo.
    Nunca debe sobrescribir en el dispositivo sin confirmacion explicita del usuario.
#>

Import-Module (Join-Path $PSScriptRoot "logger.psm1") -Force -Global
Import-Module (Join-Path $PSScriptRoot "adb.psm1") -Force -Global

function Test-RemotePathExists {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial,

        [Parameter(Mandatory)]
        [string]$RemotePath
    )

    $result = Invoke-AdbCommand -AdbPath $AdbPath -Serial $Serial -Arguments @("shell", "test -e `"$RemotePath`" && echo EXISTS || echo MISSING")
    return (($result.Output -join "") -match "EXISTS")
}

function Confirm-Overwrite {
    param(
        [Parameter(Mandatory)]
        [string]$Target
    )

    $answer = Read-Host "'$Target' ya existe en el dispositivo. Sobrescribir? (s/N)"
    return ($answer -match "^(s|S|y|Y)$")
}

function Restore-File {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial,

        [Parameter(Mandatory)]
        [string]$LocalFile,

        [Parameter(Mandatory)]
        [string]$RemotePath,

        [switch]$Force
    )

    if (-not (Test-Path $LocalFile)) {
        throw "El archivo local no existe: $LocalFile"
    }

    if (-not $Force -and (Test-RemotePathExists -AdbPath $AdbPath -Serial $Serial -RemotePath $RemotePath)) {
        if (-not (Confirm-Overwrite -Target $RemotePath)) {
            Write-Log -Level WARNING -Message "Restauracion de $RemotePath cancelada por el usuario"
            return [PSCustomObject]@{ Path = $RemotePath; Success = $false; Skipped = $true }
        }
    }

    $result = Invoke-AdbCommand -AdbPath $AdbPath -Serial $Serial -Arguments @("push", $LocalFile, $RemotePath) -Stream

    if ($result.ExitCode -eq 0) {
        Write-Log -Level INFO -Message "Restaurado: $RemotePath"
    }
    else {
        Write-Log -Level ERROR -Message "Error restaurando: $RemotePath"
    }

    return [PSCustomObject]@{ Path = $RemotePath; Success = ($result.ExitCode -eq 0); Skipped = $false }
}

function Restore-Folder {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial,

        [Parameter(Mandatory)]
        [string]$LocalFolder,

        [Parameter(Mandatory)]
        [string]$RemoteFolder,

        [switch]$Force
    )

    if (-not (Test-Path $LocalFolder)) {
        Write-Log -Level WARNING -Message "Carpeta local no encontrada, se omite: $LocalFolder"
        return [PSCustomObject]@{ Folder = $RemoteFolder; Success = $false; Skipped = $true }
    }

    if (-not $Force -and (Test-RemotePathExists -AdbPath $AdbPath -Serial $Serial -RemotePath $RemoteFolder)) {
        if (-not (Confirm-Overwrite -Target $RemoteFolder)) {
            Write-Log -Level WARNING -Message "Restauracion de $RemoteFolder cancelada por el usuario"
            return [PSCustomObject]@{ Folder = $RemoteFolder; Success = $false; Skipped = $true }
        }
    }

    Write-Log -Level INFO -Message "Restaurando $RemoteFolder"

    $result = Invoke-AdbCommand -AdbPath $AdbPath -Serial $Serial -Arguments @("push", $LocalFolder, $RemoteFolder) -Stream

    if ($result.ExitCode -eq 0) {
        Write-Log -Level INFO -Message "$RemoteFolder restaurado (OK)"
    }
    else {
        Write-Log -Level ERROR -Message "Error restaurando $RemoteFolder"
    }

    return [PSCustomObject]@{ Folder = $RemoteFolder; Success = ($result.ExitCode -eq 0); Skipped = $false }
}

function Restore-Backup {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial,

        [Parameter(Mandatory)]
        [string]$BackupPath,

        [Parameter(Mandatory)]
        [string[]]$Folders,

        [switch]$Force
    )

    $results = @()

    foreach ($folder in $Folders) {
        $localFolder = Join-Path $BackupPath ($folder.Replace("/", "\"))
        $remoteFolder = "/sdcard/$folder"

        $results += Restore-Folder -AdbPath $AdbPath -Serial $Serial -LocalFolder $localFolder -RemoteFolder $remoteFolder -Force:$Force
    }

    return $results
}

Export-ModuleMember -Function Test-RemotePathExists, Restore-File, Restore-Folder, Restore-Backup
