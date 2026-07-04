<#
    verify.psm1
    Responsabilidad unica: verificar la integridad de un respaldo.
    Compara cantidad de archivos, tamano y hashes; detecta archivos faltantes.
#>

Import-Module (Join-Path $PSScriptRoot "filesystem.psm1") -Force -Global
Import-Module (Join-Path $PSScriptRoot "logger.psm1") -Force -Global

function Test-BackupIntegrity {
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath,

        [Parameter(Mandatory)]
        [int]$ExpectedFileCount,

        [Parameter(Mandatory)]
        [long]$ExpectedTotalSize
    )

    $actualFileCount = Get-FileCount -Path $BackupPath
    $actualTotalSize = Get-DirectorySize -Path $BackupPath

    $fileCountMatches = ($actualFileCount -eq $ExpectedFileCount)
    $sizeMatches = ($actualTotalSize -eq $ExpectedTotalSize)

    $result = [PSCustomObject]@{
        Passed           = ($fileCountMatches -and $sizeMatches)
        ExpectedFileCount = $ExpectedFileCount
        ActualFileCount   = $actualFileCount
        ExpectedTotalSize = $ExpectedTotalSize
        ActualTotalSize   = $actualTotalSize
        FileCountMatches  = $fileCountMatches
        SizeMatches       = $sizeMatches
    }

    if ($result.Passed) {
        Write-Log -Level INFO -Message "Verificacion OK: $actualFileCount archivos, $actualTotalSize bytes"
    }
    else {
        Write-Log -Level ERROR -Message "Verificacion con diferencias: esperado $ExpectedFileCount archivos / $ExpectedTotalSize bytes, actual $actualFileCount archivos / $actualTotalSize bytes"
    }

    return $result
}

function Compare-Inventories {
    param(
        [Parameter(Mandatory)]
        [object[]]$ReferenceItems,

        [Parameter(Mandatory)]
        [object[]]$CurrentItems
    )

    $currentByPath = @{}
    foreach ($item in $CurrentItems) {
        $currentByPath[$item.RutaRelativa] = $item
    }

    $missing = @()
    $changed = @()

    foreach ($refItem in $ReferenceItems) {
        $match = $currentByPath[$refItem.RutaRelativa]

        if (-not $match) {
            $missing += $refItem
        }
        elseif ($refItem.SHA256 -and $match.SHA256 -and $refItem.SHA256 -ne $match.SHA256) {
            $changed += $refItem
        }
    }

    $referencePaths = @($ReferenceItems | ForEach-Object { $_.RutaRelativa })
    # @() fuerza array: con exactamente un archivo nuevo, Where-Object devolveria un
    # objeto escalar y ".Count" quedaria en blanco en vez de 1.
    $extra = @($CurrentItems | Where-Object { $_.RutaRelativa -notin $referencePaths })

    if ($missing.Count -gt 0) {
        Write-Log -Level ERROR -Message "Archivos faltantes detectados: $($missing.Count)"
    }

    return [PSCustomObject]@{
        Missing = $missing
        Changed = $changed
        Extra   = $extra
    }
}

Export-ModuleMember -Function Test-BackupIntegrity, Compare-Inventories
