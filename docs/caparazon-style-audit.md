# Auditoría de estilo de Caparazón Shell

Fecha: **2026-12-24**. Alcance: revisión de solo lectura de los documentos de
estilo/formas/KDE y contraste con el árbol actual de Caparazón, la copia upstream
`/tmp/opencode/caparazon-upstream` (commit `e7d6020`), Ambxst 1.4.2
(`/tmp/opencode/ambxst`) y la documentación/código de Ryoku
(`/tmp/opencode/ryoku`). No se modificó código QML, temas, tests ni
configuración; solo se actualizaron los documentos permitidos.

## 1. Veredicto de los documentos analizados

| Documento | Estado | Qué se corrigió |
|---|---|---|
| `docs/AGENTS-estilo-caparazon.md` | Base sólida y muy completa, pero la sección §5 describía regresiones ya resueltas y faltaba una checklist operativa de los componentes actuales. | §1.1/§2.2/§2.4/§2.5/§3.2–§3.4 actualizados; §5.1 con veredictos al día; §5.2 convertido en «correcciones y pendientes»; nueva §7 «Checklist de menús y estilo»; apéndice renumerado a §8; corregido el reparto de retrasos de `PowerMenu` (upstream 4 acciones; Caparazón añade `suspend` y usa 0/55/110/165/220). |
| `docs/analysis-ambxst-shapes.md` | El análisis de Ambxst (geometría, marco, esquinas, presets, tablas §2–§3) sigue siendo valioso y correcto. La diagnosis del estado de Caparazón (§0.7–§0.9, §4.1, §4.6, Anexo B) había quedado vieja. | §0.7–§0.9, §4.1, §4.2, §4.3, §4.5, §4.6 y Anexo B actualizados: barra actual con `barWidthFrac` en 3 formas y `shapeSideInset = 0`, insets 0/4, padding compacto 8; `screenCorners` implementado en `modules/corners/`; marco perimetral, faldón de dock y dock integrado dentro de la barra siguen pendientes; la fórmula Ambxst `W − 2·inset` queda marcada como alternativa no adoptada. Se conservó el análisis original. |
| `docs/analysis-ryoku-shapes.md` | Excelente disección de Ryoku (partes, tablas, lenguaje, barra/sidebar/dock). §0.8/§5.1/§5.2.3/§6.3/§6.6 describían la geometría de barra anterior y no mencionaban `screenCorners` ni los nombres sin prefijo. | §0.8 y §5.1 actualizados (incluye `screenCorners`, `Theme.screenCornerColor`, módulo `corners`, alias legacy `ryoku-*`); §5.2.3 reescrito con la geometría actual y la deuda de la máscara; §6.3/§6.6 marcados como propuesta/estado parcial; «presets» genéricos cambiados por variantes/perfiles; resto del análisis intacto. |
| `docs/kde-theme.md` | Bien alineado con `integration/kde/`, `scripts/kde-theme-sync.py`, `install.sh` y `tests/test_kde_theme.py`; verifica instalación en `$XDG_DATA_HOME`, sincronización de paleta, fallbacks y desinstalación. | Solo se precisó que los radios KDE son 16/24/12/26 y que el labio de 18 es de la shell; el resto se conservó. |
| `docs/style-references.md` | Las referencias externas y licencias siguen vigentes. La tabla §4 de perfiles había quedado desactualizada frente a `StyleProfiles.js`. | Actualizados los valores reales de `lithic` (papel claro y oro `#B8892E`, no oscuro/`#CE5E32`), `material` (`roundness 24`, superficies lineales/radiales, sombra `.28/.7/3`), `adwaita` (grises y bordes actuales) y `fluent` (Mica oscuro `#202020/#2B2B2B/#333333`, no WinUI claro); aclarados los 12 perfiles y la retirada de Ambxst Default/Caelestiax; corregida la ruta `wallpaper.json` y las carpetas elegidas por el usuario sin defaults. |

## 2. Contradicciones encontradas y corregidas en los docs

