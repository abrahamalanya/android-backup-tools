<#
    adb.psm1
    Responsabilidad unica: toda la comunicacion con el dispositivo Android via ADB.
    Nunca debe contener logica de respaldo (eso vive en backup.psm1).
#>

Import-Module (Join-Path $PSScriptRoot "logger.psm1") -Force -Global

function Get-AdbPath {
    param(
        [string]$ConfiguredPath
    )

    # 1. PATH
    $inPath = Get-Command adb -ErrorAction SilentlyContinue
    if ($inPath) {
        Write-Log -Level DEBUG -Message "adb.exe encontrado en PATH: $($inPath.Source)"
        return $inPath.Source
    }

    # 2. config.json
    if ($ConfiguredPath -and (Test-Path $ConfiguredPath)) {
        Write-Log -Level DEBUG -Message "adb.exe encontrado via config.json: $ConfiguredPath"
        return $ConfiguredPath
    }

    # 3. rutas fijas conocidas
    $candidatePaths = @(
        "C:\Tools\platform-tools\adb.exe",
        "C:\platform-tools\adb.exe",
        "D:\platform-tools\adb.exe",
        (Join-Path $env:USERPROFILE "Downloads\platform-tools\adb.exe")
    )

    foreach ($candidate in $candidatePaths) {
        if (Test-Path $candidate) {
            Write-Log -Level DEBUG -Message "adb.exe encontrado en ruta conocida: $candidate"
            return $candidate
        }
    }

    # 4. Solicitar la ruta al usuario
    Write-Log -Level WARNING -Message "No se encontro adb.exe automaticamente."
    $manualPath = Read-Host "Ingresa la ruta completa a adb.exe"

    if ($manualPath -and (Test-Path $manualPath)) {
        return $manualPath
    }

    throw "No se pudo localizar adb.exe."
}

function Test-Adb {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath
    )

    & $AdbPath version *> $null
    return $LASTEXITCODE -eq 0
}

function Get-AdbVersion {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath
    )

    $output = & $AdbPath version 2>$null
    $match = $output | Select-String -Pattern "version (\S+)"

    if ($match) {
        return $match.Matches[0].Groups[1].Value
    }

    return $null
}

function Invoke-AdbCommand {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial,

        [Parameter(Mandatory)]
        [string[]]$Arguments,

        # -Stream deja que adb escriba directo a la consola (sin capturar), para que
        # el progreso en vivo de "adb pull"/"adb push" se vea igual que en el script
        # original del usuario. Sin esto, "2>&1" captura toda la salida en una
        # variable y el progreso queda invisible hasta que termina el comando entero.
        [switch]$Stream
    )

    $fullArgs = @()
    if ($Serial) {
        $fullArgs += @("-s", $Serial)
    }
    $fullArgs += $Arguments

    if ($Stream) {
        & $AdbPath @fullArgs
        return [PSCustomObject]@{
            Output   = $null
            ExitCode = $LASTEXITCODE
        }
    }

    $output = & $AdbPath @fullArgs 2>&1
    $exitCode = $LASTEXITCODE

    return [PSCustomObject]@{
        Output   = $output
        ExitCode = $exitCode
    }
}

function Get-ConnectedDevices {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath
    )

    $result = Invoke-AdbCommand -AdbPath $AdbPath -Arguments @("devices")
    $devices = @()

    foreach ($line in $result.Output) {
        if ($line -match "^\S+\s+\S+$" -and $line -notmatch "List of devices attached") {
            $parts = $line -split "\s+"
            $devices += [PSCustomObject]@{
                Serial = $parts[0]
                State  = $parts[1]
            }
        }
    }

    # La coma evita que PowerShell desenvuelva el array a un objeto escalar cuando hay
    # exactamente un dispositivo conectado (el caso mas comun), lo que rompe ".Count"
    # en quien llama a esta funcion.
    return ,$devices
}

function Get-DeviceState {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [Parameter(Mandatory)]
        [string]$Serial
    )

    $device = Get-ConnectedDevices -AdbPath $AdbPath | Where-Object { $_.Serial -eq $Serial }

    if (-not $device) {
        return "not_found"
    }

    return $device.State
}

function Get-DeviceModel {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial
    )

    $result = Invoke-AdbCommand -AdbPath $AdbPath -Serial $Serial -Arguments @("shell", "getprop", "ro.product.model")
    return ($result.Output | Select-Object -First 1).ToString().Trim()
}

function Get-AndroidVersion {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial
    )

    $result = Invoke-AdbCommand -AdbPath $AdbPath -Serial $Serial -Arguments @("shell", "getprop", "ro.build.version.release")
    return ($result.Output | Select-Object -First 1).ToString().Trim()
}

function Get-SerialNumber {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath
    )

    # @() fuerza array: con exactamente un dispositivo, Where-Object devolveria un
    # objeto escalar y ".Count" quedaria en blanco en vez de 1.
    $devices = @(Get-ConnectedDevices -AdbPath $AdbPath | Where-Object { $_.State -eq "device" })

    if ($devices.Count -eq 0) {
        throw "No hay dispositivos autorizados conectados."
    }

    if ($devices.Count -gt 1) {
        throw "Hay mas de un dispositivo conectado. Especifica el numero de serie."
    }

    return $devices[0].Serial
}

function Get-StorageInfo {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial
    )

    $result = Invoke-AdbCommand -AdbPath $AdbPath -Serial $Serial -Arguments @("shell", "df", "/sdcard")
    $dataLine = $result.Output | Select-Object -Last 1
    $parts = ($dataLine -replace "\s+", " ").Trim() -split " "

    if ($parts.Count -lt 5) {
        return $null
    }

    return [PSCustomObject]@{
        TotalKb     = $parts[1]
        UsedKb      = $parts[2]
        AvailableKb = $parts[3]
        UsePercent  = $parts[4]
    }
}

function Get-BatteryInfo {
    param(
        [Parameter(Mandatory)]
        [string]$AdbPath,

        [string]$Serial
    )

    $result = Invoke-AdbCommand -AdbPath $AdbPath -Serial $Serial -Arguments @("shell", "dumpsys", "battery")

    $level = ($result.Output | Select-String -Pattern "level:\s*(\d+)").Matches |
        ForEach-Object { $_.Groups[1].Value } | Select-Object -First 1

    $status = ($result.Output | Select-String -Pattern "status:\s*(\d+)").Matches |
        ForEach-Object { $_.Groups[1].Value } | Select-Object -First 1

    return [PSCustomObject]@{
        LevelPercent = $level
        StatusCode   = $status
    }
}

Export-ModuleMember -Function Get-AdbPath, Test-Adb, Get-AdbVersion, Invoke-AdbCommand, Get-ConnectedDevices, Get-DeviceState, Get-DeviceModel, Get-AndroidVersion, Get-SerialNumber, Get-StorageInfo, Get-BatteryInfo
