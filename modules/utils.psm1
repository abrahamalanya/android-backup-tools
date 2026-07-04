<#
    utils.psm1
    Funciones auxiliares de formato, sin dependencias de ADB ni filesystem.
#>

$script:ImageExtensions = @(".jpg", ".jpeg", ".png", ".gif", ".webp", ".heic", ".bmp")
$script:VideoExtensions = @(".mp4", ".mov", ".avi", ".mkv", ".3gp", ".webm")
$script:DocumentExtensions = @(".pdf", ".doc", ".docx", ".xls", ".xlsx", ".ppt", ".pptx", ".txt", ".odt")
$script:AudioExtensions = @(".mp3", ".wav", ".m4a", ".ogg", ".opus", ".amr", ".flac")

function Get-FileCategory {
    param(
        [Parameter(Mandatory)]
        [string]$Extension
    )

    $ext = $Extension.ToLower()

    if ($ext -in $script:ImageExtensions) { return "Fotos" }
    if ($ext -in $script:VideoExtensions) { return "Videos" }
    if ($ext -in $script:AudioExtensions) { return "Musica" }
    if ($ext -in $script:DocumentExtensions) { return "Documentos" }
    return "Otros"
}

function ConvertTo-HumanSize {
    param(
        [Parameter(Mandatory)]
        [double]$Bytes
    )

    $units = "B", "KB", "MB", "GB", "TB"
    $value = [double]$Bytes
    $unitIndex = 0

    while ($value -ge 1024 -and $unitIndex -lt $units.Count - 1) {
        $value = $value / 1024
        $unitIndex++
    }

    return "{0:N2} {1}" -f $value, $units[$unitIndex]
}

function Format-Time {
    param(
        [Parameter(Mandatory)]
        [TimeSpan]$Duration
    )

    if ($Duration.TotalHours -ge 1) {
        return "{0}h {1}m {2}s" -f [int]$Duration.TotalHours, $Duration.Minutes, $Duration.Seconds
    }
    elseif ($Duration.TotalMinutes -ge 1) {
        return "{0}m {1}s" -f [int]$Duration.TotalMinutes, $Duration.Seconds
    }
    else {
        return "{0}s" -f [math]::Round($Duration.TotalSeconds, 1)
    }
}

function Format-Speed {
    param(
        [Parameter(Mandatory)]
        [double]$BytesPerSecond
    )

    return "{0}/s" -f (ConvertTo-HumanSize -Bytes $BytesPerSecond)
}

function Calculate-Percentage {
    param(
        [Parameter(Mandatory)]
        [double]$Part,

        [Parameter(Mandatory)]
        [double]$Total
    )

    if ($Total -eq 0) {
        return 0
    }

    return [math]::Round(($Part / $Total) * 100, 2)
}

Export-ModuleMember -Function Get-FileCategory, ConvertTo-HumanSize, Format-Time, Format-Speed, Calculate-Percentage
