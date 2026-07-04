<#
    backup.psm1
    Responsabilidad unica: orquestar y ejecutar respaldos.
    Nunca debe contener parseo directo de JSON (eso es de settings.psm1).
#>

Import-Module (Join-Path $PSScriptRoot "logger.psm1") -Force -Global
Import-Module (Join-Path $PSScriptRoot "settings.psm1") -Force -Global
Import-Module (Join-Path $PSScriptRoot "adb.psm1") -Force -Global
Import-Module (Join-Path $PSScriptRoot "filesystem.psm1") -Force -Global
Import-Module (Join-Path $PSScriptRoot "utils.psm1") -Force -Global

function Backup-Folder {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial,

        [Parameter(Mandatory)]
        [string]$RemoteFolder,

        [Parameter(Mandatory)]
        [string]$LocalRoot
    )

    $remotePath = "/sdcard/$RemoteFolder"
    $localPath = Join-Path $LocalRoot ($RemoteFolder.Replace("/", "\"))

    New-BackupDirectory -Path $localPath | Out-Null

    Write-Log -Level INFO -Message "Copiando $RemoteFolder"

    # "$remotePath/." (no $remotePath a secas) le dice a adb que copie el CONTENIDO de
    # la carpeta remota. Sin el "/.", como $localPath ya existe (se creo arriba), adb
    # pull anida la carpeta origen adentro (Download\Download\...) en vez de volcar los
    # archivos directamente en $localPath. Confirmado con una prueba real contra un
    # dispositivo (ver CLAUDE.md).
    # -Stream: se ve el progreso de adb en vivo en la consola (igual que en el script
    # original), en vez de quedar en silencio hasta que termina toda la carpeta.
    $result = Invoke-AdbCommand -AdbPath $AdbPath -Serial $Serial -Arguments @("pull", "$remotePath/.", $localPath) -Stream

    if ($result.ExitCode -eq 0) {
        Write-Log -Level INFO -Message "$RemoteFolder finalizado (OK)"
    }
    else {
        Write-Log -Level ERROR -Message "Error copiando $RemoteFolder"
    }

    return [PSCustomObject]@{
        Folder   = $RemoteFolder
        Success  = ($result.ExitCode -eq 0)
        ExitCode = $result.ExitCode
    }
}

function Invoke-FolderBackupSet {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial,

        [Parameter(Mandatory)]
        [string]$LocalRoot,

        [Parameter(Mandatory)]
        [string[]]$Folders
    )

    $results = @()

    foreach ($folder in $Folders) {
        $results += Backup-Folder -AdbPath $AdbPath -Serial $Serial -RemoteFolder $folder -LocalRoot $LocalRoot
    }

    return $results
}

function Backup-AndroidMedia {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial,

        [Parameter(Mandatory)]
        [string]$LocalRoot,

        [Parameter(Mandatory)]
        [string[]]$Folders
    )

    return Invoke-FolderBackupSet -AdbPath $AdbPath -Serial $Serial -LocalRoot $LocalRoot -Folders $Folders
}

function Backup-UserFolders {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial,

        [Parameter(Mandatory)]
        [string]$LocalRoot,

        [Parameter(Mandatory)]
        [string[]]$Folders
    )

    return Invoke-FolderBackupSet -AdbPath $AdbPath -Serial $Serial -LocalRoot $LocalRoot -Folders $Folders
}

function Resume-Backup {
    Write-Log -Level WARNING -Message "Resume-Backup no esta implementado todavia (roadmap v2.0 - respaldo incremental)."
    throw "Resume-Backup: pendiente de implementar (ver CLAUDE.md, roadmap v2.0)."
}

function Test-MtpDeviceConnected {
    $devices = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
        Where-Object { $_.FriendlyName -match "Android|MTP|ADB" -or $_.Class -eq "Portable Devices" -or $_.Class -eq "AndroidUsbDeviceClass" }

    return (@($devices).Count -gt 0)
}

function New-DeviceFolderName {
    param(
        [Parameter(Mandatory)]
        [string]$Model,

        [Parameter(Mandatory)]
        [string]$Serial
    )

    $safeModel = ($Model -replace "[^a-zA-Z0-9_-]", "_")
    return "${safeModel}_$Serial"
}

