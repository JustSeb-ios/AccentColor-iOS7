# Accent Color para iOS 7.1.3

Tweak para iPad 3 (armv7) con iOS 7.1.3 que tiñe con el color que elijas las
superficies translúcidas del sistema, sin tocar el contenido que va encima.

**Descarga:** <https://github.com/JustSeb-ios/AccentColor-iOS7/releases/latest>  
**Repositorio:** <https://github.com/JustSeb-ios/AccentColor-iOS7>  
**Novedades:** [CHANGELOG.md](CHANGELOG.md) (español e inglés)

---

## Español

### Qué hace

Aplica el color elegido al fondo de:

- **Control Center** (el panel que sube desde abajo).
- **Notification Center** (la pantalla que baja desde arriba).
- **HUD de volumen** (el cuadro que aparece al subir o bajar el volumen).
- **Dock** (la barra de tareas con las apps fijas).
- **Carpetas** (el fondo difuminado al abrir una carpeta).

Puedes usar una **paleta de colores (sólidos y degradados fijos)** o escribir tu propio **HEX**. Cada superficie se puede activar o desactivar por separado, y hay un control de intensidad.

### Cómo funciona

El tweak se engancha a las vistas privadas de SpringBoard que dibujan esos
fondos. En lugar de reemplazar el fondo original, coloca una capa del color
elegido justo encima del desenfoque y **debajo de los iconos, controles y
textos**, así que el contenido sigue intacto y todo se puede desactivar sin
dejar rastro.

- En Control Center, Notification Center y el HUD detecta el `_UIBackdropView`
  (la vista del desenfoque) y respeta sus máscaras y esquinas redondeadas.
- Con **Reducir transparencia** activado, iOS sustituye el desenfoque por un
  fondo opaco. El tweak detecta ese caso y tiñe el fondo opaco que usa iOS, de
  modo que el color también se aplica.
- Con **Mejorar legibilidad** activado, oscurece ligeramente el tinte en las
  superficies con texto blanco (HUD, Notification Center, Dock y carpetas). El
  HUD es el que más se oscurece porque es el más pequeño y el que más lo
  necesita. En Control Center se usa el color exacto.
- Los cambios se guardan en
  `/var/mobile/Library/Preferences/com.sebas.accentcolor.plist` y se aplican al
  volver a abrir cada pantalla.

### Requisitos

- iPad 3 con iOS 7.1.3 y jailbreak (Cydia instalado).
- **PreferenceLoader** (normalmente ya viene con el jailbreak; si no,
  instálalo desde Cydia).
- No hace falta Xcode ni Theos en el iPad.

### Instalación

**Con Filza (lo más fácil):**

1. Abre en Safari del iPad:
   <https://github.com/JustSeb-ios/AccentColor-iOS7/releases/latest>
2. Descarga el archivo `.deb`.
3. Abre Filza, busca el `.deb` en Descargas y tócalo.
4. Elige **Instalar** y luego **Respring** (o reinicia SpringBoard).

**Con terminal (SSH):**

```sh
dpkg -i /ruta/al/com.sebas.accentcolor_1.1.1_iphoneos-arm.deb
killall -9 SpringBoard
```

### Configuración

Ve a **Ajustes > Accent Color**.

| Ajuste | Para qué sirve |
|---|---|
| **Paleta de colores** | Elige un color sólido o un degradado predefinido (opciones con “Degradé”). |
| **Color HEX propio** | Escribe `5AC8FA`, `#5AC8FA` o `5CF`. (los degradados solo desde la paleta). |
| **Intensidad** | 0.2 = muy transparente; 1.0 = color sólido. Por defecto 0.8. |
| **Mejorar legibilidad** | Oscurece un poco el tinte donde hay texto blanco. |
| **Aplicar en** | Activa o desactiva Control Center, Notification Center, HUD, Dock y carpetas. |

