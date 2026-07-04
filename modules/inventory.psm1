<#
    inventory.psm1
    Responsabilidad unica: generar el inventario CSV de un respaldo y sus estadisticas.
#>

Import-Module (Join-Path $PSScriptRoot "filesystem.psm1") -Force -Global
Import-Module (Join-Path $PSScriptRoot "logger.psm1") -Force -Global
Import-Module (Join-Path $PSScriptRoot "utils.psm1") -Force -Global

function New-Inventory {
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath,

        [Parameter(Mandatory)]
        [string]$OutputCsv,

        [switch]$CalculateHash
    )

    if (-not (Test-Path $BackupPath)) {
        throw "La ruta de respaldo no existe: $BackupPath"
    }

    Write-Log -Level INFO -Message "Generando inventario de $BackupPath"

    $items = @()
    $files = Get-ChildItem -Path $BackupPath -File -Recurse -ErrorAction SilentlyContinue

    foreach ($file in $files) {
        $relative = $file.FullName.Substring($BackupPath.Length).TrimStart("\", "/")
        $carpetaOrigen = ($relative -split "[\\/]")[0]

        $hash = $null
        if ($CalculateHash) {
            $hash = Get-FileSha256 -Path $file.FullName
        }

        $items += [PSCustomObject]@{
            Ruta          = $file.FullName
            RutaRelativa  = $relative
            Nombre        = $file.Name
            Extension     = $file.Extension
            Tamano        = $file.Length
            SHA256        = $hash
            Fecha         = $file.LastWriteTime
            CarpetaOrigen = $carpetaOrigen
        }
    }

    $outputDir = Split-Path -Path $OutputCsv -Parent
    if ($outputDir -and -not (Test-Path $outputDir)) {
        New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
    }

    $items | Export-Csv -Path $OutputCsv -NoTypeInformation -Encoding UTF8

    Write-Log -Level INFO -Message "Inventario generado: $OutputCsv ($($items.Count) archivos)"

    # La coma evita que PowerShell desenvuelva el array a un objeto escalar cuando el
    # respaldo tiene exactamente un archivo (rompe ".Count" en quien llama).
    return ,$items
}

function Get-InventoryStatistics {
    param(
        [Parameter(Mandatory)]
        [object[]]$Items
    )

    $totalSize = ($Items | Measure-Object -Property Tamano -Sum).Sum
    if (-not $totalSize) { $totalSize = 0 }

    # @() fuerza array: sin esto, Where-Object con un solo resultado devuelve un
    # objeto escalar y ".Count" queda en blanco en vez de 1 (los PSCustomObject no
    # tienen Count intrinseco cuando no son coleccion).
    # La clasificacion por extension vive en utils.psm1 (Get-FileCategory) para que
    # backup.psm1 (respaldo por categoria) use exactamente el mismo criterio.
    $images = @($Items | Where-Object { (Get-FileCategory -Extension $_.Extension) -eq "Fotos" })
    $videos = @($Items | Where-Object { (Get-FileCategory -Extension $_.Extension) -eq "Videos" })
    $documents = @($Items | Where-Object { (Get-FileCategory -Extension $_.Extension) -eq "Documentos" })
    $audio = @($Items | Where-Object { (Get-FileCategory -Extension $_.Extension) -eq "Musica" })

    $topFolders = @($Items |
        Group-Object CarpetaOrigen |
        ForEach-Object {
            [PSCustomObject]@{
                Carpeta = $_.Name
                Tamano  = ($_.Group | Measure-Object -Property Tamano -Sum).Sum
            }
        } |
        Sort-Object -Property Tamano -Descending |
        Select-Object -First 5)

    return [PSCustomObject]@{
        TotalFiles     = $Items.Count
        TotalSize      = $totalSize
        TotalImages    = $images.Count
        TotalVideos    = $videos.Count
        TotalDocuments = $documents.Count
        TotalAudio     = $audio.Count
        TopFolders     = $topFolders
    }
}

Export-ModuleMember -Function New-Inventory, Get-InventoryStatistics
