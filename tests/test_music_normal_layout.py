"""Contrato visual del modo normal de la categoría Música.

El modo normal muestra el álbum con su vinilo a la izquierda, la letra flotando
a la derecha sobre un fondo ambiental desenfocado y una sola tarjeta-píldora
al pie con progreso y controles en la misma fila. El modo compacto queda
fuera de este contrato (lo cubre ``test_music_compact.py``).
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
MUSIC_PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "MusicPanel.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"


def panel_contents() -> str:
    return MUSIC_PANEL.read_text(encoding="utf-8")


def test_the_ambient_background_covers_the_whole_card() -> None:
    """El fondo ambiental vive en la tarjeta, recortado a su radio.

    Antes estaba dentro de MusicPanel y se cortaba en el rail y los
    márgenes; ahora SecondMenu lo pinta detrás del rail y del contenido.
    """
    panel = panel_contents()
    menu = SECOND_MENU.read_text(encoding="utf-8")
    ambient = menu.split(
        "ClippingRectangle {\n            id: musicAmbient", 1
    )[1].split("id: rail", 1)[0]

    assert "readonly property string ambientSource: root.coverSource" in panel
    assert "readonly property bool ambientActive: true" in panel
    assert "id: ambient\n" not in panel
    assert "readonly property bool compactAmbient" in ambient
    assert "visible: !musicAmbient.compactAmbient" in ambient
    assert "visible: musicAmbient.compactAmbient" in ambient
    assert "orientation: Gradient.Vertical" in ambient
    assert "musicLoader.item.compact" in ambient

    assert "retroRadius(24)" in ambient
    assert "musicLoader.item.ambientSource" in ambient
    assert "musicLoader.item.ambientActive" in ambient
    assert "blurEnabled: true" in ambient
    assert "blurMax: 110" in ambient
    assert "saturation: 0.35" in ambient
    assert "orientation: Gradient.Horizontal" in ambient
    assert "Qt.alpha(Theme.surface" in ambient
    assert menu.index("id: cardFx") < menu.index("id: musicAmbient")
    assert menu.index("id: musicAmbient") < menu.index("id: rail")


def test_cover_and_ambient_crossfade_on_track_change() -> None:
    """La carátula y el fondo ambiental cambian con fundido, sin saltos."""
    panel = panel_contents()
    menu = SECOND_MENU.read_text(encoding="utf-8")
    fade = (
        REPOSITORY_ROOT / "modules" / "music" / "CrossfadeImage.qml"
    ).read_text(encoding="utf-8")
    ambient = menu.split(
        "ClippingRectangle {\n            id: musicAmbient", 1
    )[1].split("id: rail", 1)[0]

    assert "AlbumCover {" in panel
    assert "VinylDisc {" in panel
    assert "artSource: root.coverSource" in panel
    assert "CrossfadeImage {" in ambient
    assert "musicLoader.item.ambientSource" in ambient
    assert "scale: 1.06 - 0.06 * enter" in fade
    assert "property int duration: 480" in fade
    assert "duration: 520" in ambient


def test_the_cover_keeps_the_old_art_until_the_new_one_is_ready() -> None:
    """La carátula no se queda en negro al cambiar de pista.

    El componente tiene dos lienzos: el frontal, con el arte actual, y el de
    atrás, que carga el siguiente. El frontal no se vacía hasta que el arte
    nuevo entra, así que nunca hay un hueco entre las dos carátulas.
    """
    fade = (
        REPOSITORY_ROOT / "modules" / "music" / "CrossfadeImage.qml"
    ).read_text(encoding="utf-8")

    # Dos lienzos con papeles que se intercambian.
    assert "property Image front: imageA" in fade
    assert "property Image back: imageB" in fade
    assert "function swap()" in fade
    assert "back.source = url" in fade
    # El arte viejo no se recarga: se suelta al terminar la mezcla.
    assert 'back.source = ""' in fade
    assert "backSource" not in fade
    # El lienzo que entra sólo se dibuja cuando ya tiene la imagen.
    assert "visible: status === Image.Ready" in fade
    assert "property real enter: 0" in fade
    assert "opacity: enter" in fade
    # Y entra por encima del actual para que la mezcla se vea.
    assert "z: cf.back === imageA ? 1 : 0" in fade
    assert "z: cf.back === imageB ? 1 : 0" in fade


def test_the_lyrics_float_without_a_card_and_highlight_the_current_line() -> None:
    """Sin tarjeta de fondo: la línea activa crece y pasa a blanco."""
    panel = panel_contents()
    lyrics_card = panel.split("id: lyricsCard", 1)[1].split("id: lyricsList", 1)[0]

    assert 'color: "transparent"' in lyrics_card
    assert "color: Theme.chip" not in lyrics_card

    delegate = panel.split("id: lineItem", 1)[1].split("MouseArea", 1)[0]
    dim = delegate.split("id: dimText", 1)[1].split("id: currentText", 1)[0]
    lit = delegate.split("id: currentText", 1)[1].split("id: wordsLoader", 1)[0]

    assert "font.pixelSize: 13" in dim
    assert "font.weight: Font.Normal" in dim
    assert "color: Theme.textDim" in dim
    assert "font.pixelSize: 20" in lit
    assert "font.weight: Font.Bold" in lit
    assert "color: Theme.text" in lit
    assert "Text.AlignHCenter" in dim and "Text.AlignHCenter" in lit


def test_the_focused_line_crossfades_when_the_lyric_changes() -> None:
    """La línea atenuada y la resaltada se mezclan sin parpadear."""
    panel = panel_contents()
    delegate = panel.split("id: lineItem", 1)[1].split("MouseArea", 1)[0]

    assert "property real focusAmount: current ? 1 : 0" in delegate
    assert "Behavior on focusAmount" in delegate
    assert "opacity: lineItem.dimOpacity" in delegate
    assert "* (1 - lineItem.focusAmount)" in delegate
    assert "opacity: lineItem.wordSynced ? 0" in delegate
    assert ": lineItem.focusAmount" in delegate
    assert "opacity: lineItem.focusAmount" in delegate
    assert "Behavior on height" in delegate
    # Nada de ocultar y volver a mostrar la misma línea (parpadeo).
    assert "appear" not in delegate
    assert "SequentialAnimation" not in delegate


def test_inactive_lyric_lines_blur_away_from_the_current_one() -> None:
    """Al cambiar de verso las líneas entran y salen de foco."""
    panel = panel_contents()
    delegate = panel.split("id: lineItem", 1)[1].split("MouseArea", 1)[0]

    assert "readonly property real blurAmount: Math.min(0.85," in delegate
    assert "lineItem.distance * 0.24)" in delegate
    # Todas las líneas llevan blur, no sólo las cercanas a la activa.
    assert "layer.enabled: true" in delegate
    assert "blurEnabled: true" in delegate
    assert "blur: lineItem.blurAmount" in delegate
    assert "blurMax: 18" in delegate
    assert "Behavior on blur" in delegate


def test_the_album_resizes_between_the_small_and_the_large_size() -> None:
    """Con letra el álbum es pequeño y sin letra grande, fundiéndose.

    Hay un solo álbum, que crece o se encoge: si se dibujaran las dos
    versiones a la vez, al fundirse quedaría el rastro de la grande. La
    portada se decodifica a un tamaño fijo, porque si el decode dependiera
    del tamaño animado la imagen se volvería a decodificar en cada
    fotograma y la carátula parpadearía al cambiar de tamaño.
    """
    panel = panel_contents()
    cover = (
        REPOSITORY_ROOT / "modules" / "music" / "AlbumCover.qml"
    ).read_text(encoding="utf-8")

    # Una mezcla animada entre los dos modos.
    assert "readonly property bool albumSmall: root.hasLyrics && !root.compact" in panel
    assert "property real albumMix: root.albumSmall ? 0 : 1" in panel
    assert "Behavior on albumMix" in panel
    # Un solo álbum: no hay dos capas superpuestas ni rastro de la grande.
    assert "id: album\n" in panel
    assert "id: albumSmall" not in panel
    assert "id: albumLarge" not in panel
    assert "width: stage.coverSize" in panel
    # Tamaños fijos: el decode no depende del tamaño que se anima.
    assert "readonly property real smallCoverSize" in panel
    assert "readonly property real fullCoverSize" in panel
    assert "readonly property int coverDecodeSize: 512" in panel
    assert "decodeSize: stage.coverDecodeSize" in panel
    assert "Math.ceil(stage.coverSize)" not in panel
    assert "decodeSize: box.decodeSize" in cover
    assert "decodeLimit" not in cover


def test_the_album_has_its_own_cover_and_vinyl_components() -> None:
    """La carátula y el vinilo son componentes reutilizables."""
    panel = panel_contents()

    assert "AlbumCover {" in panel
    assert "VinylDisc {" in panel
    assert (REPOSITORY_ROOT / "modules" / "music" / "AlbumCover.qml").is_file()
    assert (REPOSITORY_ROOT / "modules" / "music" / "VinylDisc.qml").is_file()


def test_the_lyrics_keep_their_width_while_the_album_changes_size() -> None:
    """La letra no se reenvuelve al cambiar el tamaño del álbum."""
    panel = panel_contents()
    lyrics_card = panel.split("id: lyricsCard", 1)[1].split("id: lyricsList", 1)[0]

    assert "anchors.leftMargin: Math.round(body.width * 0.5) + 12" in lyrics_card
    assert "anchors.left: stage.right" not in lyrics_card


def test_the_title_is_centered_under_the_album() -> None:
    """El título sigue al álbum y no al conjunto con el vinilo."""
    panel = panel_contents()
    theme = THEME.read_text(encoding="utf-8")

    assert "id: metaColumn" in panel
    assert "readonly property real coverCenter: (stage.width - discs.width) / 2" in panel
    assert "+ discs.shift + stage.coverSize / 2" in panel
    assert "font.family: root.compact ? Theme.fontUI : Theme.fontSerif" in panel
    assert 'readonly property string fontSerif: "Noto Serif"' in theme
    assert "font.pixelSize: 18" in panel
    assert 'readonly property string fontSerif: "Noto Serif"' in theme


def test_progress_and_controls_share_one_pill_row() -> None:
    """La tarjeta inferior es una sola fila con tiempos, seek y botones."""
    panel = panel_contents()
    controls = panel.split("id: controlsCard", 1)[1].split(
        "// ── Espectro", 1
    )[0]

    assert "height: 72" in controls
    assert "retroRadius(24)" in controls
    assert "color: Qt.alpha(Theme.chip, 0.72)" in controls
    assert "id: controlsRow" in controls
    assert "id: timeLeft" in controls
    assert "id: seek" in controls
    assert "id: timeRight" in controls
    assert "id: controls\n" in controls
    assert controls.index("id: timeLeft") < controls.index("id: seek")
    assert controls.index("id: seek") < controls.index("id: timeRight")
    assert controls.index("id: timeRight") < controls.index("id: controls\n")
    assert "id: progressRow" not in controls

    for glyph in ('"shuffle"', '"prev"', '"next"', '"repeat"'):
        assert f"glyph: {glyph}" in controls
    assert 'glyph: root.playing ? "pause" : "play"' in controls
