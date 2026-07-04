# Android Backup Tool

Herramienta de línea de comandos en PowerShell para respaldar un dispositivo Android
a la PC mediante ADB (sin nube, sin cuentas, todo queda en tu disco). Incluye
inventario con hashes, verificación de integridad, detección de duplicados, reportes
HTML y un modo para organizar el respaldo por tipo de archivo (fotos/videos/música/
documentos) en vez de por carpeta del teléfono.

Ver [INSTRUCCIONES.md](INSTRUCCIONES.md) para la especificación completa del diseño
y [CLAUDE.md](CLAUDE.md) para el estado actual del proyecto (qué está probado, qué
falta, decisiones tomadas).

---

## 1. Requisitos

* **Windows con PowerShell** (5.1, el que ya viene instalado en Windows, o superior).
  No hace falta instalar nada aparte para esto.
* **ADB (Android Platform Tools)**. Si no lo tenés instalado, descargalo desde la
  [página oficial de Android](https://developer.android.com/tools/releases/platform-tools),
  descomprimilo en cualquier carpeta (ej. `C:\platform-tools`) y listo — el script lo
  detecta solo.
* **Depuración USB activada en el teléfono**:
  1. Ajustes → Información del teléfono → tocar 7 veces "Número de compilación"
     (esto activa las "Opciones de desarrollador").
  2. Ajustes → Opciones de desarrollador → activar "Depuración USB".
  3. Conectar el teléfono por cable USB a la PC. Va a aparecer un mensaje en el
     teléfono pidiendo autorizar la PC — aceptarlo (tildar "confiar siempre en esta
     PC" para no tener que repetirlo cada vez).

## 2. Primera vez que lo usás en una PC nueva

Antes de correr nada, revisá `config/config.json`:

* `"adbPath"`: dejalo vacío `""` si ADB está en el PATH o en una ruta habitual
  (`C:\platform-tools`, `C:\Tools\platform-tools`, `D:\platform-tools`, o la carpeta
  de Descargas). Si lo tenés en otro lado, poné ahí la ruta completa a `adb.exe`.
* `"backupRoot"`: la carpeta donde se van a guardar los respaldos. Tiene que ser una
  ruta que exista en **esa** PC (ej. `"C:\Backups"`). Si el disco/carpeta no existe,
  el script la crea, pero el disco sí tiene que existir.

No hace falta tocar nada más para empezar.

## 3. Uso

Todos los comandos se corren desde una terminal de PowerShell abierta **dentro de la
carpeta del proyecto** (clic derecho dentro de la carpeta → "Abrir en Terminal").

### Respaldo completo (recomendado para empezar)

Detecta el teléfono, copia todas las carpetas configuradas en `config/folders.json`
(fotos, videos, música, documentos, etc. tal como están organizadas en el teléfono),
genera inventario, verifica que todo se copió bien y arma un reporte HTML:

```powershell
./scripts/backup.ps1
```

Al terminar, el respaldo queda en `<backupRoot>\<modelo_numeroDeSerie>\`, con un
`report.html` que podés abrir en el navegador para ver el resumen.

### Respaldo solo de ciertos tipos de archivo

Si en vez de la estructura de carpetas del teléfono preferís todo junto por tipo
(por ejemplo, todas las fotos en una carpeta `Fotos/`, todos los videos en `Videos/`,
sin importar de qué carpeta del teléfono vinieron):

```powershell
./scripts/backup-by-category.ps1                          # las 4: Fotos, Videos, Musica, Documentos
./scripts/backup-by-category.ps1 -Categories Fotos,Videos  # solo estas dos
./scripts/backup-by-category.ps1 -Categories Musica        # solo música
```

Este modo convive con el respaldo completo (no lo reemplaza, no borra nada).

### Otros comandos (para respaldos ya hechos)

Regenerar el inventario CSV (lista de archivos con tamaño y hash):

```powershell
./scripts/inventory.ps1 -BackupPath "C:\Backups\motog15_XXXX" -CalculateHash
```

Verificar que un respaldo esté completo (agregá `-Deep` para comparar hashes y
detectar archivos faltantes o modificados desde la última vez):

```powershell
./scripts/verify.ps1 -BackupPath "C:\Backups\motog15_XXXX" -Deep
```

Buscar archivos duplicados (requiere haber corrido `inventory.ps1 -CalculateHash`
antes):

```powershell
./scripts/duplicates.ps1 -BackupPath "C:\Backups\motog15_XXXX"
```

Regenerar el reporte HTML:

```powershell
./scripts/report.ps1 -BackupPath "C:\Backups\motog15_XXXX"
```

Restaurar carpetas de un respaldo de vuelta al teléfono (pide confirmación antes de
sobrescribir algo que ya exista en el teléfono, salvo que agregues `-Force`):

```powershell
./scripts/restore.ps1 -BackupPath "C:\Backups\motog15_XXXX" -Folders "DCIM","Pictures"
```

## 4. Problemas comunes

* **"No pasa nada en la pantalla" mientras copia una carpeta pesada (`DCIM` sobre
  todo)**: es normal. `adb` va mostrando su propio progreso archivo por archivo, pero
  si hay un video grande en el medio, puede tardar sin imprimir nada nuevo por un
  rato. Si querés confirmar que sigue avanzando de verdad (y no se colgó), fijate el
  tamaño de la carpeta de destino en el Explorador de Windows cada tanto — si va
  creciendo, sigue copiando.
* **"No se pudo localizar adb.exe"**: instalá Android Platform Tools o completá
  `"adbPath"` en `config/config.json` con la ruta completa a `adb.exe`.
* **"No hay dispositivos autorizados para respaldar"**: revisá que el teléfono esté
  conectado por USB, con Depuración USB activada, y que hayas aceptado el mensaje de
  autorización en la pantalla del teléfono (si no aparece, desconectá y reconectá el
  cable).
* **Error de ruta / carpeta no encontrada**: revisá que `"backupRoot"` en
  `config/config.json` apunte a un disco que exista en esa PC.

## 5. Estado del proyecto

Ver la sección "Próximos pasos" en [CLAUDE.md](CLAUDE.md) para lo que falta
(respaldo incremental / `Resume-Backup`, historial de respaldos, restauración
selectiva por archivo desde la línea de comandos).
