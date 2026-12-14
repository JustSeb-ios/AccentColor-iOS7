# Accent Color para iOS 7.1.3

Tweak para iPad 3 (armv7) con iOS 7.1.3 que cambia el gris claro de las
transparencias por un color HEX elegido por ti.

Se aplica a:

- **Control Center** (el panel que sube desde abajo).
- **Notification Center** (la pantalla que baja desde arriba).
- **HUD de volumen** (el cuadro que aparece al subir/bajar el volumen).

La idea es sencilla: encima del fondo original se coloca una capa del color
elegido, debajo de los iconos y controles. Asi no se toca el contenido y se
puede desactivar en cualquier momento sin dejar rastro.

## Enlaces

- Repositorio: <https://github.com/JustSeb-ios/AccentColor-iOS7>
- Descarga directa del `.deb`:
  <https://github.com/JustSeb-ios/AccentColor-iOS7/releases/tag/v1.0.0>
- El `.deb` ya compilado tambien esta en esta carpeta:
  `com.sebas.accentcolor_1.0.0_iphoneos-arm.deb`

---

## 1. Lo que necesitas

- iPad 3 con iOS 7.1.3 y jailbreak (Cydia instalado).
- **PreferenceLoader** instalado desde Cydia (normalmente ya viene con el jailbreak).
- Una cuenta de GitHub (gratis) para compilar el `.deb` en la nube.
- Un ordenador con Windows, macOS o Linux para subir los archivos.

No necesitas instalar Xcode, Theos ni nada de programacion en tu iPad.

---

## 2. Compilar el `.deb` con GitHub Actions

GitHub va a compilar el tweak por ti cada vez que subas un cambio. El resultado
sera un archivo `.deb` que se instala en el iPad.

### 2.1. Crear el repositorio

1. Entra en <https://github.com> y crea una cuenta si no tienes.
2. Pulsa **New repository**.
3. Pon un nombre, por ejemplo `accent-color-ios7`.
4. Puede ser **Public** o **Private**. Con Public los minutos de compilacion son gratis.
5. Pulsa **Create repository**.

### 2.2. Subir los archivos

Tienes dos opciones.

#### Opcion A: desde la pagina web de GitHub (sin instalar nada)

1. En la pagina del repositorio, pulsa **Add file > Upload files**.
2. Arrastra estos archivos y carpetas desde la carpeta del proyecto:
   - `Makefile`
   - `control`
   - `Tweak.xm`
   - `AccentColor.plist` (el filtro de SpringBoard, va en la raiz)
   - `README.md`
   - la carpeta `layout` (contiene el panel de Ajustes)
3. Pulsa **Commit changes**.
4. Ahora crea el archivo del workflow:
   - Pulsa **Add file > Create new file**.
   - En el nombre escribe exactamente: `.github/workflows/build.yml`
   - Pega el contenido del archivo `build.yml` que esta en la carpeta
     `.github/workflows/` de este proyecto.
   - Pulsa **Commit changes**.

> Truco: si Windows no te muestra la carpeta `.github`, entra en ella escribiendo
> la ruta en la barra del explorador o activa "Elementos ocultos" en la vista.

#### Opcion B: con GitHub Desktop (mas comodo si vas a cambiar cosas)