1. **Perfil `caparazon`**: los docs decían que `focus`/`internalbg` mapeaban a
   `surfaceContainerHigh`/`Low` y que `popup` no tenía borde. El árbol actual
   ya usa `surfaceContainerHighest` para ambos y borde 1 `outlineVariant` en
   `popup` (`theme/StyleProfiles.js:524,534,537`); `StyledSurface` expone
   `borderWidth`/`borderColor` (`components/StyledSurface.qml:56-57,395-401`).
2. **`SegmentedChoice`**: docs decían `chip` en el inactivo; actualmente usa
   `internalbg` (`modules/secondmenu/SegmentedChoice.qml:44`), que en `caparazon`
   es `chipHover`.
3. **`DropdownChoice`**: docs decían que faltaban bordes; actualmente la
   cabecera usa `borderWidth: 1` con `m3Primary`/`m3OutlineVariant` y la lista
   `borderWidth: 1` con `m3Outline`
   (`modules/secondmenu/DropdownChoice.qml:112-120,206-212`).
4. **Héroe de Configs rápidas**: docs decían que usaba `StyledSurface` de
   perfil; actualmente `insightBackground` y `phraseBackground` son
   `Rectangle` con `Qt.alpha(Theme.chip/chipHover, 0.86/0.94)` y `recordPill`
   usa `chip`/`chipHover`/`m3ErrorContainer`
   (`modules/secondmenu/QuickSettingsPanel.qml:1717-1722,1999-2004,2311-2325`).
5. **`PowerMenu`**: docs mantenían el círculo permanente como regresión;
   actualmente no existe (solo `LineIcon` 150 px con hit 128×128, sin círculo
   de fondo; `modules/bar/PowerMenu.qml:325-386`).
6. **`NotificationChip`**: docs mantenían radio píldora y curva antigua;
   actualmente radio 9 horizontal/círculo 26 vertical, `presence` 280/150 ms
   `OutBack`/`InCubic`, `scale 0.84 + 0.16 * presence` y desliz 6 px
   (`modules/bar/NotificationChip.qml:79-105,176-182`). Se dejó anotado el
   único resto: `Behavior on width` 300/220 ms en vez de `Theme.dur` (220 ms).
7. **`RailButton`**: docs decían que seleccionado teñía con `primary`;
   actualmente conserva `iconTintMuted` y hover `iconTintHover`
   (`modules/appmenu/RailButton.qml:25-29`).
8. **Geometría de barra**: los análisis de Ambxst/Ryoku describían
   `shapeSideInset` extra (230/133 px a 1920). Actualmente la ventana de barra
   cubre todo el monitor, las 3 formas usan el mismo `barWidthFrac` centrado,
   `shapeSideInset = 0`, `shapeEdgeInset` es 0 (lip) / 4 (contained/pill) y
   los extremos no-labio usan `compactEdgePadding: 8`
   (`modules/bar/Bar.qml:147-190,227-238,323-337,808-820`).
9. **Forma con esquinas de pantalla**: el análisis de Ambxst decía que no
   existían; ahora `ThemeStyle.screenCorners` (por defecto `true`) se edita en
   `FormaPanel` y `shell.qml` monta `ScreenCorners` por monitor, con cuñas de
   `roundness + 4`, color `Theme.screenCornerColor`, sin entrada y ocultas en
   pantalla completa (`modules/corners/ScreenCorners.qml`,
   `theme/ThemeStyle.qml:64,159-165,239,323`, `modules/secondmenu/FormaPanel.qml:167-174`,
   `shell.qml:67-75`).
10. **Carpetas de fondos**: `WallpaperSettings.qml` ya no tiene
    `defaultFolders` ni `~/Pictures/Wallpapers`: arranca con `folders: []`,
    el usuario añade/quita desde `WallpaperPanel` con `kdialog`/`zenity` y se
    guarda en `~/.config/caparazon/wallpaper.json`. Corregida también la ruta
    `wallpapers.json` de `style-references.md`.
