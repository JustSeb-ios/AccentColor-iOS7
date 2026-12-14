# Accent Color

Tweak de 32 bits para iOS 7, probado en iPad 3; iOS 8 probable, iOS 9 sin verificar. / 32-bit tweak for iOS 7, tested on iPad 3; iOS 8 likely, iOS 9 unverified.

[Descarga / Download](https://github.com/JustSeb-ios/AccentColor-iOS7/releases/latest) · [Novedades / Changelog](CHANGELOG.md)

---

## Español

### Qué hace

Tiñe el fondo de **Control Center**, **Notification Center**, el **HUD de volumen**, el **Dock** y las **carpetas**. Hay 31 colores y 8 degradados fijos (arriba → abajo), o puedes escribir tu HEX. Los degradados no son transparencias tipo iPhone 5s.

### Ajustes

- **Palette / Paleta**: color o degradado.
- **HEX**: `5AC8FA`, `#5AC8FA` o `5CF`.
- **Intensidad**: 0.2 claro, 1.0 sólido.
- **Legibilidad**: oscurece el tinte donde hay texto blanco (más en el HUD).
- **Aplicar en**: CC, NC, HUD, Dock, carpetas.
- **Respring** (arriba a la izquierda): reinicia SpringBoard.

### Instalación

Descarga el `.deb` con Safari y ábrelo en Filza → **Instalar** → **Respring**. Por SSH:

```sh
dpkg -i com.sebas.accentcolor_1.1.2_iphoneos-arm.deb
killall -9 backboardd
```

### Cómo funciona y límites

Coloca una capa de color sobre el desenfoque de SpringBoard, debajo de iconos y textos; si Reducir transparencia está activo, tiñe el fondo opaco. Tras cambiar el color, vuelve a abrir la pantalla o pulsa **Respring**. El tinte actúa en SpringBoard; el botón se inyecta en Ajustes.

### Compilar

Sube los cambios y descarga el artefacto de **Actions > Build tweak**, o usa `make package FINALPACKAGE=1` con Theos (SDK 9.3, armv7).

---

## English

### What it does

Tints the background of **Control Center**, **Notification Center**, the **volume HUD**, the **Dock** and **folders**. There are 31 colors and 8 fixed gradients (top → bottom), or you can type your own HEX. Gradients are not iPhone 5s-style transparency effects.

### Settings

- **Palette**: solid color or fixed gradient.
- **HEX**: `5AC8FA`, `#5AC8FA` or `5CF`.
- **Intensity**: 0.2 light, 1.0 solid.
- **Legibility**: darkens the tint behind white text (most on the HUD).
- **Apply to**: CC, NC, HUD, Dock, folders.
- **Respring** (top-left): restarts SpringBoard.

### Installation

Download the `.deb` in Safari and open it with Filza → **Install** → **Respring**. Over SSH:

```sh
dpkg -i com.sebas.accentcolor_1.1.2_iphoneos-arm.deb
killall -9 backboardd
```

### How it works and limits

It places a color layer over the SpringBoard blur, below icons and text; with Reduce Transparency enabled it tints the opaque background instead. After changing the color, reopen the surface or tap **Respring**. Tinting runs in SpringBoard; the button is injected into Settings.

### Build

Push the changes and grab the **Actions > Build tweak** artifact, or run `make package FINALPACKAGE=1` with Theos (SDK 9.3, armv7).
