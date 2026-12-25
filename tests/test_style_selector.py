"""Contrato de la tarjeta unificada «Apariencia» en Configs.

Comprueba que AppearancePanel reúne en tres pestañas la forma (FormaPanel),
el estilo visual (StyleProfilesPanel) y la paleta, que ShellConfigPanel la
integra una sola vez sin romper el Flickable y que elegir una paleta ya no
revierte el estilo visual elegido.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu"
STYLE_PANEL = SECOND_MENU / "StyleProfilesPanel.qml"
SHELL_PANEL = SECOND_MENU / "ShellConfigPanel.qml"
APPEARANCE_PANEL = SECOND_MENU / "AppearancePanel.qml"


def test_appearance_panel_has_shape_style_and_palette_tabs() -> None:
    assert APPEARANCE_PANEL.is_file()
    contents = APPEARANCE_PANEL.read_text(encoding="utf-8")

    assert "ConfigCard {" in contents
    assert 'title: "Apariencia"' in contents
    assert 'glyph: "猫"' in contents
    assert "Theme.profileKanji" in contents
    assert "Theme.profileName" in contents
    assert 'property string tab: "forma"' in contents
    assert 'label: "Forma"' in contents
    assert 'label: "Estilo visual"' in contents
    assert 'label: "Paleta"' in contents
    assert 'label: "Perfiles"' not in contents
    assert "SegmentedChoice {" in contents
    assert "FormaPanel {" in contents
    assert "StyleProfilesPanel {" in contents
    assert "tab === \"forma\"" in contents
    assert "tab === \"estilo\"" in contents
    assert "tab === \"paleta\"" in contents
    assert 'tab === "perfiles"' not in contents
    assert "QtQuick.Controls" not in contents
    assert not re.search(r"#[0-9a-fA-F]{3,8}\b", contents)


def test_style_profiles_panel_is_content_without_its_own_card() -> None:
    assert STYLE_PANEL.is_file()
    contents = STYLE_PANEL.read_text(encoding="utf-8")

    assert "ConfigCard {" not in contents
    assert "ColumnLayout {" in contents
    assert 'title: "Estilos visuales"' not in contents
    assert "StyleProfiles.profiles()" in contents


def test_style_profiles_panel_lists_all_profiles_via_styleprofiles() -> None:
    contents = STYLE_PANEL.read_text(encoding="utf-8")

    assert 'import "../../theme/StyleProfiles.js" as StyleProfiles' in contents
    assert "StyleProfiles.profiles()" in contents
    assert "Repeater {" in contents
    assert "model: styleProfilesPanel.profileList" in contents
    assert "GridLayout {" in contents
    assert "ThemeStyle.profile === profileCard.modelData.id" in contents


def test_style_profiles_use_styled_surface_previews() -> None:
    contents = STYLE_PANEL.read_text(encoding="utf-8")

    assert 'import "../../components"' in contents
    assert "StyledSurface {" in contents
    assert "profileId: profileCard.modelData.id" in contents
    for variant in ("popup", "bar", "dock", "chip"):
        assert f'variant: "{variant}"' in contents
    assert "radius: -1" in contents


def test_style_profiles_panel_applies_profile_without_touching_palette() -> None:
    contents = STYLE_PANEL.read_text(encoding="utf-8")

    assert "ThemeStyle.setAutoStyle(false);" in contents
    assert "ThemeStyle.setProfile(profileCard.modelData.id);" in contents
    assert "ThemeStyle.applyProfile(" not in contents
    assert contents.index("ThemeStyle.setAutoStyle(false)") < contents.index(
        "ThemeStyle.setProfile(profileCard.modelData.id)"
    )


def test_style_profiles_panel_uses_theme_tokens_without_controls() -> None:
    contents = STYLE_PANEL.read_text(encoding="utf-8")

    assert "QtQuick.Controls" not in contents
    assert "MouseArea" in contents
    assert "HoverHandler" in contents
    for token in (
        "Theme.m3Primary",
        "Theme.chip",
        "Theme.chipHover",
        "Theme.text",
        "Theme.textDim",
        "Theme.m3OnPrimary",
    ):
        assert token in contents
    assert not re.search(r"#[0-9a-fA-F]{3,8}\b", contents)


def test_shell_panel_integrates_the_single_appearance_card() -> None:
    shell = SHELL_PANEL.read_text(encoding="utf-8")
    appearance = APPEARANCE_PANEL.read_text(encoding="utf-8")

    assert "AppearancePanel {" in shell
    assert "id: appearanceSection" in shell
    assert "id: dashboard" in shell
    assert "id: batteryCard" in shell
    assert shell.index("id: appearanceSection") < shell.index("id: dashboard")
    # Hay una sola tarjeta de Apariencia, integrada en la shell.
    assert "id: styleProfilesSection" not in shell
    assert 'title: "Apariencia"' not in shell
    assert "StyleProfilesPanel {" not in shell
    assert "AppearancePanel {" in shell
    assert "StyleProfilesPanel {" in appearance
    assert "FormaPanel {" in appearance
    assert "contentHeight: body.implicitHeight" in shell
    assert "QtQuick.Controls" not in shell
    assert "QtQuick.Controls" not in appearance


def test_choosing_a_palette_keeps_the_visual_profile() -> None:
    contents = APPEARANCE_PANEL.read_text(encoding="utf-8")
    start = contents.index("id: paletteCard")
    click = contents.index("onClicked:", start)
    style_call = contents.index("ThemeStyle.setStyle(paletteCard.modelData.key)", click)
    handle = contents[click:style_call + 60]

    assert "ThemeStyle.setAutoStyle(false)" in handle
    assert "ThemeStyle.setStyle(paletteCard.modelData.key)" in handle
    # La paleta y el estilo visual son dimensiones independientes: elegir
    # colores no devuelve silenciosamente el perfil a Caparazón.
    assert "ThemeStyle.setProfile(" not in handle
    assert "ThemeStyle.setProfile(\"caparazon\")" not in contents
    assert handle.index("ThemeStyle.setAutoStyle(false)") < handle.index(
        "ThemeStyle.setStyle(paletteCard.modelData.key)"
    )