11. **Iconos del dock**: docs desactualizados respecto a `DockApp`: icono de
    29 px renderizado desde `Image` con `sourceSize 128` + `smooth`/`mipmap`
    dentro de un `Item` que envuelve el `MultiEffect` de recolor; resolución
    con `IconResolver.appIcon()` contra el índice de temas rectangulares/
    Flatpak/AppImage, esperando `IconResolver.appIconsScanned` antes de pintar
    (`modules/dock/DockApp.qml:96,121,134-150`, `modules/icons/IconResolver.qml`).
    Se conserva como identidad/mejora compatible, no como divergencia de base.
12. **Tema KDE**: verificado que `install.sh` llama a
    `scripts/kde-theme-sync.py --install --sync --no-apply`, copia
    `integration/kde/` a la shell instalada y crea el comando
    `caparazon-kde-theme` (`install.sh:35-36,273-278,823-860`); `desinstalar`
    llama a `--uninstall` y borra el comando. `docs/kde-theme.md` ya lo
    documentaba; solo se ajustó la cifra de radios.
13. **Nombres y marca**: los nombres visibles de los cuatro lenguajes son
    `Lithic`, `Material`, `Adwaita` y `Fluent` (sin prefijo «Ryoku»);
    `ryoku-lithic`/`ryoku-material`/`ryoku-adwaita`/`ryoku-fluent` son solo
    alias legacy de lectura (`theme/StyleProfiles.js:39-47`). El kanji de
    Configs de Caparazón es `猫` (upstream `猫`); corregido en las menciones de
    `AGENTS-estilo-caparazon.md`.
14. **Presets**: Caparazón no usa «presets» de escena (se retiraron); los únicos
    «presets» legítimos son los de Ambxst (análisis de referencia). Se quitó
    la mención residual de `AGENTS-estilo-caparazon.md` y se cambió el uso
    genérico de «preset» en `analysis-ryoku-shapes.md` por variante/perfil.

## 3. Divergencias pendientes en el código actual (priorizadas)

No se encontró ninguna **P0** en el perfil `caparazon` tras las correcciones
recientes. Las siguientes son deudas reales de estilo/filosofía; se evitan a
propósito los detalles efímeros de iconos del dock, recoloreo y perfiles que
otros agentes están ajustando en paralelo.

### P1 — Alturas fijas de contenido en Configs

- **Archivo/línea:** `modules/secondmenu/ShellConfigPanel.qml:273-280, 340,
  397, 577, 646, 774` (`layoutHeight: 190`, `batteryCardHeight: 148`,
  `scaleHeight`, `musicHeight`, `shellHeight` aplicados como `height:` de cada
  `ConfigCard`).
- **Divergencia:** la filosofía y `DESIGN.md`/`AGENTS-estilo` exigen que los
  hosts crezcan por `implicitHeight`/contenido y prohíben alturas fijas de
  contenido. Además del riesgo de recorte con fuentes/zoom o textos más
  largos, `batteryCardHeight: 148` es una altura arbitraria nueva de Caparazón.
- **Propuesta:** dejar que cada `ConfigCard` mida su `implicitHeight` (ya lo
  define en `ConfigCard.qml:31-32`) y usar el alto disponible solo como
  `Layout.minimumHeight`/mínimo por columna cuando se quiera equilibrar el
  tablero; retirar `batteryCardHeight` y derivar el alto de Apariencia/tarjetas
  del contenido o de fracciones del alto visible como upstream. Actualizar
  `test_config_panel_design.py` solo si el contrato cambia de verdad.

### P1 — La máscara de la barra traga clics en los márgenes transparentes

- **Archivo/línea:** `modules/bar/Bar.qml:370-405` pasa a
  `BarSmartHide.maskRect` un `surfaceWidth` igual al ancho completo de la
  pantalla (`bar.screen.width`); `modules/bar/BarSmartHide.js:132-168` calcula
  la máscara con ese ancho (solo resta 2×`shadowPad`), no con la superficie
  visible de `sideMargin`.
- **Divergencia:** la superficie visible de la barra está centrada con
  `barWidthFrac` (p. ej. 88 %) y el resto son márgenes transparentes; la
  máscara de la ventana overlay no coincide con la forma visible, así que
  puede interceptar clics/hover fuera de la barra. Es la misma deuda que ya
  señalaba `analysis-ryoku-shapes.md` §5.2.3.
