"""Integración de los perfiles visuales en la barra y el dock.

La barra y el dock conservan su camino clásico (labio GlassPath y cristal
Shape con px/py) para caparazon, y usan StyledSurface para las
formas contenidas/píldora y las superficies con degradado o halftone. Las
burbujas de los menús también toman la superficie "popup" del perfil.
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
TRAY_MENU = REPOSITORY_ROOT / "modules" / "bar" / "TrayMenu.qml"
DOCK_MENU = REPOSITORY_ROOT / "modules" / "dock" / "DockMenu.qml"
STYLE_PROFILES = REPOSITORY_ROOT / "theme" / "StyleProfiles.js"
STYLED_SURFACE = REPOSITORY_ROOT / "components" / "StyledSurface.qml"

HEX_COLOR = re.compile(r"#[0-9a-fA-F]{3,8}\b")


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_bar_uses_themed_surfaces_and_keeps_the_classic_path() -> None:
    bar = contents(BAR)

    assert 'import "../../components"' in bar
    assert "StyledSurface {" in bar
    assert 'variant: "bar"' in bar
    # Camino clásico intacto: labio con px/py/inverse y su ShapePath.
    assert "component GlassPath: ShapePath {" in bar
    assert "function px(x, y)" in bar
    assert "function py(x, y)" in bar
    assert "function inverse(value)" in bar
    assert "GlassPath {" in bar
    # Geometría y sombra compartidas con la superficie temática.
    assert "bar.marea ? 0 : bar.sideMargin" in bar
    assert "parent.width - 2 * bar.sideMargin" in bar
    assert "bar.shapeEdgeInset" in bar
    assert "lip: bar.lipSurface" in bar
    assert "lipSide: bar.position" in bar
    assert "shadowHorizontalOffset: bar.atLeft" in bar
    assert "(bar.atRight ? -Theme.shadowOffsetY : 0)" in bar
    assert "(bar.atBottom ? -Theme.shadowOffsetY : Theme.shadowOffsetY)" in bar
    assert "shadowEnabled: Theme.barStyle.showShadow" in bar
    assert "Theme.shadowColor" in bar
    assert "Theme.shadowOpacity" in bar
    assert "Theme.shadowBlur" in bar


def test_bar_decides_between_lip_and_styled_surface() -> None:
    bar = contents(BAR)

    assert "Theme.barShape === \"lip\" && bar.barSurfaceKind === \"solid\"" in bar
    assert "Theme.surfaces.bar" in bar
    assert "stops[0].color" in bar
    assert "Theme.surface" in bar
    assert "bar.classicBar ? glass : barSurface" in bar
    assert "bar.classicBar ? glass.x : barSurface.x" in bar
    # Labio con degradado/halftone: StyledSurface dibuja la silueta cóncava.
    assert "bar.lipSurface" in bar
    # Radios y separaciones por forma: las tres formas se distinguen.
    assert "Theme.roundness === 0 ? 0 : Math.round(Theme.barHeight / 2)" in bar
    assert "Theme.roundness === 0 ? 0 : Math.min(Theme.radius, 12)" in bar
    assert "Theme.barShape === \"pill\"" in bar
    assert "Theme.barShape === \"contained\"" in bar
    assert "Theme.barShape === \"pill\" ? 4" in bar
    assert "Math.max(48" not in bar
    assert "parent.width - 2 * bar.sideMargin" in bar
    assert "radius: bar.barRadius" in bar
    # Borde/marco y sombra salen del perfil.
    assert "Theme.barStyle.showBorder" in bar
    assert "Theme.barStyle.frame" in bar
    assert "Theme.barStyle.frameThickness" in bar
    assert "showBorder: bar.barBorderVisible" in bar
    assert "bar.barFrameOverlay && !bar.marea" in bar
    assert "visible: bar.classicBar" in bar
    assert "visible: false" in bar  # StyledSurface la dibuja el MultiEffect


def test_bar_keeps_marea_transparency_and_no_extra_opacity_literal() -> None:
    bar = contents(BAR)

    assert bar.count("opacity: bar.marea ? 0 : 1") == 2
    assert "bar.marea ? 0 : 1" in bar
    # El fondo temático también se apaga en Modo Marea a través de elevation.
    assert "opacity: bar.marea ? 0 : 1" in bar[
        bar.index("id: elevation"):bar.index("id: glass")
    ]


def test_bar_has_no_hardcoded_hex_or_qtcontrols() -> None:
    bar = contents(BAR)

    assert "QtQuick.Controls" not in bar
    assert not HEX_COLOR.search(bar)


def test_dock_uses_themed_surfaces_and_keeps_the_classic_glass() -> None:
    dock = contents(DOCK)

    assert 'import "../../components"' in dock
    assert "StyledSurface {" in dock
    assert 'variant: dock.fusionVisual ? "bar" : "dock"' in dock
    # Contrato del cristal clásico: un solo ShapePath con px/py y sin rotación.
    assert dock.count("ShapePath {") == 1
    assert "function px(x, y)" in dock
    assert "function py(x, y)" in dock
    assert "function inverse(value)" in dock
    assert "rotation:" not in dock
    assert "visible: dock.classicDock" in dock
    # Sombra espejada en los cuatro bordes.
    assert "shadowHorizontalOffset: dock.atLeft" in dock
    assert "(dock.atRight ? -Theme.shadowOffsetY : 0)" in dock
    assert "shadowVerticalOffset: dock.atTop" in dock
    assert "(dock.atBottom ? -Theme.shadowOffsetY : 0)" in dock
    assert "shadowColor: Theme.shadowColor" in dock
    assert "shadowOpacity: Theme.shadowOpacity" in dock
    assert "shadowBlur: Theme.shadowBlur" in dock
    assert "shadowEnabled: Theme.shadowOpacity > 0" in dock


def test_dock_selects_variant_shape_inset_and_content_geometry() -> None:
    dock = contents(DOCK)

    assert 'Theme.dockVariant === "default" && dock.dockSurfaceKind === "solid"' in dock
    assert "Theme.surfaces.dock" in dock
    assert "stops[0].color" in dock
    assert 'Theme.dockVariant === "floating"' in dock
    assert "Theme.dockStyle.margin" in dock
    assert "if (Theme.roundness === 0)" in dock
    assert "return Math.min(Theme.dockHeight / 2, Theme.radius + 4)" in dock
    assert "radius: dock.dockSurfaceRadius" in dock
    assert "showBorder: !dock.fusionVisual" in dock
    assert "dock.classicDock ? glass : dockSurface" in dock
    assert "dock.floatingLift" in dock
    assert "dock.dockSurfaceInsetY" in dock
    # Geometría del contenido y del hitArea intactas.
    assert "height: dock.vertical ? parent.height : Theme.dockHeight" in dock
    assert "width: dock.vertical ? Theme.dockHeight : parent.width" in dock
    assert "mask: Region { item: hitArea }" in dock
    assert "id: hitArea" in dock
    assert "id: contentClip" in dock
    assert "id: dockRow" in dock
    assert "id: dockColumn" in dock
    assert "dock.dockSurfaceInset" in dock
    assert "Theme.dockHeight" in dock


def test_dock_has_no_hardcoded_hex_or_qtcontrols() -> None:
    dock = contents(DOCK)

    assert "QtQuick.Controls" not in dock
    assert not HEX_COLOR.search(dock)


@pytest.mark.parametrize("menu_path", [TRAY_MENU, DOCK_MENU], ids=lambda p: p.name)
def test_menus_use_the_themed_popup_surface(menu_path: Path) -> None:
    menu = contents(menu_path)

    assert 'import "../../components"' in menu
    assert "StyledSurface {" in menu
    assert 'variant: "popup"' in menu
    assert "id: bubble" in menu
    assert "radius: Theme.radius" in menu
    assert "source: bubble" in menu
    assert "mask: Region {" in menu
    if menu_path is TRAY_MENU:
        # El menú overlay enmascara la tarjeta (submenú) o toda la pantalla
        # menos la franja de la barra (menú raíz).
        assert "width: root.parentMenu ? body.width : root.screenW" in menu
        assert "intersection: Intersection.Subtract" in menu
    else:
        assert "mask: Region { item: body }" in menu
    assert "id: body" in menu
    assert "acceptedButtons: Qt.LeftButton" in menu
    assert "QtQuick.Controls" not in menu
    assert not HEX_COLOR.search(menu)


NODE_SCRIPT = r"""
"use strict";
const S = require(__MODULE__);
const palette = {
  surface: "#141218",
  surfaceContainerLowest: "#0f0d13",
  surfaceContainerLow: "#1d1b20",
  surfaceContainer: "#211f26",
  surfaceContainerHigh: "#2b2930",
  surfaceContainerHighest: "#36343b",
  fgSurface: "#e6e0e9",
  fgSurfaceVariant: "#cac4d0",
  outline: "#938f99",
  outlineVariant: "#49454f",
  primary: "#d0bcff",
  fgPrimary: "#381e72",
  secondary: "#ccc2dc",
  tertiary: "#efb8c8",
  error: "#f2b8b5",
  errorContainer: "#8c1d18",
  fgErrorContainer: "#f9dedc"
};

