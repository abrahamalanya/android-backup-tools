<#
    duplicates.psm1
    Responsabilidad unica: detectar archivos duplicados dentro de un respaldo.
    Comparacion siempre por SHA-256, nunca por nombre.
#>

Import-Module (Join-Path $PSScriptRoot "logger.psm1") -Force -Global

function Find-DuplicateFiles {
    param(
        [Parameter(Mandatory)]
        [object[]]$InventoryItems
    )

    # @() fuerza array en cada paso: con un solo resultado, Where-Object/ForEach-Object
    # devuelven un objeto escalar (no una coleccion), y como estos objetos ya tienen su
    # propia propiedad "Count" (copias por grupo), "$duplicates.Count" terminaria leyendo
    # esa propiedad en vez de contar cuantos grupos de duplicados hay.
    $withHash = @($InventoryItems | Where-Object { $_.SHA256 })

    if ($withHash.Count -eq 0) {
        Write-Log -Level WARNING -Message "El inventario no tiene hashes SHA256 calculados; no se pueden detectar duplicados."
        return ,@()
    }

    $groups = @($withHash | Group-Object -Property SHA256 | Where-Object { $_.Count -gt 1 })

    $duplicates = @($groups | ForEach-Object {
        [PSCustomObject]@{
            SHA256    = $_.Name
            Count     = $_.Count
            TotalSize = ($_.Group | Measure-Object -Property Tamano -Sum).Sum
            Files     = $_.Group | Select-Object -ExpandProperty Ruta
        }
    })

    Write-Log -Level INFO -Message "Grupos de duplicados encontrados: $($duplicates.Count)"

    # La coma evita que PowerShell "desenvuelva" el array a un objeto escalar cuando
    # hay exactamente un grupo de duplicados (mismo problema que el ".Count" de arriba,
    # pero esta vez al cruzar la frontera del return hacia quien llama a la funcion).
    return ,$duplicates
}

Export-ModuleMember -Function Find-DuplicateFiles
