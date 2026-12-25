"""Contrato del resolvedor de iconos: qué nombres alternativos se prueban."""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path
from typing import TypedDict, cast

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "icon_names_harness.js"
ICON_NAMES = REPOSITORY_ROOT / "modules" / "icons" / "IconNames.js"

NODE_READER = """
const fs = require("node:fs");
const vm = require("node:vm");
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(process.argv[1], "utf8"), context);
process.stdout.write(JSON.stringify(context.candidates(process.argv[2])));
"""


class IconCase(TypedDict):
    """Resultado de un escenario de nombres de icono."""

    id: str
    name: str
    ok: bool
    detail: str


def run_cases() -> dict[str, IconCase]:
    """Ejecuta los escenarios de nombres y devuelve sus resultados por id."""
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    runner = node or "node"
    result = subprocess.run(  # noqa: S603
        [runner, str(HARNESS)],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    payload = cast("dict[str, object]", json.loads(result.stdout))
    raw = cast("list[IconCase]", payload["cases"])
    return {case["id"]: case for case in raw}


def assert_case(cases: dict[str, IconCase], case_id: str) -> None:
    """Falla si el escenario indicado no se cumple."""
    case = cases.get(case_id)
    assert case is not None, f"escenario ausente: {case_id}"
    assert case["ok"], f"{case['name']}: {case['detail']}"


def test_the_exact_name_is_always_tried_first() -> None:
    cases = run_cases()
    assert_case(cases, "exact_name_comes_first")


def test_icon_subdirectories_cover_standard_theme_folders() -> None:
    cases = run_cases()
    assert_case(cases, "icon_subdirs_cover_standard_folders")


def test_symbolic_and_lowercase_variants_are_offered() -> None:
    cases = run_cases()
    assert_case(cases, "symbolic_suffix_is_offered_without_the_suffix")
    assert_case(cases, "lowercase_variant_is_offered")


def test_reverse_dns_ids_offer_their_suffixes() -> None:
    cases = run_cases()
    assert_case(cases, "reverse_dns_suffixes_are_offered")


def test_candidates_are_unique_and_meaningful() -> None:
    cases = run_cases()
    assert_case(cases, "duplicates_are_removed")
    assert_case(cases, "plain_name_keeps_only_useful_variants")


def test_empty_names_and_paths_propose_nothing() -> None:
    cases = run_cases()
    assert_case(cases, "empty_name_has_no_candidates")
    assert_case(cases, "absolute_path_has_no_candidates")

def test_absolute_paths_and_file_urls_are_told_apart() -> None:
    cases = run_cases()
    assert_case(cases, "absolute_path_is_a_path")
    assert_case(cases, "file_url_is_a_url")


def test_theme_names_and_blanks_are_told_apart() -> None:
    cases = run_cases()
    assert_case(cases, "theme_name_is_a_name")
    assert_case(cases, "blank_name_is_empty")

def test_icon_file_names_lose_only_icon_extensions() -> None:
    cases = run_cases()
    assert_case(cases, "stem_strips_icon_extension")
    assert_case(cases, "stem_keeps_non_icon_extension")
    assert_case(cases, "stem_keeps_extensionless_name")


def test_paths_yield_a_theme_name_for_the_user_index() -> None:
    cases = run_cases()
    assert_case(cases, "path_name_takes_last_segment")
    assert_case(cases, "path_name_strips_extension")


def test_resolved_urls_are_passed_through() -> None:
    cases = run_cases()
    assert_case(cases, "image_url_is_a_url")
    assert_case(cases, "qrc_url_is_a_url")


def test_the_best_variant_of_an_icon_is_the_one_kept() -> None:
    cases = run_cases()
    assert_case(cases, "scalable_variant_wins_over_the_small_ones")
    assert_case(cases, "medium_variant_wins_over_the_tiny_one")
    assert_case(cases, "vector_wins_over_the_bitmap_of_the_same_size")
    assert_case(cases, "file_without_a_size_directory_has_a_middle_rank")


def test_the_active_theme_wins_over_inherited_ones() -> None:
    cases = run_cases()
    assert_case(cases, "active_theme_wins_over_inherited_even_at_a_smaller_size")
    assert_case(cases, "inherited_theme_wins_over_hicolor")
    assert_case(cases, "size_ranking_is_kept_inside_the_same_theme")
    assert_case(cases, "icons_outside_the_search_order_have_no_theme_bonus")


def run_candidates(name: str) -> list[str]:
    """Candidatos de un nombre concreto usando el IconNames.js real."""
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    result = subprocess.run(  # noqa: S603
        [node, "-e", NODE_READER, str(ICON_NAMES), name],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return cast("list[str]", json.loads(result.stdout))


def test_youtube_music_never_falls_back_to_the_github_icon() -> None:
    """com.github.th_ch.youtube_music no debe probar "github" (app de GitHub).

    En ids alojados en GitHub el tramo "github" es la plataforma, no la app;
    el icono correcto es el de YouTube Music (o su alias con guiones).
    """
    names = run_candidates("com.github.th_ch.youtube_music")

    assert names[0] == "com.github.th_ch.youtube_music"
    # El único candidato que menciona github es el id exacto de la app.
    assert "github" not in names
    assert not any(candidate.startswith("github.") for candidate in names)
    assert names.count("com.github.th_ch.youtube_music") == 1
    assert "youtube-music" in names
    assert "youtube_music" in names


def test_gaming_return_has_its_steamdeck_alias() -> None:
    """Modo Gaming usa Icon=gaming-return; Papirus lo llama steamdeck-gaming-return."""
    names = run_candidates("gaming-return")

    assert names[0] == "gaming-return"
    assert "steamdeck-gaming-return" in names


def test_reverse_dns_vendor_segments_are_not_icon_candidates() -> None:
    """org.kde.dolphin no debe probar "kde" como si fuese el icono de Dolphin."""
    names = run_candidates("org.kde.dolphin")

    assert names[0] == "org.kde.dolphin"
    assert "kde" not in names
    assert "dolphin" in names
