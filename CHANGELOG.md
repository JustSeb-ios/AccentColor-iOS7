# Novedades / Changelog

## 1.1.5

**ES:** Opción de color separado para **Carpetas** (igual que CC, NC y Dock). Mantiene corrección de safe mode.

**EN:** Separate color option for **Folders** (same as CC, NC and Dock). Keeps safe-mode fix.

## 1.1.4

**ES:** Corrección crítica de safe mode: se quitaron hooks de iconos/etiquetas riesgosos, se protegieron los hooks y ya no se toca "Reducir transparencia" al iniciar SpringBoard (solo al cambiar el ajuste). Mantiene colores por superficie, degradados y tinte de carpetas.

**EN:** Critical safe-mode fix: removed risky icon/label hooks, guarded hooks, and no longer writes Reduce Transparency during SpringBoard startup (only on setting change). Keeps per-surface colors, gradients and folder tint.


**ES:** Botón **Respring** simple y funcional. Colores distintos para CC, NC y Dock (o el mismo para todo). Corregido: icono de carpeta fuera del folder ya se tiñe; texto del Dock/HUD/CC/NC se ajusta a blanco o negro según el fondo. Opción para activar Reducir transparencia (mejor rendimiento/menos lag). Menús y textos más cortos, bilingües, y degradados marcados.

**EN:** Simple working **Respring** button. Different colors for CC, NC and Dock (or same for all). Fixed: folder icon tint outside folders; Dock/HUD/CC/NC text switches to white or black based on background. Option to enable Reduce Transparency (better performance/less UI lag). Shorter bilingual menus; gradients clearly marked.

## 1.1.2

**ES:** Botón **Respring** arriba a la izquierda (ahora funciona: se inyecta en Ajustes). Menús y textos más cortos y bilingües. Corregidos los degradados: el prefijo `GRAD:` no se eliminaba y dejaba el tinte transparente; al volver a un color sólido solo volvían CC, volumen y NC, pero no el Dock ni las carpetas. Ahora se refrescan todas las superficies. La legibilidad oscurece también los degradados y el HUD usa un oscurecido más fuerte. iOS 7 de 32 bits (probado en iPad 3); iOS 8 probable, iOS 9 sin verificar.

**EN:** Working **Respring** button at the top-left (injected into Settings). Shorter, bilingual menus and docs. Fixed gradients: the `GRAD:` prefix was not stripped and left transparent tints; switching back to a solid only restored CC, HUD and NC, not the Dock or folders. All surfaces now refresh. Legibility darkens gradients too and the HUD uses a stronger adjustment. 32-bit iOS 7 (tested on iPad 3); iOS 8 likely, iOS 9 unverified.

## 1.1.1

**ES:** 8 degradados fijos en la paleta (no transparentes). Se mantienen colores, HEX, Dock, carpetas y legibilidad.

**EN:** 8 fixed gradients in the palette (not transparency). Keeps colors, HEX, Dock, folders and legibility.

## 1.1.0

**ES:** Paleta de 31 colores, Dock y carpetas, soporte para Reducir transparencia y opción de legibilidad.

**EN:** 31-color palette, Dock and folders, Reduce Transparency support and a legibility option.

## 1.0.0

**ES:** Primera versión: CC, NC y HUD de volumen con color HEX.

**EN:** First release: CC, NC and volume HUD with a HEX color.