El campo HEX se actualiza al elegir un color o degradado de la paleta. Los degradados son fondos fijos (de arriba a abajo); no son transparencias del estilo iPhone 5s.

#### Paleta incluida

| Color | HEX | Color | HEX |
|---|---|---|---|
| Azul cielo | `5AC8FA` | Azul iOS | `007AFF` |
| Azul hielo | `9ED8F5` | Azul acero | `4A6FA5` |
| Azul marino | `1F3A5F` | Turquesa | `30B0C7` |
| Menta | `00C7BE` | Verde azulado | `2A9D8F` |
| Verde iOS | `34C759` | Verde bosque | `2E7D32` |
| Lima | `9ACD32` | Amarillo | `FFCC00` |
| Ámbar | `FFB300` | Dorado | `D4A017` |
| Naranja | `FF9500` | Coral | `FF6B4A` |
| Terracota | `C96A4B` | Rojo | `FF3B30` |
| Carmesí | `C62828` | Vino | `7B1E3A` |
| Rosa | `FF2D55` | Rosa palo | `E8A0BF` |
| Fucsia | `D63384` | Morado | `AF52DE` |
| Lavanda | `9B8AC4` | Violeta | `5E3A87` |
| Grafito | `3A3A3C` | Pizarra | `4A5568` |
| Arena | `C9B79C` | Blanco humo | `E5E5EA` |
| Negro suave | `1C1C1E` | | |

También incluye opciones **Degradé** (fijos, arriba→abajo): Azul, Atardecer, Océano, Menta, Noche, Fuego, Lavanda, Rosa.

### Compilar el `.deb` tú mismo

El repositorio ya incluye un flujo de **GitHub Actions** que compila el `.deb`
en la nube cada vez que subes un cambio:

1. Sube los archivos al repositorio.
2. Entra en **Actions > Build tweak**.
3. Al terminar, descarga el artefacto **AccentColor-deb**.

También puedes compilar en local con Theos:

```sh
make package FINALPACKAGE=1
```

El `Makefile` usa el SDK 9.3 y el workflow copia el stub `liblaunch.tbd` que
falta en ese SDK. Está pensado para iOS 7 / armv7.

### Estructura del proyecto

```text
Makefile
control
Tweak.xm
AccentColor.plist
CHANGELOG.md
layout/Library/PreferenceLoader/Preferences/AccentColor.plist
.github/workflows/build.yml
README.md
```

- `Makefile`: le dice a Theos cómo compilar para iOS 7 / armv7.
- `control`: datos del paquete que ve Cydia.
- `Tweak.xm`: el código del tweak.
- `AccentColor.plist`: indica a MobileSubstrate que el tweak solo se cargue en
  SpringBoard.
- `layout/...`: archivos que se instalan en el iPad.
- `.github/workflows/build.yml`: compilación automática en GitHub.

### Notas y límites

- En Notification Center, la pestaña **Hoy** usa texto oscuro y las pestañas
  **Todo/Perdidas** usan texto blanco. La mejora de legibilidad es un punto
  medio: oscurece un poco el fondo para favorecer el texto blanco.
- Si una pantalla no cambia al instante, ciérrala y vuelve a abrirla. Si sigue
  igual, haz un respring.
- El tweak solo actúa en SpringBoard; no modifica las apps.

---

## English

### What it does

Tints the background of:

- **Control Center** (the panel that slides up from the bottom).
- **Notification Center** (the screen that slides down from the top).
- **Volume HUD** (the box shown when changing the volume).
- **Dock** (the task bar with pinned apps).
- **Folders** (the blurred background shown when opening a folder).

Choose from the **palette** (solid colors and fixed gradients) or type your own **HEX** value. Every surface can be enabled or disabled separately, and the intensity is adjustable.

### How it works

The tweak hooks the private SpringBoard views that render those backgrounds.
Instead of replacing the original background, it places a colored layer right
above the blur and **below icons, controls and text**, so content stays intact
and everything can be disabled without leaving traces.

