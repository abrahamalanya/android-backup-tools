# Android Backup Tool

## Descripción

Android Backup Tool es una herramienta de línea de comandos desarrollada en PowerShell que permite realizar respaldos completos de dispositivos Android utilizando ADB (Android Debug Bridge).

El objetivo principal es proporcionar una solución profesional para:

* Respaldar información del dispositivo.
* Restaurar respaldos.
* Generar inventarios.
* Verificar integridad.
* Detectar archivos duplicados.
* Crear reportes.
* Soportar respaldos incrementales.
* Mantener una arquitectura modular y fácilmente mantenible.

---

# Filosofía del proyecto

El proyecto NO debe implementarse como un único script de cientos de líneas.

Debe seguir una arquitectura modular donde cada módulo tenga una única responsabilidad.

Se prioriza:

* Código limpio
* Funciones pequeñas
* Separación de responsabilidades
* Configuración centralizada
* Reutilización
* Buen manejo de errores
* Registro completo de eventos (logs)

---

# Tecnologías

* PowerShell 7+
* ADB (Android Platform Tools)
* JSON para configuración
* CSV para inventarios
* HTML para reportes
* Git

No utilizar dependencias externas salvo que sean estrictamente necesarias.

---

# Objetivos funcionales

La herramienta debe ser capaz de:

1. Detectar ADB automáticamente.
2. Detectar dispositivos Android.
3. Detectar cuando un teléfono está conectado por MTP pero ADB no está disponible.
4. Obtener información del dispositivo.
5. Realizar respaldos completos.
6. Realizar respaldos incrementales.
7. Restaurar respaldos.
8. Generar inventarios.
9. Verificar integridad.
10. Detectar archivos duplicados.
11. Generar reportes.
12. Mantener historial de respaldos.

---

# Estructura del proyecto

```
android-backup-tool/

│
├── README.md
├── CLAUDE.md
├── LICENSE
├── CHANGELOG.md
├── .gitignore
│
├── config/
│   ├── config.json
│   └── folders.json
│
├── modules/
│   ├── adb.psm1
│   ├── backup.psm1
│   ├── restore.psm1
│   ├── inventory.psm1
│   ├── verify.psm1
│   ├── duplicates.psm1
│   ├── report.psm1
│   ├── filesystem.psm1
│   ├── logger.psm1
│   ├── settings.psm1
│   └── utils.psm1
│
├── scripts/
│   ├── backup.ps1
│   ├── restore.ps1
│   ├── inventory.ps1
│   ├── verify.ps1
│   ├── duplicates.ps1
│   └── report.ps1
│
├── backup/
│
├── inventory/
│
├── reports/
│
├── logs/
│
├── docs/
│   ├── installation.md
│   ├── configuration.md
│   ├── commands.md
│   ├── backup.md
│   ├── restore.md
│   ├── verify.md
│   ├── inventory.md
│   └── report.md
│
└── tests/
```

---

# Arquitectura

La aplicación estará dividida en módulos.

Cada módulo tendrá una única responsabilidad.

Nunca mezclar lógica de respaldo con lógica de reportes.

Nunca mezclar acceso a ADB con acceso al sistema de archivos.

---

# Módulos

## adb.psm1

Responsabilidad:

Toda la comunicación con Android.

Funciones esperadas:

* Get-AdbPath
* Test-Adb
* Get-AdbVersion
* Run-AdbCommand
* Get-ConnectedDevices
* Get-DeviceState
* Get-DeviceModel
* Get-AndroidVersion
* Get-StorageInfo
* Get-BatteryInfo
* Get-SerialNumber

No debe contener lógica de respaldo.

---

## backup.psm1

Responsabilidad:

Realizar respaldos.

Funciones:

* Start-Backup
* Backup-Folder
* Backup-Directory
* Backup-AndroidMedia
* Backup-UserFolders
* Resume-Backup

Debe registrar:

* inicio
* fin
* tiempo
* errores
* tamaño
* archivos copiados

---

## restore.psm1

Responsabilidad:

Restaurar información.

Debe permitir:

* restaurar carpeta
* restaurar archivo
* restaurar respaldo completo

Nunca sobrescribir sin confirmación.

---

## inventory.psm1

Responsabilidad:

Crear inventarios.

Debe generar:

CSV

Con columnas:

* Ruta
* Nombre
* Extensión
* Tamaño
* SHA256
* Fecha
* Carpeta origen

También deberá generar estadísticas.

---

## verify.psm1

Responsabilidad:

Verificar respaldos.

Debe comparar:

* cantidad de archivos
* tamaño
* hashes

Debe detectar archivos faltantes.

---

## duplicates.psm1

Responsabilidad:

Detectar archivos duplicados.

