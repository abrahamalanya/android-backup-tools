# Android Backup Tool — CLAUDE.md

Este archivo es el contexto vivo del proyecto: se actualiza a medida que avanzamos.
La especificación completa (arquitectura, módulos, convenciones, roadmap) vive en
[INSTRUCCIONES.md](INSTRUCCIONES.md) — es la fuente de verdad para el diseño y no
debería cambiar salvo que cambie el alcance del proyecto.

---

## Estado actual

Fase: **v1.0–v1.3 implementadas**. Existe la estructura modular completa descrita en
INSTRUCCIONES.md (`modules/`, `scripts/`, `config/`), validada con:

* Parseo de sintaxis de todos los `.psm1`/`.ps1` (`[System.Management.Automation.Language.Parser]::ParseFile`).
* Carga real de todos los módulos (`Import-Module`) sin errores.
* Prueba funcional end-to-end con datos falsos (sin ADB/dispositivo real) de:
  `New-Inventory` → `Get-InventoryStatistics` → `Find-DuplicateFiles` →
  `Test-BackupIntegrity` → `New-HtmlReport`.

`scripts/backup.ps1` ya se probó **contra el Moto G15 real** del usuario (2026-07-03):
detección de ADB (encontrado en `C:\platform-tools\adb.exe`), detección de dispositivo
autorizado, `Get-DeviceModel`/`Get-AndroidVersion`/`Get-StorageInfo`/`Get-BatteryInfo`,
`Backup-Folder` con `adb pull` real, inventario, verificación y reporte HTML — todo
sobre la carpeta `Download` (7 archivos reales, 3.4 MB) como prueba acotada antes de
comprometerse a las ~160 GB completas del teléfono. Ver bug encontrado y corregido
más abajo.

`scripts/backup-by-category.ps1` (nuevo, 2026-07-04) también se probó contra el
mismo teléfono, acotado a `-Categories Documentos`: copió `Documents`+`Download` a
una carpeta temporal, clasificó por extensión y movió 4 archivos a `Documentos/`,
descartando 3 que no eran documentos (fotos, `Quick Share/`, etc.). Ver sección nueva
más abajo con el diseño y los bugs encontrados.

Lo que **todavía no** se probó: un respaldo completo (todas las carpetas de
`folders.json` a la vez, volumen grande), `Backup-ByCategory` con las 4 categorías
juntas (probamos solo `Documentos`), y `restore.psm1` con `adb push` real.

El script legacy (`scripts/legacy/backup-motog15.ps1`) ya no se usa — su lógica fue
extraída a los módulos (ver historial en este archivo antes del 2026-07-03).

## Desviaciones respecto a INSTRUCCIONES.md (decisiones deliberadas)

* Las carpetas de nivel superior `backup/`, `inventory/`, `reports/` del diagrama de
  estructura **no se crearon**: `backupRoot` vive fuera del repo
  (`D:\hard\abrahamalanya\Backups`), y `inventory.csv`/`report.html` de cada respaldo
  se guardan junto a los archivos copiados, dentro de la subcarpeta de ese dispositivo
  (no en carpetas separadas del proyecto). Solo `logs/` vive dentro del repo.
* Orden real en `scripts/backup.ps1`: **copiar → verificar → inventario → duplicados →
  reporte** (verificación *antes* del inventario, al revés que el diagrama de flujo de
  INSTRUCCIONES.md). Motivo: `inventory.csv` y `report.html` se escriben dentro de la
  misma carpeta que se está verificando; si el inventario se generara antes, la
  verificación contaría esos archivos de más y siempre fallaría por conteo.
* `Resume-Backup` (`backup.psm1`) está **declarada pero no implementada** — lanza un
  error explícito indicando que es v2.0. No se implementó una versión parcial a
  propósito (evitar lógica a medias).
* Los scripts de entrada declaran `#Requires -Version 5.1`, no `7.0` como pide
  INSTRUCCIONES.md. Motivo: la máquina del usuario solo tiene Windows PowerShell 5.1
  instalado (no `pwsh`/PS7), y el código no usa ninguna sintaxis exclusiva de PS7. Se
  bajó el requisito para poder probar contra el dispositivo real sin instalar nada.
  Si más adelante se instala PowerShell 7, subir el requisito de nuevo no debería
  romper nada.

## Gotchas de PowerShell descubiertos durante la implementación

Importantes para cualquier función nueva que se agregue a los módulos:

1. **Importar un módulo desde dentro de otro módulo requiere `-Global`.**
   Cuando `backup.psm1` hace `Import-Module settings.psm1 -Force` en su propio nivel
   superior (carga anidada), sin `-Global` las funciones importadas dejan de ser
   visibles para quien originalmente importó `settings.psm1` en el scope global (el
   script que llama). Sin este flag, `Get-Settings` desaparecía del scope global tan
   pronto se importaba `backup.psm1`. Todas las importaciones entre módulos en este
   proyecto usan `Import-Module ... -Force -Global`.