const modes = S.profiles().map((p) => {
  const bar = p.bar;
  const dock = p.dock;
  const barSurface = S.resolveSurface(p.id, "bar", palette);
  const dockSurface = S.resolveSurface(p.id, "dock", palette);
  const classicBar = bar.shape === "lip" && barSurface.kind === "solid";
  const classicDock = dock.variant === "default" && dockSurface.kind === "solid";
  const radius = bar.shape === "pill"
    ? (p.roundness === 0 ? 0 : 40 / 2)
    : (bar.shape === "contained"
        ? (p.roundness === 0 ? 0 : Math.min(p.roundness, 12))
        : p.roundness);
  return {
    id: p.id,
    classicBar,
    classicDock,
    barKind: barSurface.kind,
    dockKind: dockSurface.kind,
    barShape: bar.shape,
    dockVariant: dock.variant,
    barRadius: radius,
    barBase: barSurface.stops[0].color,
    dockBase: dockSurface.stops[0].color,
    barBorder: barSurface.border,
    dockBorder: dockSurface.border,
    showShadow: bar.showShadow
  };
});
process.stdout.write(JSON.stringify(modes));
"""


def load_modes() -> dict[str, dict]:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    script = NODE_SCRIPT.replace("__MODULE__", json.dumps(str(STYLE_PROFILES)))
    result = subprocess.run(  # noqa: S603
        [node, "-e", script],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return {entry["id"]: entry for entry in json.loads(result.stdout)}


def test_profiles_map_to_the_expected_bar_and_dock_paths() -> None:
    modes = load_modes()

    # Labio y cristal clásicos: Caparazón es el único perfil con forma lip sólida.
    assert modes["caparazon"]["barShape"] == "lip"
    assert modes["caparazon"]["barKind"] == "solid"
    assert modes["caparazon"]["classicBar"] is True
    assert modes["caparazon"]["classicDock"] is True
    assert modes["caparazon"]["showShadow"] is True

    # Frutiger Aero/Aqua son píldoras (los presets Ambxst no usan labio) y
    # su superficie no es sólida: usan StyledSurface para sus degradados.
    for profile_id in ("frutiger-aero", "frutiger-aqua"):
        assert modes[profile_id]["barShape"] == "pill"
        assert modes[profile_id]["barKind"] != "solid"
        assert modes[profile_id]["classicBar"] is False
        assert modes[profile_id]["classicDock"] is False

    # Contenidas/píldora y docks flotantes/integrados.
    for profile_id in ("dotsquared", "gnome", "liquid-glass", "manga", "retro"):
        assert modes[profile_id]["classicBar"] is False
    for profile_id in ("dotsquared", "frutiger-aero", "frutiger-aqua", "gnome", "liquid-glass", "manga", "retro"):
        assert modes[profile_id]["classicDock"] is False
    # Manga tiene dock "default" pero superficie halftone: también es moderno.
    assert modes["manga"]["dockVariant"] == "default"
    assert modes["manga"]["dockKind"] == "halftone"
    assert modes["manga"]["classicDock"] is False
    # Los perfiles con paleta propia no dependen de la paleta activa.
    assert modes["frutiger-aero"]["barBase"].lower() == "#b9e4ff"
    assert modes["manga"]["barBase"].lower() == "#ffffff"
    assert modes["retro"]["barBase"].lower() == "#fbf7ea"

    # Radios de forma: 0 en Dotsquared/Retro, píldora a media barra en Liquid Glass.
    assert modes["dotsquared"]["barRadius"] == 0
    assert modes["retro"]["barRadius"] == 0
    assert modes["liquid-glass"]["barRadius"] == 20
    assert modes["caparazon"]["barRadius"] == 16
    # Cada perfil tiene forma de barra y dock propias (no se repiten todos).
    assert len({(m["barShape"], m["dockVariant"]) for m in modes.values()}) >= 5
    # Todos los colores base salen resueltos del perfil.
    for entry in modes.values():
        assert entry["barBase"].startswith("#")
        assert entry["dockBase"].startswith("#")


def test_bar_shape_edges_and_lip_silhouette_are_explicit() -> None:
    bar = contents(BAR)
    styled = contents(STYLED_SURFACE)

    # Las tres formas comparten ancho; sólo cambia el inset respecto al filo.
    assert "readonly property int shapeEdgeInset" in bar
    assert "readonly property int shapeSideInset: 0" in bar
    assert "bar.shapeEdgeInset" in bar
    assert "bar.lipSurface" in bar
    # Sin espacios laterales sobrantes: sólo el labio conserva el margen
    # fraccional; contenida y píldora usan el ancho completo con su inset.
    # Los botones finales quedan a 8 px del borde visible en Contenida/Píldora.
    assert "readonly property int compactEdgePadding: 8" in bar
    assert ": bar.sideMargin + bar.compactEdgePadding" in bar
    assert "bar.marea ? 0 : bar.sideMargin" in bar
    assert "parent.width - 2 * bar.sideMargin" in bar
    assert "readonly property int shapeSideInset: 0" in bar
    assert "readonly property bool lipShape" in bar
    assert "bar.containedEdgeInset" in bar
    # El centro de los módulos sigue al de la barra desplazada.
    assert "bar.shapeEdgeInset + Theme.barHeight / 2" in bar
    assert "parent.height - bar.shapeEdgeInset - Theme.barHeight / 2" in bar
    # StyledSurface entiende la silueta de labio y la redibuja al cambiar.
    assert "property bool lip: false" in styled
    assert "property string lipSide: \"top\"" in styled
    assert "function lipPath(" in styled
    assert "onLipChanged: canvas.requestPaint()" in styled
    assert "onLipSideChanged: canvas.requestPaint()" in styled
    # El borde del labio sigue la silueta recortada (sin encoger el radio
    # de las cuñas cóncavas) y la barra le pasa el grosor de su marco.
    assert "root.lipPath(ctx, 0, 0, w, h, root.resolvedRadius)" in styled
    assert "borderWidth: bar.lipSurface" in bar
    assert "borderColor: bar.lipSurface ? bar.barBorderColor" in bar