- **Propuesta:** pasar a `maskRect` el rectángulo visible (`x = sideMargin`,
  `width = width − 2*sideMargin` en horizontal; en vertical el grosor
  visible) y conservar la franja caliente de ancho completo solo en estado
  `hidden` para poder revelar la barra. Mantener `shadowPad` fuera de la
  máscara interactiva y actualizar los escenarios de
  `tests/test_bar_smart_hide.py`/`tests/support/bar_smart_hide_harness.js`
  junto con `test_bar_smart_hide_qml.py`.

### P2 — `classicBar`/`classicDock` ignoran `shapeCorners = cut`

- **Archivo/línea:** `modules/bar/Bar.qml:162-167` y
  `modules/dock/Dock.qml:306-307`: `classicBar` solo exige
  `barShape === "lip" && surface.kind === "solid"` y `classicDock` exige
  `dockVariant === "default" && surface.kind === "solid"`; ninguno consulta
  `Theme.corners`.
- **Divergencia:** al elegir Forma → Chaflán 45° sobre un perfil con labio/dock
  sólido (p. ej. `caparazon`), se sigue dibujando el `ShapePath` redondeado de
  `GlassPath` y además se oculta `StyledSurface`, por lo que el eje Forma no
  se cumple en barra/dock clásicos. También `applyShape` con `round` sobre un
  perfil `cut` usa un `roundness = 16` global sin escala por parte.
- **Propuesta:** exigir `Theme.corners !== "cut"` en `classicBar` y
  `classicDock` para que en `cut` caigan a `StyledSurface`/`chamferPath`
  (o dotar al `ShapePath` de corte), y añadir una prueba de que
  `shapeCorners=cut` cambia la silueta de barra/dock. Complementario (más
  amplio): avanzar en radios/cortes por parte según `analysis-ryoku-shapes.md`
  §6.1/§6.2 sin romper el contrato `caparazon`.

### P2 — Detalles de movimiento/estado más allá del contrato canónico

- **`modules/bar/NotificationChip.qml:114-119`:** `Behavior on width` dura
  300/220 ms; upstream usa `Theme.dur` (220 ms) en ambos sentidos. Propuesta:
  unificar a `Theme.dur` (o documentar la excepción si se quiere conservar).
- **`modules/secondmenu/FormaPanel.qml:178-202`:** el botón «Restablecer forma
  del estilo» llama a `ThemeStyle.setShape("auto","auto","auto")`, pero no
  restablece `ThemeStyle.screenCorners` (por defecto `true`). Propuesta:
  restablecer también el interruptor o renombrar/limitar explícitamente el
  alcance del botón para no dar a entender que reinicia toda la pestaña.
- **`modules/bar/PowerButton.qml:30-34` y
  `modules/bar/QuickSettingsButton.qml:30-34`:** usan `StyledSurface`
  `chip`/`focus` en lugar del círculo `Qt.lighter(Theme.chipHover, 1.3/1.45)`
  de upstream. Con el mapeo actual de `caparazon` el hover ya es visible, pero el
  círculo en reposo puede quedar más oscuro que la base original. Propuesta:
  decidir si se mantiene como identidad Caparazón (documentado) o se añade camino
  clásico por tokens para `caparazon`; no tocarlo a la vez que los ajustes de
  iconos/estilo en curso.

### Deudas ya documentadas fuera de esta priorización

- Cola de radios/cortes por parte y controles con `Rectangle { radius }`
  literal (`analysis-ryoku-shapes.md` §5.2.1–§5.2.2/§6.1–§6.2).
- Marco perimetral tipo Ambxst, faldón inverso del dock `default` y dock
  `integrated` dentro de la barra (`analysis-ambxst-shapes.md` §4.6); superficie
  del dock que incluye `shadowPad` (`analysis-ryoku-shapes.md` §5.2.5/§6.4).
- Sincronización del radio de ventanas con `Theme.roundness` vía
  `caparazon-wm window-style` (niri) y documentación de KWin.