2. **Un array de un solo elemento se "desenvuelve" a un objeto escalar**, tanto al
   asignar el resultado de `Where-Object`/`Group-Object` (`$x = $items | Where-Object
   {...}`) como al hacer `return $array` desde una función. Si ese único elemento es
   un `PSCustomObject`, no tiene una propiedad `.Count` intrínseca (a diferencia de
   arrays reales), así que `$x.Count` da `blank`/`$null` en vez de `1`. Esto causó bugs
   reales y confirmados con pruebas (conteo de duplicados, videos/imágenes en
   estadísticas, detección de "cero dispositivos"). Mitigación aplicada en el código:
   * Envolver con `@(...)` justo antes de cualquier `.Count` sobre un resultado de
     pipeline: `@($items | Where-Object {...})`.
   * Anteponer coma al retornar una colección desde una función: `return ,$array`
     (si no, el límite de `return` vuelve a desenvolver un array de un elemento).
   * Los parámetros tipados como `[object[]]` no sufren esto (PowerShell fuerza el
     array al enlazar), pero las variables intermedias sí.
3. **`adb pull carpeta destino` anida la carpeta si `destino` ya existe.**
   `Backup-Folder` crea `$localPath` (ej. `...\Download`) antes de llamar a `adb pull`
   para asegurar que la carpeta exista. Pero si el destino de `adb pull` ya existe como
   carpeta, adb copia el origen *adentro* de él en vez de volcar su contenido — el
   resultado real contra el dispositivo fue `Download\Download\...` (anidado), no
   `Download\...`. Se confirmó y corrigió pasando `"$remotePath/."` (con el `/.` al
   final) como origen en vez de `$remotePath` a secas: eso le dice a adb que copie el
   *contenido* de la carpeta remota, sin importar si el destino ya existía. Esto
   también es lo que hace seguro reintentar/reejecutar un respaldo sobre el mismo
   destino (importante de cara a `Resume-Backup` en v2.0).

## Respaldo por categoría (Fotos/Videos/Musica/Documentos)

Agregado el 2026-07-04 a pedido del usuario: quería juntar todas las fotos, videos,
música o documentos del teléfono en una sola carpeta por tipo, en vez de la estructura
que espeja las carpetas del teléfono (`DCIM`, `Pictures`, `Movies`, etc). Problema real:
`DCIM` mezcla fotos y videos en la misma carpeta, así que "solo copiar una carpeta del
teléfono" no alcanza — hace falta clasificar por extensión de archivo.

Diseño (decidido con el usuario vía preguntas, no asumido):

* Es un **modo aparte** (`Backup-ByCategory` en `backup.psm1`, entrypoint
  `scripts/backup-by-category.ps1`), no reemplaza `Start-Backup`/`scripts/backup.ps1`.
  Ambos modos escriben dentro de la misma carpeta del dispositivo (`backupRoot\<modelo_serie>`)
  y pueden convivir.
* La clasificación por extensión vive en `utils.psm1` (`Get-FileCategory`), no en
  `inventory.psm1` como estaba antes — así `inventory.psm1` (estadísticas del reporte)
  y `backup.psm1` (respaldo por categoría) usan exactamente el mismo criterio, sin
  duplicar las listas de extensiones.
* Mapeo carpeta del teléfono → categoría (`$script:CategorySourceFolders` en
  `backup.psm1`): Fotos←`DCIM,Pictures`; Videos←`DCIM,Movies`; Musica←`Music,Recordings,
  Podcasts,Ringtones,Notifications,Alarms,Audiobooks`; Documentos←`Documents,Download`.
  `DCIM` se copia una sola vez aunque alimente dos categorías.
* Flujo: copia las carpetas de origen necesarias a una carpeta temporal
  (`_staging_temp`) dentro de la carpeta del dispositivo, clasifica cada archivo por
  extensión, lo mueve a `Fotos/`/`Videos/`/`Musica/`/`Documentos/` según corresponda
  (los que no matchean ninguna categoría pedida se descartan del staging, no se copian
  a disco), y borra el staging al final.
* Colisión de nombres: si dos archivos de origen distinto (ej. `Camera/` y
  `WhatsApp/` dentro de `DCIM`) tienen el mismo nombre al juntarlos en una sola
  carpeta plana, `Get-UniqueDestinationPath` (`filesystem.psm1`) le agrega
  ` (2)`, ` (3)`, etc. — nunca sobrescribe.

Bugs reales encontrados y corregidos probando esto contra el teléfono:

