<#
    report.psm1
    Responsabilidad unica: generar el reporte HTML de un respaldo.
    Nunca debe calcular estadisticas por si mismo (eso es de inventory.psm1).
#>

Import-Module (Join-Path $PSScriptRoot "utils.psm1") -Force -Global
Import-Module (Join-Path $PSScriptRoot "logger.psm1") -Force -Global

function New-HtmlReport {
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Stats,

        [Parameter(Mandatory)]
        [PSCustomObject]$DeviceInfo,

        [Parameter(Mandatory)]
        [TimeSpan]$Duration,

        [object[]]$Errors = @(),

        [object[]]$Duplicates = @(),

        [Parameter(Mandatory)]
        [string]$OutputPath
    )

    $bytesPerSecond = if ($Duration.TotalSeconds -gt 0) { $Stats.TotalSize / $Duration.TotalSeconds } else { 0 }

    $topFoldersRows = ($Stats.TopFolders | ForEach-Object {
        "<tr><td>$($_.Carpeta)</td><td>$(ConvertTo-HumanSize -Bytes $_.Tamano)</td></tr>"
    }) -join "`n"

    $errorRows = if ($Errors.Count -gt 0) {
        ($Errors | ForEach-Object { "<li>$($_.Folder)</li>" }) -join "`n"
    } else {
        "<li>Sin errores</li>"
    }

    $duplicateRows = if ($Duplicates.Count -gt 0) {
        ($Duplicates | ForEach-Object { "<tr><td>$($_.SHA256)</td><td>$($_.Count)</td><td>$(ConvertTo-HumanSize -Bytes $_.TotalSize)</td></tr>" }) -join "`n"
    } else {
        "<tr><td colspan='3'>Sin duplicados</td></tr>"
    }

    $html = @"
<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="UTF-8">
<title>Reporte de respaldo - $($DeviceInfo.Model)</title>
<style>
  body { font-family: Segoe UI, Arial, sans-serif; margin: 2rem; color: #222; }
  h1 { border-bottom: 2px solid #444; padding-bottom: .5rem; }
  table { border-collapse: collapse; width: 100%; margin-bottom: 1.5rem; }
  th, td { border: 1px solid #ccc; padding: .4rem .6rem; text-align: left; }
  th { background: #f0f0f0; }
  .summary { display: flex; gap: 2rem; flex-wrap: wrap; margin-bottom: 1.5rem; }
  .card { border: 1px solid #ccc; border-radius: 6px; padding: 1rem; min-width: 150px; }
  .card h3 { margin: 0 0 .3rem 0; font-size: .9rem; color: #666; }
  .card p { margin: 0; font-size: 1.4rem; font-weight: bold; }
</style>
</head>
<body>
  <h1>Reporte de respaldo</h1>
  <p><strong>Dispositivo:</strong> $($DeviceInfo.Model) ($($DeviceInfo.Serial))</p>
  <p><strong>Fecha:</strong> $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")</p>
  <p><strong>Duracion:</strong> $(Format-Time -Duration $Duration)</p>
  <p><strong>Velocidad promedio:</strong> $(Format-Speed -BytesPerSecond $bytesPerSecond)</p>

  <div class="summary">
    <div class="card"><h3>Archivos totales</h3><p>$($Stats.TotalFiles)</p></div>
    <div class="card"><h3>Imagenes</h3><p>$($Stats.TotalImages)</p></div>
    <div class="card"><h3>Videos</h3><p>$($Stats.TotalVideos)</p></div>
    <div class="card"><h3>Documentos</h3><p>$($Stats.TotalDocuments)</p></div>
    <div class="card"><h3>Audios</h3><p>$($Stats.TotalAudio)</p></div>
    <div class="card"><h3>Espacio usado</h3><p>$(ConvertTo-HumanSize -Bytes $Stats.TotalSize)</p></div>
  </div>

  <h2>Carpetas mas grandes</h2>
  <table>
    <tr><th>Carpeta</th><th>Tamano</th></tr>
    $topFoldersRows
  </table>

  <h2>Duplicados</h2>
  <table>
    <tr><th>SHA256</th><th>Copias</th><th>Tamano total</th></tr>
    $duplicateRows
  </table>

  <h2>Errores</h2>
  <ul>
    $errorRows
  </ul>
</body>
</html>
"@

    $outputDir = Split-Path -Path $OutputPath -Parent
    if ($outputDir -and -not (Test-Path $outputDir)) {
        New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
    }

    $html | Out-File -FilePath $OutputPath -Encoding UTF8

    Write-Log -Level INFO -Message "Reporte generado: $OutputPath"

    return $OutputPath
}

Export-ModuleMember -Function New-HtmlReport
