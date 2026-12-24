"""Guardas contra null/length/undefined en dock y música en runtime.

Los reproductores MPRIS aparecen y desaparecen, y Qt puede reevaluar un
binding antes de que se actualice una propiedad derivada como ``hasPlayer`` o
``hasLength``. Estos contratos estáticos fijan las comprobaciones que evitan
``TypeError: Cannot read property 'length' of null`` y divisiones por cero en
el widget del dock, el panel de música y el visualizador de fondo.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
DOCK = REPOSITORY_ROOT / "modules" / "dock"
MUSIC = REPOSITORY_ROOT / "modules" / "music"
ENGINE = MUSIC / "visualizer"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu"

MUSIC_WIDGET = DOCK / "MusicWidget.qml"
MUSIC_PANEL = SECOND_MENU / "MusicPanel.qml"
DESKTOP_VISUALIZER = MUSIC / "DesktopVisualizer.qml"
FEED = ENGINE / "VisualizerFeed.qml"
VIEW = ENGINE / "VisualizerView.qml"
MOTION = ENGINE / "VisualizerMotion.qml"
AURA_MOTION = ENGINE / "VisualizerAuraMotion.qml"
FIELD = ENGINE / "SpectrumField.qml"
AURA_FIELD = ENGINE / "AuraField.qml"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_music_widget_progress_guards_a_null_player() -> None:
    widget = contents(MUSIC_WIDGET)

    assert "readonly property bool hasLength: player !== null && player !== undefined" in widget
    assert "readonly property real progress: hasLength && player" in widget
    assert "&& Number(player.length) > 0" in widget
    assert "(Number(displayPosition) || 0) / Number(player.length)" in widget
    # No puede quedar la división pelada que provocaba el TypeError del journal.
    assert "displayPosition / player.length" not in widget
    assert "readonly property bool hasPlayer: player !== null && player !== undefined" in widget
    assert "String(candidate.trackTitle || \"\")" in widget
    assert "running: root.player ? root.player.isPlaying : false" in widget
    assert "running: coverImage.visible && root.player" in widget
    assert "available: root.player ? root.player.canGoNext : false" in widget
    assert "available: root.player ? root.player.canGoPrevious : false" in widget
    assert "available: root.player ? root.player.canTogglePlaying : false" in widget


def test_music_panel_guards_player_null_in_bindings_and_actions() -> None:
    panel = contents(MUSIC_PANEL)

    assert "readonly property bool hasPlayer: player !== null && player !== undefined" in panel
    assert "readonly property bool playing: hasPlayer && player ? player.isPlaying : false" in panel
    assert "readonly property string trackArtist: hasPlayer && player" in panel
    assert "readonly property bool hasLength: player !== null && player !== undefined" in panel
    assert "readonly property bool canSeek: hasLength && player" in panel
    assert "readonly property real progress: hasLength && player" in panel
    assert "displayPosition / player.length" not in panel
    assert "if (!canSeek || !player) return;" in panel
    assert "const length = Number(player.length);" in panel
    assert "if (!(length > 0)) return;" in panel
    assert "readonly property bool shuffleOn: hasPlayer && player" in panel
    assert "readonly property bool loopSupported: hasPlayer && player" in panel
    assert "if (!loopSupported || !player) return;" in panel
    assert "root.hasLength && root.player" in panel
    # Barra de progreso y tiempos, normal y compacto.
    assert "seek.dragging && root.hasLength && root.player" in panel
    assert "root.hasLength && root.player" in panel
    assert "compactProgress.dragging\n                    && root.hasLength && root.player" in panel
    assert "root.hasLength && root.player\n                        ? root.formatTime(root.player.length) : \"--:--\"" in panel
    # Botones: disponibilidad y acción comprueban el reproductor.
    assert "available: root.hasPlayer && root.player" in panel
    assert "? root.player.canGoPrevious : false" in panel
    assert "? root.player.canTogglePlaying : false" in panel
    assert "? root.player.canGoNext : false" in panel
    assert "? root.player.shuffleSupported : false" in panel
    assert "onClicked: if (root.player) root.player.previous()" in panel
    assert "onClicked: if (root.player) root.player.togglePlaying()" in panel
    assert "onClicked: if (root.player) root.player.next()" in panel
    assert "enabled: root.hasPlayer && root.player" in panel
    # Letra: modelo ausente y duración de palabra cero no rompen el binding.
    assert "readonly property var words: (lineItem.modelData" in panel
    assert "readonly property bool wordSynced: lineItem.words.length > 0" in panel
    assert "model: lineItem.words" in panel
    assert "const span = (Number(modelData.e) || 0) - from;" in panel
    assert "/ (span > 0 ? span : 0.05)" in panel
    assert "lineItem.modelData && lineItem.modelData.text" in panel
    assert "if (root.player && Number(root.player.length) > 0)" in panel


def test_visualizer_view_tolerates_a_null_cfg() -> None:
    view = contents(VIEW)

    assert "required property VizItem cfg" not in view
    assert "property VizItem cfg: fallbackCfg" in view
    assert "VizItem {\n        id: fallbackCfg\n    }" in view
    assert 'readonly property string style: root.cfg ? root.cfg.styleId : "bars"' in view
    assert "cfg: root.cfg ? root.cfg : fallbackCfg" in view
    assert "fps: root.cfg ? root.cfg.fps : 60" in view
    assert "adaptive: root.cfg ? root.cfg.adaptive : true" in view
    assert "if (root.cfg && root.cfg.gradient" in view
    assert "if (root.cfg && root.cfg.hasAuraTriad)" in view
    assert "shape: root.cfg ? root.cfg.shape" in view
    assert "peakCaps: root.cfg ? (root.cfg.peaks && root.cfg.peaksApply) : false" in view
    assert "edges: root.cfg ? root.cfg.auraEdges" in view
    assert "opacity: (root.cfg ? root.cfg.auraOpacity : 1.0) * auraMotion.fade" in view


def test_motions_tolerate_null_cfg_null_peaks_and_bad_fps() -> None:
    for path in (MOTION, AURA_MOTION):
        text = contents(path)
        assert "required property VizItem cfg" not in text
        assert "property VizItem cfg: fallbackCfg" in text
        assert "VizItem { id: fallbackCfg }" in text
        assert "onCfgChanged: if (!motion.cfg) motion.cfg = fallbackCfg" in text
        # El intervalo del Timer nunca puede dividir entre cero ni ser <= 0.
        assert "interval: Math.max(1, Math.round(1000 / Math.max(1," in text

    motion = contents(MOTION)
    assert "else if (motion.peaks && motion.peaks.length)" in motion
    assert "if (motion.peaks && motion.peaks.length)" in motion
    # levels=[] sigue siendo válido: rawLevel y resample ya tratan length 0.
    assert "var v = (l && s < l.length) ? l[s] : 0;" in motion
    assert "SpectrumMath.resample(motion.sourceLevels, n)" in motion

    aura = contents(AURA_MOTION)
    assert "var source = motion.demoing ? motion.demoLevels() : motion.sourceLevels;" in aura
    assert "if (!source)\n            source = [];" in aura


def test_visualizer_feed_guards_bad_frames_and_releases_on_destruction() -> None:
    feed = contents(FEED)

    assert "|| { levels: [], peak: 0 };" in feed
    assert "root.levels = frame.levels || [];" in feed
    assert "root.sourceSounding = frame.peak > 0.02;" in feed
    assert "SpectrumMath.levelsFromBytes(wavesAdapter.spec)" in feed
    assert "root.holdingFeed = false;" in feed
    assert "SpectrumFeed.release();" in feed
    assert "Component.onDestruction" in feed



def test_fields_guard_empty_or_null_levels() -> None:
    field = contents(FIELD)
    assert "if (!c)\n            return Qt.vector4d(1, 1, 1, 1);" in field
    assert 'typeof src.length === "number"' in field
    assert "property bool ready: false" in field
    assert "if (!root.ready)" in field
    assert "root.ready = true;" in field
    assert "onDrawBandsChanged: root.push()" in field

    aura = contents(AURA_FIELD)
    assert "root.active && root.bands\n        && root.bands.length >= 2" in aura
    assert "var s = (src && src.length) ? src : [];" in aura


def test_desktop_visualizer_guards_null_settings_and_screen() -> None:
    desktop = contents(DESKTOP_VISUALIZER)
    assert "root.settings\n        && root.settings.desktopVisualizerConfig" in desktop
    assert "root.screen ? root.screen.width : 1920" in desktop
    assert "root.screen ? root.screen.height : 1080" in desktop

