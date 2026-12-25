"""Contrato de scopes layer-shell de Caparazón frente a KWin.

KWin mapea `WlrLayershell.namespace` (scope de zwlr_layer_shell_v1) a un
`WindowType` en `layerShellV1Window::scopeToType()`. Un scope desconocido
—incluido el `"quickshell"` por defecto— cae a `Normal`, entra en el
`WindowHeap` de Overview y, como las layer-shell llevan `skipSwitcher=true`,
su miniatura se queda sin celda de layout y colapsa hacia la esquina superior
izquierda. Las superficies de Caparazón deben usar scopes reconocidos.

Además, KWin 6.7 trae `slidingnotifications` activado por defecto: su efecto
desplaza con un muelle toda ventana `Notification`/`CriticalNotification` al
mapearla y desmapearla. Usar `"notification"` en layer-shell hacía que los
menús de Caparazón subieran desde el borde aunque el QML sólo animara opacidad.
Los overlays usan `"utility"`: máscara 0 en `WindowFilterModel` (fuera de
Overview) y fuera de `canBeAnimatedByPopupOpenCloseEffect()` (sin
`slidingnotifications` ni `fadingpopups`).
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
INTEGRATED_DOCK = REPOSITORY_ROOT / "modules" / "dock" / "IntegratedDock.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"
APP_MENU = REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml"
CORNERS = REPOSITORY_ROOT / "modules" / "corners" / "ScreenCorners.qml"
POWER_MENU = REPOSITORY_ROOT / "modules" / "bar" / "PowerMenu.qml"
VISUALIZER = REPOSITORY_ROOT / "modules" / "music" / "DesktopVisualizer.qml"
WALLPAPER_LAYER = REPOSITORY_ROOT / "modules" / "wallpaper" / "WallpaperLayer.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"
POPUP_MENUS = (
    REPOSITORY_ROOT / "modules" / "dock" / "DockMenu.qml",
)
TRAY_MENU = REPOSITORY_ROOT / "modules" / "bar" / "TrayMenu.qml"
BAR_POPUP = REPOSITORY_ROOT / "modules" / "bar" / "BarPopup.qml"
CLOCK = REPOSITORY_ROOT / "modules" / "bar" / "Clock.qml"
KWIN_BRIDGE = (
    REPOSITORY_ROOT
    / "integration"
    / "kwin"
    / "ezkudesktops"
    / "contents"
    / "code"
    / "main.js"
)
INTEGRATION_DOC = REPOSITORY_ROOT / "docs" / "kde-shell-integration.md"

# Tabla de `scopeToType()` de KWin 6.7 (src/layershellv1window.cpp). Se
# conserva el typo "crititical-notification" del código real de KWin.
KWIN_SCOPE_TYPES = {
    "desktop": "Desktop",
    "dock": "Dock",
    "crititical-notification": "CriticalNotification",
    "notification": "Notification",
    "tooltip": "Tooltip",
    "on-screen-display": "OnScreenDisplay",
    "dialog": "Dialog",
    "splash": "Splash",
    "utility": "Utility",
}
# `WindowFilterModel::windowTypeMask()` en KWin 6.7 solo asigna bit a estos
# tipos; Tooltip, OnScreenDisplay, Splash y Utility devuelven máscara 0 y, por
# tanto, no pasan ningún filtro positivo. `Main.qml` filtra el WindowHeap con
# ~Dock & ~Desktop & ~Notification & ~CriticalNotification: solo entran
# Normal y Dialog.
KWIN_WINDOW_TYPE_BITS = {
    "Normal": 0x1,
    "Dialog": 0x2,
    "Dock": 0x4,
    "Desktop": 0x8,
    "Notification": 0x10,
    "CriticalNotification": 0x20,
}
OVERVIEW_HEAP_FILTER_BITS = 0x3F & ~(0x4 | 0x8 | 0x10 | 0x20)
OVERVIEW_HEAP_ACCEPTED_TYPES = {"Normal", "Dialog"}
OVERVIEW_EXCLUDED_TYPES = (
    set(KWIN_SCOPE_TYPES.values()) - OVERVIEW_HEAP_ACCEPTED_TYPES
)
# `SlidingNotificationsEffect::onWindowAdded/onWindowClosed` anima estas
# ventanas con `SlideNotificationAnimation` (muelle desde el borde).
KWIN_SLIDING_NOTIFICATION_TYPES = {"Notification", "CriticalNotification"}
# `Window::canBeAnimatedByPopupOpenCloseEffect()` abre la puerta a
# popupWindow (Tooltip), Splash, Toolbar, OnScreenDisplay y Outline.
KWIN_POPUP_OPEN_CLOSE_TYPES = {
    "Tooltip",
    "OnScreenDisplay",
    "Splash",
    "AppletPopup",
    "Toolbar",
    "Outline",
}

NAMESPACE_RE = re.compile(r'WlrLayershell\.namespace:\s*"([^"]+)"')
PANEL_WINDOW_RE = re.compile(r"\bPanelWindow\s*\{")


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def namespaces(path: Path) -> list[str]:
    return NAMESPACE_RE.findall(contents(path))


def all_qml_files() -> list[Path]:
    return sorted(
        path
        for path in REPOSITORY_ROOT.rglob("*.qml")
        if not any(
            part.startswith(".") or part in {"node_modules", "__pycache__"}
            for part in path.relative_to(REPOSITORY_ROOT).parts
        )
    )


def panel_window_files() -> list[Path]:
    return [
        path for path in all_qml_files()
        if PANEL_WINDOW_RE.search(contents(path))
    ]


def overview_heap_accepts_scope(scope: str) -> bool:
    window_type = KWIN_SCOPE_TYPES[scope]
    bits = KWIN_WINDOW_TYPE_BITS.get(window_type, 0)
    return bool(bits & OVERVIEW_HEAP_FILTER_BITS)


def scope_is_kwin_compositor_neutral(scope: str) -> bool:
    """WlrLayer que KWin no anima con muelle al mapear/desmapear."""
    window_type = KWIN_SCOPE_TYPES[scope]
    return (
        not overview_heap_accepts_scope(scope)
        and window_type not in KWIN_SLIDING_NOTIFICATION_TYPES
        and window_type not in KWIN_POPUP_OPEN_CLOSE_TYPES
    )


def test_overview_window_filter_contract_matches_kwin_sources() -> None:
    """Solo Normal y Dialog entran en el WindowHeap; el resto se excluye."""
    assert overview_heap_accepts_scope("dialog"), (
        "scope 'dialog' -> Dialog sí entra en el WindowHeap y colapsaría"
    )
    for scope in (
        "dock",
        "notification",
        "desktop",
        "crititical-notification",
        "tooltip",
        "on-screen-display",
        "splash",
        "utility",
    ):
        assert scope in KWIN_SCOPE_TYPES
        assert not overview_heap_accepts_scope(scope), (
            f"scope {scope!r} no debería quedar fuera del filtro esperado"
        )
    assert "quickshell" not in KWIN_SCOPE_TYPES


def test_every_panel_window_in_repository_has_a_scope() -> None:
    """Un PanelWindow sin namespace usa "quickshell" -> Normal en KWin."""
    files = panel_window_files()
    expected = {
        BAR, DOCK, INTEGRATED_DOCK, SECOND_MENU, APP_MENU, CORNERS,
        POWER_MENU, VISUALIZER, WALLPAPER_LAYER, SHELL, TRAY_MENU,
        BAR_POPUP, CLOCK,
    }
    assert set(files) == expected, (
        "hay PanelWindow nuevos o eliminados; actualiza el contrato de scopes: "
        f"{sorted(str(p.relative_to(REPOSITORY_ROOT)) for p in set(files) ^ expected)}"
    )
    for path in files:
        text = contents(path)
        panels = len(PANEL_WINDOW_RE.findall(text))
        declared = namespaces(path)
        assert panels == len(declared), (
            f"{path.name}: {panels} PanelWindow y sólo {len(declared)} "
            "WlrLayershell.namespace; el resto cae a Normal en KWin"
        )
        for scope in declared:
            assert scope in KWIN_SCOPE_TYPES, (
                f"{path.name}: scope {scope!r} no existe en scopeToType() de KWin"
            )


def test_shell_chrome_uses_kwin_recognized_scopes() -> None:
    expected = {
        BAR: ["dock"],
        DOCK: ["dock", "utility"],
        INTEGRATED_DOCK: ["utility"],
        SECOND_MENU: ["utility"],
        APP_MENU: ["utility"],
        CORNERS: ["utility"],
        POWER_MENU: ["utility"],
        VISUALIZER: ["utility"],
        WALLPAPER_LAYER: ["utility"],
        SHELL: ["utility"],
        TRAY_MENU: ["utility"],
        BAR_POPUP: ["utility"],
        CLOCK: ["utility"],
    }
    for path, wanted in expected.items():
        declared = namespaces(path)
        assert declared == wanted, f"{path.name}: scopes {declared} != {wanted}"
        for scope in declared:
            assert scope in KWIN_SCOPE_TYPES, (
                f"{path.name}: scope {scope!r} no existe en scopeToType() de KWin"
            )
            assert scope != "desktop", (
                f"{path.name}: no usar 'desktop' fuera del fondo (bug KWin 525792)"
            )
            assert not overview_heap_accepts_scope(scope), (
                f"{path.name}: scope {scope!r} -> "
                f"{KWIN_SCOPE_TYPES[scope]} entra en el WindowHeap de Overview"
            )


def test_overlays_avoid_the_slide_of_kwin_slidingnotifications() -> None:
    """KWin 6.7 desliza con un muelle Notification/CriticalNotification."""
    assert KWIN_SCOPE_TYPES["notification"] in KWIN_SLIDING_NOTIFICATION_TYPES
    assert (
        KWIN_SCOPE_TYPES["crititical-notification"]
        in KWIN_SLIDING_NOTIFICATION_TYPES
    )
    assert scope_is_kwin_compositor_neutral("utility")
    for path in all_qml_files():
        for scope in namespaces(path):
            window_type = KWIN_SCOPE_TYPES[scope]
            assert window_type not in KWIN_SLIDING_NOTIFICATION_TYPES, (
                f"{path.name}: scope {scope!r} -> {window_type}; KWin 6.7 "
                "activa slidingnotifications por defecto y la deslizaría "
                "desde el borde al mapearla (usar 'utility' para overlays)"
            )
            if path not in (BAR, DOCK) or scope != "dock":
                assert window_type not in KWIN_POPUP_OPEN_CLOSE_TYPES, (
                    f"{path.name}: scope {scope!r} -> {window_type} lo captura "
                    "fadingpopups; los overlays usan 'utility'"
                )


def test_bar_and_dock_are_docks_and_overlays_are_not_normal() -> None:
    """Barra/dock -> Dock; menús y esquinas -> tipo excluido por Overview."""
    for path in (BAR, DOCK):
        scope_type = KWIN_SCOPE_TYPES[namespaces(path)[0]]
        assert scope_type == "Dock"
        assert scope_type in OVERVIEW_EXCLUDED_TYPES

    for path in (DOCK, SECOND_MENU, APP_MENU, CORNERS):
        for scope in namespaces(path):
            if path is DOCK and scope == "dock":
                continue
            window_type = KWIN_SCOPE_TYPES[scope]
            assert window_type in OVERVIEW_EXCLUDED_TYPES, (
                f"{path.name}: {scope!r} -> {window_type} sigue entrando en "
                "el WindowHeap de Overview"
            )


def test_qml_files_import_wayland_for_the_attached_object() -> None:
    for path in panel_window_files():
        assert "import Quickshell.Wayland" in contents(path), (
            f"{path.name}: falta el import que expone WlrLayershell"
        )


def test_popup_menus_are_anchored_xdg_popups_not_layer_shell_panels() -> None:
    """Los menús emergentes no son layer-shell y no necesitan scope KWin."""
    for path in POPUP_MENUS:
        text = contents(path)
        assert "PopupWindow {" in text, f"{path.name}: falta la superficie popup"
        assert "PanelWindow {" not in text, (
            f"{path.name}: un menú emergente no debe ser un panel layer-shell"
        )
        assert "WlrLayershell.namespace" not in text
        assert "anchor.item" in text, (
            f"{path.name}: el popup debe anclarse a un item del panel padre"
        )


def test_bar_and_dock_keep_their_layers_and_exclusion_contract() -> None:
    bar = contents(BAR)
    dock = contents(DOCK)
    corners = contents(CORNERS)

    # El scope no toca capa, foco, máscara ni zona exclusiva existentes.
    assert "WlrLayershell.namespace: \"dock\"" in bar
    assert "exclusiveZone: bar.shown" in bar
    assert "mask: Region { item: hitArea }" in bar
    assert "WlrLayershell.namespace: \"dock\"" in dock
    assert "exclusiveZone: dock.integratedIntoBar ? 0" in dock
    assert "DockSmartHide.exclusiveZone(dock.dockPinned, dock.metrics)" in dock
    assert "mask: Region { item: hitArea }" in dock
    assert "WlrLayershell.layer: WlrLayer.Overlay" in corners
    assert "WlrLayershell.keyboardFocus: WlrKeyboardFocus.None" in corners
    assert "WlrLayershell.namespace: \"utility\"" in corners
    assert "caparazon:screen-corners" not in corners


def test_kwin_bridge_still_skips_dock_and_special_surfaces() -> None:
    """El puente no debe contar barra/dock/esquinas como ventanas de app."""
    bridge = contents(KWIN_BRIDGE)
    # windowRecords y windowAppIds descartan no-normales y skipTaskbar.
    assert "!c.normalWindow || c.skipTaskbar" in bridge
    # windowRecords y el cálculo de ocupación descartan dock/desktop.
    assert "c.desktopWindow || c.dock" in bridge
    # El cálculo de ocupación también descarta skipTaskbar/skipPager.
    assert "c.skipTaskbar || c.skipPager || c.desktopWindow || c.dock" in bridge


def test_integration_doc_records_scope_contract_and_limitation() -> None:
    doc = contents(INTEGRATION_DOC)
    assert "scopeToType" in doc
    assert "WlrLayershell.namespace" in doc
    assert "slidingnotifications" in doc
    assert "489791" in doc
    assert "PowerMenu.qml" in doc
    assert "WallpaperLayer.qml" in doc


def test_power_menu_keep_awake_and_visualizer_have_scopes() -> None:
    assert 'WlrLayershell.namespace: "utility"' in contents(POWER_MENU)
    assert 'WlrLayershell.namespace: "utility"' in contents(VISUALIZER)
    # La ventana auxiliar 1×1 del inhibidor de inactividad también es un
    # PanelWindow y necesita scope reconocido para no colapsar en Overview.
    shell = contents(SHELL)
    block = shell.split("id: keepAwakeWindow", 1)[1].split("IdleInhibitor", 1)[0]
    assert 'WlrLayershell.namespace: "utility"' in block
    assert "WlrLayershell.keyboardFocus: WlrKeyboardFocus.None" in block
