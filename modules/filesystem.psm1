<#
    filesystem.psm1
    Responsabilidad unica: operaciones sobre el sistema de archivos local.
    Nunca debe contener llamadas a ADB.
#>

function New-BackupDirectory {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -Path $Path)) {
        New-Item -ItemType Directory -Force -Path $Path | Out-Null
    }

    return $Path
}

function Remove-BackupItem {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (Test-Path -Path $Path) {
        Remove-Item -Path $Path -Recurse -Force
    }
}

function Test-BackupPath {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    return Test-Path -Path $Path
}

function Get-DirectorySize {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -Path $Path)) {
        return 0
    }

    $total = Get-ChildItem -Path $Path -File -Recurse -ErrorAction SilentlyContinue |
        Measure-Object -Property Length -Sum

    return [long]($total.Sum)
}

function Get-FileCount {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -Path $Path)) {
        return 0
    }

    return (Get-ChildItem -Path $Path -File -Recurse -ErrorAction SilentlyContinue | Measure-Object).Count
}

function Get-FileSha256 {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    return (Get-FileHash -Path $Path -Algorithm SHA256).Hash
}

function Get-UniqueDestinationPath {
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -Path $Path)) {
        return $Path
    }

    $dir = Split-Path -Path $Path -Parent
    $name = [System.IO.Path]::GetFileNameWithoutExtension($Path)
    $ext = [System.IO.Path]::GetExtension($Path)

    $counter = 2
    do {
        $candidate = Join-Path $dir "$name ($counter)$ext"
        $counter++
    } while (Test-Path -Path $candidate)

    return $candidate
}

Export-ModuleMember -Function New-BackupDirectory, Remove-BackupItem, Test-BackupPath, Get-DirectorySize, Get-FileCount, Get-FileSha256, Get-UniqueDestinationPath