1. Instala [GitHub Desktop](https://desktop.github.com/).
2. Inicia sesion y elige **File > New repository**.
3. Copia dentro de esa carpeta todo el contenido de este proyecto.
4. Escribe un resumen y pulsa **Commit to main**.
5. Pulsa **Publish repository**.

### 2.3. Descargar el `.deb`

1. En el repositorio, entra en la pestana **Actions**.
2. Veras una ejecucion llamada **Build tweak**. Espera a que termine (unos minutos).
3. Entra en la ejecucion y baja hasta **Artifacts**.
4. Descarga **AccentColor-deb**.
5. Descomprime el ZIP descargado. Dentro estara el archivo
   `com.sebas.accentcolor_1.0.0_iphoneos-arm.deb` (el nombre puede variar un poco).

Si la ejecucion falla, abre el log del paso **Build package** y copia el error
para poder corregirlo.

---

## 3. Instalar el `.deb` en el iPad

Elige el metodo que te resulte mas comodo.

### Metodo 1: Filza (recomendado)

1. Instala **Filza File Manager** desde Cydia.
2. Abre Filza y pulsa el icono de Wi-Fi / servidor web para activar el servidor.
3. En el ordenador, abre la direccion que muestra Filza en el navegador.
4. Sube el `.deb` a `/var/mobile/Documents/`.
5. En el iPad, abre Filza y ve a `/var/mobile/Documents/`.
6. Toca el `.deb`, elige **Instalar** y confirma.
7. Cuando termine, pulsa **Respring** o reinicia SpringBoard.

### Metodo 2: SSH (si tienes OpenSSH instalado)

Desde PowerShell o CMD, sustituye `IP_DEL_IPAD` por la IP del iPad:

```powershell
scp .\com.sebas.accentcolor_1.0.0_iphoneos-arm.deb root@IP_DEL_IPAD:/var/root/
ssh root@IP_DEL_IPAD
```

Dentro del iPad:

```sh
dpkg -i /var/root/com.sebas.accentcolor_1.0.0_iphoneos-arm.deb
killall -9 SpringBoard
```

La contrasena por defecto de `root` en iOS es `alpine` (cambiala si no lo has hecho).

### Metodo 3: iFile

1. Instala **iFile** desde Cydia.
2. Copia el `.deb` al iPad por el metodo que prefieras (correo, Dropbox, etc.).
3. En iFile, toca el `.deb` y elige **Installer**.
4. Respring.

---

## 4. Configurar el color

1. Abre **Ajustes**.
2. Baja hasta **Accent Color**.
3. Activa **Activar**.
4. En **Color HEX** escribe el color que quieras, por ejemplo:
   - `007AFF` azul
   - `FF3B30` rojo
   - `34C759` verde
   - `FF9500` naranja
   - `AF52DE` morado
   - `FFC0CB` rosa

   > Despues de escribir el codigo, pulsa **Return/Intro** en el teclado para
   > que se guarde. Si escribes el color y sales de Ajustes sin pulsar Return,
   > puede que no se guarde.
5. Ajusta **Intensidad**:
   - `1.0` deja el fondo completamente solido.
   - `0.8` mantiene un poco de transparencia (valor por defecto).
   - `0.2` es muy transparente.
6. Elige en que pantallas se aplica con los interruptores de **Aplicar en**.
7. Abre Control Center, Notification Center o pulsa volumen para ver el cambio.

Los cambios se recargan solos al abrir cada pantalla. Si estas en Ajustes y
cambias el color, no hace falta respring: vuelve a abrir la pantalla
correspondiente.

---

## 5. Problemas frecuentes

### No aparece "Accent Color" en Ajustes

- Comprueba en Cydia que **PreferenceLoader** esta instalado.
- Respring el iPad.
- Verifica que el `.deb` se instalo (Cydia > Installed).

### El color no cambia

- Comprueba que **Activar** esta encendido.
- Usa un HEX valido de 6 digitos (o 3 digitos). No pongas espacios.
- Revisa que el interruptor de la superficie este encendido.
- Prueba **Intensidad** a `1.0`.
- Si tienes activado **Reducir transparencia** en
  Ajustes > General > Accesibilidad > Aumentar contraste, desactivalo y vuelve a probar.

### Control Center sigue gris

- Sube la intensidad a `1.0`.
- Desactiva **Reducir transparencia**.
- Cierra Control Center y vuelve a abrirlo.
- Si sigue igual, puede que en tu version el fondo lo dibuje otra vista. En ese
  caso, avisa indicando que superficies cambian y cuales no.

### Entra en modo seguro o algo va mal

- Manten pulsado el boton de encendido y apaga el iPad.
- Enciende mientras mantienes **Volumen arriba** para entrar sin tweaks.
- Abre Cydia y desinstala **Accent Color**.
- Tambien puedes borrar el `.deb` y reinstalar una version corregida.

---

## 6. Como esta hecho (para curiosos)

- `Tweak.xm` engancha tres clases de SpringBoard:
  - `SBControlCenterContentContainerView`
  - `SBNotificationCenterViewController`
  - `SBHUDView` (solo las instancias de `SBVolumeHUDView`)
- En cada una busca el `_UIBackdropView` que hace de fondo y coloca encima una
  vista con el color elegido, pero debajo del contenido.
- Las preferencias se guardan en `com.sebas.accentcolor` y se leen de
  `/var/mobile/Library/Preferences/com.sebas.accentcolor.plist`.
- El tweak solo se carga en `com.apple.springboard`, no en las apps.

No se modifican archivos del sistema. Para desinstalar, basta con quitar el
paquete desde Cydia.

---

## 7. Archivos del proyecto

```
Makefile
control
Tweak.xm
AccentColor.plist
layout/Library/PreferenceLoader/Preferences/AccentColor.plist
.github/workflows/build.yml
README.md
```

- `Makefile`: le dice a Theos como compilar para iOS 7 / armv7.
- `control`: datos del paquete que ve Cydia.
- `Tweak.xm`: el codigo del tweak.
- `AccentColor.plist`: indica a MobileSubstrate que el tweak solo se cargue en SpringBoard.
- `layout/...`: archivos que se instalan en el iPad.
- `.github/workflows/build.yml`: compilacion automatica en GitHub.