1. **La verificación contaba toda la carpeta del dispositivo, no solo lo que esta
   corrida tocó.** Como el modo por categoría convive con el modo espejo en la misma
   carpeta, `Test-BackupIntegrity` sobre `deviceBackupRoot` completo contaba también
   archivos de una corrida anterior (ej. la carpeta `Download` del respaldo espejo),
   dando siempre "diferencias" aunque el respaldo por categoría hubiera sido perfecto.
   Corregido en dos lugares: `Backup-ByCategory` ahora trackea bytes/archivos **por
   categoría** (`BytesByCategory`), y `scripts/backup-by-category.ps1` verifica
   carpeta de categoría por carpeta de categoría, no `BackupPath` entero. Se aplicó
   el mismo criterio en `Start-Backup` (suma por carpeta de `folders.json`, no
   `Get-DirectorySize`/`Get-FileCount` sobre todo `deviceBackupRoot`), por si el
   usuario corre `scripts/backup.ps1` dos veces o combina ambos modos.
2. Confirmado (no bug, comportamiento esperado): si se corre el mismo respaldo por
   categoría dos veces sin `Resume-Backup`/incremental (v2.0), los archivos se
   duplican con sufijo `(2)` en vez de pisarse — es lo que hace `Get-UniqueDestinationPath`
   a propósito, pero significa que re-correr este modo repetidamente acumula copias.

`inventory.csv`/`report.html` siguen resumiendo **todo** lo que hay en la carpeta del
dispositivo (no solo la corrida actual) — eso es intencional: reflejan el estado
acumulado del respaldo de ese teléfono, a diferencia de la verificación que sí debe
ser por corrida.

## Progreso en vivo de `adb pull`/`adb push` (Invoke-AdbCommand -Stream)

El script original del usuario mostraba el progreso nativo de `adb pull` en la
consola porque lo ejecutaba directo (`& $ADB pull ...`) sin capturar la salida. Al
modularizar, `Invoke-AdbCommand` empezó a capturar todo con `2>&1` (necesario para
poder loguear la salida de comandos como `getprop`/`dumpsys`/`devices`), y eso sin
querer apagaba el progreso: el usuario veía "Copiando DCIM" y silencio total hasta
que terminaba la carpeta entera.

Corregido agregando un switch `-Stream` a `Invoke-AdbCommand`: cuando se usa, adb
escribe directo a la consola (sin capturar `Output`), mostrando su progreso nativo
en vivo. `Backup-Folder` (pull) y `Restore-File`/`Restore-Folder` (push) usan
`-Stream`; los comandos de solo-lectura que necesitan parsear texto (`getprop`,
`dumpsys battery`, `df`, `devices`) siguen sin `-Stream` (capturados, sin progreso,
pero son instantáneos así que no hace falta).

Importante: como PowerShell ya carga las funciones de un módulo en memoria al hacer
`Import-Module`, este fix no afecta una corrida que ya estaba en curso — se nota
recién en la **siguiente** vez que se corra `scripts/backup.ps1` o
`scripts/backup-by-category.ps1`.

## Próximos pasos (roadmap v2.0)

* [ ] `Resume-Backup` real (respaldo incremental) en `backup.psm1`
* [ ] Historial de respaldos y comparación entre respaldos
* [ ] Restauración selectiva por archivo individual desde línea de comandos
      (`restore.psm1` ya tiene `Restore-File`, falta un entrypoint/UX para usarlo suelto)
* [ ] Probar el flujo completo contra un dispositivo Android real y ajustar el parseo
      de `adb shell dumpsys battery` / `df /sdcard` si el formato de salida difiere

## Notas de sesión

* 2026-07-03: Se renombró el CLAUDE.md original (spec completa) a INSTRUCCIONES.md.
  Este CLAUDE.md nuevo es el resumen/estado vivo.
* 2026-07-03: Definido `config/config.json` y `config/folders.json`.
* 2026-07-03: Creados los 11 módulos, los 6 scripts de entrada, README, CHANGELOG y
  .gitignore. Encontrados y corregidos varios bugs reales de manejo de arrays en
  PowerShell (ver sección "Gotchas" arriba) mediante pruebas funcionales con datos
  falsos, sin tocar el dispositivo real del usuario.
* 2026-07-03: Primera corrida real contra el Moto G15 del usuario (serie
  `ZY32LBXG5C`), acotada a la carpeta `Download` (7 archivos, 3.4 MB) para validar el
  pipeline completo antes de comprometerse a las ~160 GB del teléfono. Encontrado y
  corregido el bug de anidamiento de `adb pull` (ver "Gotchas" #3). `folders.json` se
  restauró a la lista completa después de la prueba. Falta correr un respaldo completo
  real (todas las carpetas) y probar `restore.psm1`.
* 2026-07-04: Agregado el modo de respaldo por categoría (`Backup-ByCategory`,
  `scripts/backup-by-category.ps1`) a pedido del usuario. Refactor: `Get-FileCategory`
  se movió de `inventory.psm1` a `utils.psm1` (fuente única de verdad para
  clasificación por extensión). Probado contra el Moto G15 real acotado a
  `-Categories Documentos`. Encontrado y corregido el bug de verificación
  contaminada entre modos (ver sección "Respaldo por categoría" arriba).