Comparar mediante:

SHA-256

Nunca por nombre.

---

## report.psm1

Responsabilidad:

Crear reportes HTML.

Debe mostrar:

* total de archivos
* total de imágenes
* total de videos
* total de documentos
* espacio ocupado
* carpetas más grandes
* duplicados
* fecha
* duración
* velocidad promedio

---

## logger.psm1

Responsabilidad:

Registrar eventos.

Niveles:

* INFO
* WARNING
* ERROR
* DEBUG

Formato:

```
YYYY-MM-DD HH:mm:ss [LEVEL] mensaje
```

---

## filesystem.psm1

Responsabilidad:

Operaciones sobre archivos.

Debe contener:

* creación de carpetas
* eliminación
* copias
* validaciones
* tamaños

---

## settings.psm1

Responsabilidad:

Leer configuración.

Nunca acceder directamente al JSON desde otros módulos.

---

## utils.psm1

Funciones auxiliares.

Ejemplos:

* ConvertTo-HumanSize
* Format-Time
* Format-Speed
* Calculate-Percentage

---

# Configuración

config.json

Ejemplo:

```json
{
  "adbPath": "",
  "backupRoot": "D:\\Backups\\Android",
  "generateInventory": true,
  "verifyBackup": true,
  "generateReport": true,
  "calculateHash": true,
  "logLevel": "INFO",
  "threads": 4
}
```

---

# Flujo de respaldo

```
Inicio

↓

Detectar ADB

↓

Buscar adb.exe

↓

Validar versión

↓

Detectar dispositivos

↓

Validar autorización

↓

Obtener información del teléfono

↓

Crear carpeta de respaldo

↓

Copiar carpetas

↓

Generar inventario

↓

Verificar respaldo

↓

Generar reporte

↓

Finalizar
```

---

# Detección automática de ADB

Orden:

1. PATH
2. config.json
3. C:\Tools\platform-tools
4. C:\platform-tools
5. D:\platform-tools
6. Descargas del usuario

Si no existe:

Solicitar la ruta.

---

# Detección del dispositivo

Detectar estados:

* device
* unauthorized
* offline
* recovery
* sideload

Mostrar mensajes claros para cada caso.

---

# Detección MTP

Si existe un dispositivo USB pero no ADB:

Mostrar instrucciones para:

* activar opciones de desarrollador
* activar depuración USB
* aceptar autorización
* instalar drivers

Nunca finalizar con un mensaje ambiguo.

---

# Carpetas a respaldar

Por defecto:

* DCIM
* Pictures
* Movies
* Documents
* Download
* Music
* Recordings
* Podcasts
* Ringtones
* Notifications
* Alarms
* Audiobooks
* Android/media

Excluir inicialmente:

* Android/data
* Android/obb

Estas carpetas podrán habilitarse mediante configuración.

---

# Inventario

El inventario debe generar:

CSV

Columnas:

* Ruta
* Nombre
* Extensión
* Peso
* SHA256
* Fecha de modificación

---

# Verificación

Debe comprobar:

* cantidad de archivos
* peso total
* hash
* diferencias

---

# Reportes

Generar HTML.

Resumen:

* imágenes
* videos
* documentos
* audios
* espacio usado
* velocidad de copia
* duración
* errores
* duplicados

---

# Registro (Logs)

Cada operación debe quedar registrada.

Ejemplo:

```
2026-07-03 18:00:00 [INFO] Inicio del respaldo

2026-07-03 18:05:32 [INFO] Copiando DCIM

2026-07-03 18:10:20 [INFO] DCIM finalizado

2026-07-03 18:25:44 [ERROR] Error copiando Movies

2026-07-03 18:40:12 [INFO] Respaldo finalizado
```

---

# Convenciones

* Utilizar PascalCase para funciones públicas.
* Utilizar camelCase para variables locales.
* Una función debe realizar una única tarea.
* No duplicar código.
* Documentar todas las funciones.
* Evitar rutas codificadas directamente en los módulos.
* Toda configuración debe provenir de `config.json`.

---

# Roadmap

## v1.0

* Detección automática de ADB
* Detección del dispositivo
* Respaldo completo
* Logs

## v1.1

* Inventario CSV
* Estadísticas
* Configuración por JSON

## v1.2

* Verificación
* SHA-256
* Duplicados

## v1.3

* Reportes HTML

## v2.0

* Respaldo incremental
* Restauración selectiva
* Historial de respaldos
* Comparación entre respaldos

---

# Objetivo final

Construir una herramienta profesional, modular, extensible y reutilizable para Windows que permita administrar respaldos de dispositivos Android mediante ADB con énfasis en confiabilidad, verificabilidad e integridad de los datos.