function Resolve-AuthorizedDevice {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath
    )

    $devices = Get-ConnectedDevices -AdbPath $AdbPath
    # @() fuerza array: con exactamente un dispositivo autorizado, Where-Object
    # devolveria un objeto escalar y ".Count" quedaria en blanco en vez de 1.
    $authorized = @($devices | Where-Object { $_.State -eq "device" })

    if ($authorized.Count -eq 0) {
        if (Test-MtpDeviceConnected) {
            Write-Host "Se detecto un dispositivo USB, pero ADB no puede comunicarse con el." -ForegroundColor Yellow
            Write-Host "Pasos a seguir en el telefono:"
            Write-Host "  1. Activa las Opciones de desarrollador (Ajustes > Info del telefono > toca 7 veces 'Numero de compilacion')."
            Write-Host "  2. Activa la 'Depuracion USB' dentro de Opciones de desarrollador."
            Write-Host "  3. Reconecta el cable y acepta el mensaje de autorizacion 'Permitir depuracion USB' en el telefono."
            Write-Host "  4. Si Windows no reconoce el dispositivo, instala los drivers ADB/USB del fabricante."
        }
        else {
            Write-Host "No se detecto ningun dispositivo Android conectado (ni por ADB ni por USB/MTP)." -ForegroundColor Yellow
            Write-Host "Conecta el telefono por USB y vuelve a intentarlo."
        }

        foreach ($device in $devices) {
            switch ($device.State) {
                "unauthorized" { Write-Host "Dispositivo $($device.Serial): no autorizado. Acepta el dialogo de depuracion USB en el telefono." -ForegroundColor Yellow }
                "offline"      { Write-Host "Dispositivo $($device.Serial): offline. Reconecta el cable USB." -ForegroundColor Yellow }
                "recovery"     { Write-Host "Dispositivo $($device.Serial): en modo recovery, no disponible para respaldo normal." -ForegroundColor Yellow }
                "sideload"     { Write-Host "Dispositivo $($device.Serial): en modo sideload, no disponible para respaldo normal." -ForegroundColor Yellow }
            }
        }

        throw "No hay dispositivos autorizados para respaldar."
    }

    return Get-SerialNumber -AdbPath $AdbPath
}

# Carpetas del telefono que alimentan cada categoria del respaldo por tipo de archivo
# (Backup-ByCategory). DCIM aparece en Fotos y en Videos porque la camara guarda ambos
# formatos mezclados en la misma carpeta; la separacion real ocurre despues, por
# extension de archivo (Get-FileCategory), no por carpeta de origen.
$script:CategorySourceFolders = @{
    "Fotos"      = @("DCIM", "Pictures")
    "Videos"     = @("DCIM", "Movies")
    "Musica"     = @("Music", "Recordings", "Podcasts", "Ringtones", "Notifications", "Alarms", "Audiobooks")
    "Documentos" = @("Documents", "Download")
}