- For Control Center, Notification Center and the HUD it finds the
  `_UIBackdropView` (the blur view) and respects its masks and rounded corners.
- When **Reduce Transparency** is enabled, iOS replaces the blur with an opaque
  background. The tweak detects that case and tints the opaque background
  instead, so the color still applies.
- With **Improve legibility** on, it slightly darkens the tint on surfaces with
  white text (HUD, Notification Center, Dock and folders). The HUD gets the
  strongest adjustment because it is the smallest and needs it the most.
  Control Center keeps the exact color.
- Preferences are stored in
  `/var/mobile/Library/Preferences/com.sebas.accentcolor.plist` and applied
  when each surface is opened again.

### Requirements

- iPad 3 on iOS 7.1.3 with a jailbreak (Cydia installed).
- **PreferenceLoader** (usually included with the jailbreak; otherwise install
  it from Cydia).
- No Xcode or Theos needed on the iPad.

### Installation

**With Filza (easiest):**

1. Open this link in Safari on the iPad:
   <https://github.com/JustSeb-ios/AccentColor-iOS7/releases/latest>
2. Download the `.deb` file.
3. Open Filza, find the `.deb` in Downloads and tap it.
4. Tap **Install**, then **Respring** (or restart SpringBoard).

**From a terminal (SSH):**

```sh
dpkg -i /path/to/com.sebas.accentcolor_1.1.1_iphoneos-arm.deb
killall -9 SpringBoard
```

### Configuration

Go to **Settings > Accent Color**.

| Setting | What it does |
|---|---|
| **Color palette** | Pick a solid color or a preset gradient (entries labeled “Degradé”). |
| **Custom HEX color** | Type `5AC8FA`, `#5AC8FA` or `5CF` (gradients are palette-only). |
| **Intensity** | 0.2 = very transparent; 1.0 = solid color. Default 0.8. |
| **Improve legibility** | Slightly darkens the tint where white text is shown. |
| **Apply to** | Enable or disable Control Center, Notification Center, HUD, Dock and folders. |

The HEX field updates when you pick a palette entry. Gradients are fixed top-to-bottom fills (not iPhone 5s-style transparency).

### Building the `.deb` yourself

The repository includes a **GitHub Actions** workflow that builds the `.deb`
in the cloud whenever you push a change:

1. Upload the files to the repository.
2. Open **Actions > Build tweak**.
3. When it finishes, download the **AccentColor-deb** artifact.

You can also build locally with Theos:

```sh
make package FINALPACKAGE=1
```

The `Makefile` targets SDK 9.3 and the workflow copies the missing
`liblaunch.tbd` stub into that SDK. It is meant for iOS 7 / armv7.

### Project layout

```text
Makefile
control
Tweak.xm
AccentColor.plist
CHANGELOG.md
layout/Library/PreferenceLoader/Preferences/AccentColor.plist
.github/workflows/build.yml
README.md
```

- `Makefile`: tells Theos how to build for iOS 7 / armv7.
- `control`: package metadata shown by Cydia.
- `Tweak.xm`: the tweak source.
- `AccentColor.plist`: MobileSubstrate filter, loads only inside SpringBoard.
- `layout/...`: files installed on the iPad.
- `.github/workflows/build.yml`: automatic GitHub build.

### Notes and limitations

- In Notification Center, the **Today** tab uses dark text while the
  **All/Missed** tabs use white text. Legibility mode is a compromise: it
  slightly darkens the background to favor white text.
- If a surface does not change immediately, close and reopen it. If it still
  does not change, respring.
- The tweak only runs inside SpringBoard; it does not modify apps.

---

## Version history

See [CHANGELOG.md](CHANGELOG.md) for the full bilingual changelog. Latest:
**1.1.1** adds fixed gradient options to the palette; **1.1.0** added the palette, Dock/folders, Reduce Transparency support and legibility.
