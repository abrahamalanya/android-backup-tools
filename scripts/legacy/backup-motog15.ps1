# ============================
# CONFIGURACIÓN
# ============================

$ADB = (Get-Command adb -ErrorAction SilentlyContinue).Source

if (-not $ADB) {
    $ADB = "C:\Users\USER\Downloads\platform-tools\adb.exe"
}

if (-not (Test-Path $ADB)) {
    Write-Host "No se encontró adb.exe"
    exit
}

$DESTINO = "D:\hard\abrahamalanya\celular_motog15"
$LOG = "D:\hard\abrahamalanya\logs\backup_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

$CARPETAS = @(
    "DCIM",
    "Pictures",
    "Movies",
    "Documents",
    "Download",
    "Music",
    "Recordings",
    "Android/media"
)

# ============================
# FUNCIONES
# ============================

function Escribir-Log {
    param([string]$Mensaje)

    $fecha = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

    "$fecha  $Mensaje" | Tee-Object -FilePath $LOG -Append
}

function Copiar-Carpeta {

    param([string]$Carpeta)

    $origen = "/sdcard/$Carpeta"
    $destino = Join-Path $DESTINO $Carpeta.Replace("/","\")

    New-Item -ItemType Directory -Force -Path $destino | Out-Null

    Escribir-Log ""
    Escribir-Log "=========================================="
    Escribir-Log "Copiando $Carpeta"
    Escribir-Log "=========================================="

    & $ADB pull $origen $destino

    if($LASTEXITCODE -eq 0){
        Escribir-Log "OK"
    }
    else{
        Escribir-Log "ERROR"
    }
}

# ============================
# INICIO
# ============================

New-Item -ItemType Directory -Force $DESTINO | Out-Null

Escribir-Log "Inicio del respaldo"

& $ADB devices

foreach($c in $CARPETAS){

    Copiar-Carpeta $c

}

Escribir-Log ""
Escribir-Log "Respaldo finalizado"

Write-Host ""
Write-Host "Proceso terminado."