function Start-Backup {
    $settings = Get-Settings
    $folders = Get-BackupFolders

    $adbPath = Get-AdbPath -ConfiguredPath $settings.adbPath

    if (-not (Test-Adb -AdbPath $adbPath)) {
        throw "adb.exe encontrado pero no responde correctamente ($adbPath)."
    }

    $serial = Resolve-AuthorizedDevice -AdbPath $adbPath
    $model = Get-DeviceModel -AdbPath $adbPath -Serial $serial
    $androidVersion = Get-AndroidVersion -AdbPath $adbPath -Serial $serial
    $storage = Get-StorageInfo -AdbPath $adbPath -Serial $serial
    $battery = Get-BatteryInfo -AdbPath $adbPath -Serial $serial

    $deviceFolderName = New-DeviceFolderName -Model $model -Serial $serial
    $deviceBackupRoot = Join-Path $settings.backupRoot $deviceFolderName
    New-BackupDirectory -Path $deviceBackupRoot | Out-Null

    $logFile = Join-Path $settings.logsRoot ("backup_{0}_{1:yyyyMMdd_HHmmss}.log" -f $deviceFolderName, (Get-Date))
    Initialize-Logger -LogPath $logFile

    Write-Log -Level INFO -Message "Inicio del respaldo"
    Write-Log -Level INFO -Message "Dispositivo: $model ($serial) - Android $androidVersion"
    if ($storage) { Write-Log -Level INFO -Message "Almacenamiento: usado $($storage.UsedKb) KB de $($storage.TotalKb) KB ($($storage.UsePercent))" }
    if ($battery) { Write-Log -Level INFO -Message "Bateria: $($battery.LevelPercent)%" }
    Write-Log -Level INFO -Message "Destino: $deviceBackupRoot"

    $userFolderNames = @("Documents", "Download")
    $allFolders = @($folders.include)
    $userFolders = $allFolders | Where-Object { $_ -in $userFolderNames }
    $mediaFolders = $allFolders | Where-Object { $_ -notin $userFolderNames }

    $startTime = Get-Date

    $results = @()
    if ($mediaFolders.Count -gt 0) {
        $results += Backup-AndroidMedia -AdbPath $adbPath -Serial $serial -LocalRoot $deviceBackupRoot -Folders $mediaFolders
    }
    if ($userFolders.Count -gt 0) {
        $results += Backup-UserFolders -AdbPath $adbPath -Serial $serial -LocalRoot $deviceBackupRoot -Folders $userFolders
    }

    $duration = (Get-Date) - $startTime

    # Se suma carpeta por carpeta (no Get-DirectorySize/Get-FileCount sobre todo
    # $deviceBackupRoot) para que el conteo no se contamine con contenido de otras
    # corridas anteriores o de Backup-ByCategory conviviendo en la misma carpeta del
    # dispositivo (mismo bug que motivo BytesByCategory en Backup-ByCategory).
    $totalBytes = 0
    $totalFiles = 0
    foreach ($folder in $allFolders) {
        $folderPath = Join-Path $deviceBackupRoot ($folder.Replace("/", "\"))
        $totalBytes += Get-DirectorySize -Path $folderPath
        $totalFiles += Get-FileCount -Path $folderPath
    }
    # @() fuerza array: con exactamente un error, Where-Object devolveria un objeto
    # escalar y ".Count" quedaria en blanco en vez de 1 (no se registraria el error).
    $errors = @($results | Where-Object { -not $_.Success })

    $bytesPerSecond = if ($duration.TotalSeconds -gt 0) { $totalBytes / $duration.TotalSeconds } else { 0 }

    Write-Log -Level INFO -Message "Archivos copiados: $totalFiles"
    Write-Log -Level INFO -Message "Tamano total: $(ConvertTo-HumanSize -Bytes $totalBytes)"
    Write-Log -Level INFO -Message "Duracion: $(Format-Time -Duration $duration)"
    Write-Log -Level INFO -Message "Velocidad promedio: $(Format-Speed -BytesPerSecond $bytesPerSecond)"

    if ($errors.Count -gt 0) {
        Write-Log -Level ERROR -Message "Carpetas con error: $(($errors | ForEach-Object { $_.Folder }) -join ', ')"
    }

    Write-Log -Level INFO -Message "Respaldo finalizado"

    return [PSCustomObject]@{
        DeviceFolderName = $deviceFolderName
        BackupPath       = $deviceBackupRoot
        Model            = $model
        Serial           = $serial
        AndroidVersion   = $androidVersion
        TotalFiles       = $totalFiles
        TotalBytes       = $totalBytes
        Duration         = $duration
        Results          = $results
        Errors           = $errors
    }
}

function Backup-ByCategory {
    param(
        [ValidateSet("Fotos", "Videos", "Musica", "Documentos")]
        [string[]]$Categories = @("Fotos", "Videos", "Musica", "Documentos")
    )

    $settings = Get-Settings

    $adbPath = Get-AdbPath -ConfiguredPath $settings.adbPath

    if (-not (Test-Adb -AdbPath $adbPath)) {
        throw "adb.exe encontrado pero no responde correctamente ($adbPath)."
    }

    $serial = Resolve-AuthorizedDevice -AdbPath $adbPath
    $model = Get-DeviceModel -AdbPath $adbPath -Serial $serial
    $androidVersion = Get-AndroidVersion -AdbPath $adbPath -Serial $serial

    $deviceFolderName = New-DeviceFolderName -Model $model -Serial $serial
    $deviceBackupRoot = Join-Path $settings.backupRoot $deviceFolderName
    New-BackupDirectory -Path $deviceBackupRoot | Out-Null

    $logFile = Join-Path $settings.logsRoot ("backup_categoria_{0}_{1:yyyyMMdd_HHmmss}.log" -f $deviceFolderName, (Get-Date))
    Initialize-Logger -LogPath $logFile

    Write-Log -Level INFO -Message "Inicio del respaldo por categoria: $($Categories -join ', ')"
    Write-Log -Level INFO -Message "Dispositivo: $model ($serial) - Android $androidVersion"
    Write-Log -Level INFO -Message "Destino: $deviceBackupRoot"

    # Cada carpeta de origen se copia una sola vez a una carpeta temporal (aunque
    # alimente varias categorias, como DCIM para Fotos y Videos); la separacion real
    # ocurre despues, clasificando por extension con Get-FileCategory.
    $sourceFolders = @($Categories | ForEach-Object { $script:CategorySourceFolders[$_] } | Select-Object -Unique)

    $stagingRoot = Join-Path $deviceBackupRoot "_staging_temp"
    Remove-BackupItem -Path $stagingRoot
    New-BackupDirectory -Path $stagingRoot | Out-Null

    $startTime = Get-Date
    Invoke-FolderBackupSet -AdbPath $adbPath -Serial $serial -LocalRoot $stagingRoot -Folders $sourceFolders | Out-Null

    $movedByCategory = @{}
    $bytesByCategory = @{}
    foreach ($cat in $Categories) { $movedByCategory[$cat] = 0; $bytesByCategory[$cat] = 0 }
    $skipped = 0
    $totalBytes = 0

    $files = Get-ChildItem -Path $stagingRoot -File -Recurse -ErrorAction SilentlyContinue

    foreach ($file in $files) {
        $category = Get-FileCategory -Extension $file.Extension

        if ($category -in $Categories) {
            $destDir = Join-Path $deviceBackupRoot $category
            New-BackupDirectory -Path $destDir | Out-Null

            $destPath = Get-UniqueDestinationPath -Path (Join-Path $destDir $file.Name)
            Move-Item -Path $file.FullName -Destination $destPath -Force

            $movedByCategory[$category]++
            $bytesByCategory[$category] += $file.Length
            $totalBytes += $file.Length
        }
        else {
            $skipped++
        }
    }

    Remove-BackupItem -Path $stagingRoot

    $duration = (Get-Date) - $startTime
    $totalFiles = ($movedByCategory.Values | Measure-Object -Sum).Sum

    foreach ($cat in $Categories) {
        Write-Log -Level INFO -Message "$cat -> $($movedByCategory[$cat]) archivos"
    }
    if ($skipped -gt 0) {
        Write-Log -Level WARNING -Message "$skipped archivos omitidos (no pertenecen a las categorias solicitadas: $($Categories -join ', '))"
    }
    Write-Log -Level INFO -Message "Tamano total: $(ConvertTo-HumanSize -Bytes $totalBytes)"
    Write-Log -Level INFO -Message "Duracion: $(Format-Time -Duration $duration)"
    Write-Log -Level INFO -Message "Respaldo por categoria finalizado"

    return [PSCustomObject]@{
        DeviceFolderName = $deviceFolderName
        BackupPath       = $deviceBackupRoot
        Model            = $model
        Serial           = $serial
        AndroidVersion   = $androidVersion
        Categories       = $Categories
        MovedByCategory  = $movedByCategory
        BytesByCategory  = $bytesByCategory
        Skipped          = $skipped
        TotalFiles       = $totalFiles
        TotalBytes       = $totalBytes
        Duration         = $duration
    }
}

Export-ModuleMember -Function Backup-Folder, Backup-AndroidMedia, Backup-UserFolders, Resume-Backup, Start-Backup, Backup-ByCategory, Test-MtpDeviceConnected, New-DeviceFolderName
