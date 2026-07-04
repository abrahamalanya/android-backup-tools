# Changelog

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.0.0/).

## [1.0.0] - 2026-07-03

### Agregado

* Arquitectura modular inicial: `logger`, `settings`, `utils`, `filesystem`, `adb`,
  `backup`, `inventory`, `verify`, `duplicates`, `report`, `restore`.
* Detección automática de ADB (PATH → config → rutas conocidas → Descargas → manual).
* Detección de dispositivo y de sus estados (`device`, `unauthorized`, `offline`,
  `recovery`, `sideload`), con instrucciones para el caso de conexión por MTP sin ADB.
* Respaldo completo por carpetas (`scripts/backup.ps1`), con subcarpeta automática
  por dispositivo dentro de `backupRoot`.
* Inventario CSV con hash SHA256 opcional (`scripts/inventory.ps1`).
* Verificación rápida (cantidad de archivos y tamaño) y profunda (hashes, archivos
  faltantes/modificados) (`scripts/verify.ps1`).
* Detección de duplicados por SHA256 (`scripts/duplicates.ps1`).
* Reporte HTML con resumen del respaldo (`scripts/report.ps1`).
* Restauración de carpetas hacia el dispositivo con confirmación antes de
  sobrescribir (`scripts/restore.ps1`).
* `config/config.json` y `config/folders.json`.

### Pendiente (ver roadmap en CLAUDE.md)

* `Resume-Backup` (respaldo incremental, v2.0) — solo declarada, sin implementar.
* Historial de respaldos y comparación entre respaldos.
* Restauración selectiva por archivo individual desde línea de comandos.
