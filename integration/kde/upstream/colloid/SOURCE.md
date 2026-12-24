# Origen de los recursos de Colloid KDE

Los archivos de `integration/kde/upstream/colloid/` provienen de:

- Proyecto: **Colloid KDE Theme** (`Colloid-kde`)
- Autor: Vinceliuice <vinceliuice@hotmail.com>
- URL: <https://github.com/vinceliuice/Colloid-kde>
- Commit base: `b768904` (2025-07-06, «Fixed #24»)
- Licencia: GNU General Public License v3.0 (ver `LICENSE` y `AUTHORS`)

## Qué se copió

- `plasma/desktoptheme/Colloid-dark/` y `Colloid-light/` (tema Plasma
  completo: widgets, diálogos, iconos monócromos de applets y variantes
  `solid/` y `translucent/`).
- `aurorae/Colloid-dark-round/`, `Colloid-light-round/` y `common/`
  (decoración de ventanas redondeada y botones SVG).
- `LICENSE` y `AUTHORS` de Colloid KDE.

No se copiaron wallpapers, SDDM, Kvantum, configuraciones ni iconos de
aplicaciones de Colloid.

## Cómo lo adapta Caparazón

`caparazon-kde-theme` no usa estos archivos tal cual: los materializa
en `$XDG_DATA_HOME` para cada variante de Caparazón (Caparazón, Caparazón Claro y
Caparazón Perla):

1. Superpone `Colloid-light` sobre `Colloid-dark` para las variantes claras
   (el mismo esquema que el instalador de Colloid).
2. Aplica la variante `solid/` como principal para que paneles, menús,
   diálogos y tooltips sean opacos, y elimina las carpetas `solid/` y
   `translucent/`.
3. Regenera los bloques `<style id="current-color-scheme">` (`ColorScheme-*`)
   y los acentos fijos con la paleta Material 3 de Caparazón; KSvg sigue
   aplicando el esquema de color activo en tiempo de ejecución.
4. Renombra los temas a `caparazon`/`caparazon-light`/`caparazon-perla` y las
   decoraciones a `Caparazón`/`CaparazónLight`/`CaparazónPerla`, escribe los
   metadatos de KPackage (Plasma 6, GPL-3.0-or-later, sin blur ni
   transparencia adaptativa) y ajusta el rc de Aurorae a la paleta.
5. `--sync` vuelve a generar `caparazon/colors`, los SVG de `caparazon` y la
   decoración `Caparazón` cuando cambia la paleta activa de la shell.

Los recursos originales se conservan sin modificar en este directorio como
trazabilidad y para poder regenerar los temas instalados.
