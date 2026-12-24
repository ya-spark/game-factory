#!/usr/bin/env python3
"""The TV option of new_game.py: generates one Android TV app from template/flutter-tv-template.

    python3 scripts/new_game.py --tv --id mind_ember --name "Mind Ember" --package com.activemindcraft.mindember.tv \\
        --seed-color "#FF7A45" --games block_puzzle,sudoku --res <android res folder> --out <dir>

What a TV app does not have, compared with a phone app: ads, a coin shop, a leaderboard, sharing, notifications and touch.
What it has instead: menus and games played with a remote (`tv_container/`), the TV launcher entry and its banner.

--games takes ids from games/, in menu order, each with optional marks: `tug_of_war:harder:3-6` is the harder version, for school
years 3 to 6 only. `quick_quiz` is the shell's own quiz. --years 0-6 makes a learning app; --content is then the folder of the content
repository (its packs/ and topics.yaml), whose live free packs of those years are copied in.
"""

from __future__ import annotations

import hashlib
import json
import re
import shutil
import subprocess
from pathlib import Path

import new_game as ng

TV_TEMPLATE = ng.REPO_ROOT / "template" / "flutter-tv-template"
VERSION_RE = re.compile(r"^\d+\.\d+\.\d+$")
YEARS_RE = re.compile(r"^(\d{1,2})-(\d{1,2})$")
# A vector or bitmap of each: the launcher cannot show the app without them.
NEEDED_RES = ("mipmap-xhdpi/ic_launcher.png", "drawable-xhdpi/tv_banner.png")


def parse_years(value: str | None) -> tuple[int, int] | None:
    if value is None:
        return None
    m = YEARS_RE.match(value)
    if not m or not 0 <= int(m[1]) <= int(m[2]) <= 12:
        raise ng.GenError(f"invalid years {value!r}: for example 0-6 (0 is Foundation, 12 the last year)")
    return int(m[1]), int(m[2])


def parse_games(value: str | None, games_dir: Path = ng.GAMES_DIR) -> list[dict]:
    """`a,b:harder,c:3-6` as [{id, harder, years}], checked against games/."""
    out: list[dict] = []
    for part in filter(None, (p.strip() for p in (value or "").split(","))):
        gid, *marks = part.split(":")
        game = {"id": gid, "harder": False, "years": None}
        for m in marks:
            if m == "harder":
                game["harder"] = True
            else:
                game["years"] = parse_years(m)
        if gid != "quick_quiz" and not (games_dir / gid / "pubspec.yaml").is_file():
            raise ng.GenError(f"unknown game {gid!r}: no such folder in {games_dir}")
        if any(g["id"] == gid for g in out):
            raise ng.GenError(f"game {gid!r} is listed twice")
        out.append(game)
    if not out:
        raise ng.GenError("--tv needs --games")
    return out


def _entry(game: dict, games_dir: Path) -> str:
    gid = game["id"]
    if gid in ng.ARCADE:
        return ng.arcade_entry(gid)
    name = "tvQuickQuizGame" if gid == "quick_quiz" else ng.game_entry_name(gid, games_dir)
    if name is None:
        raise ng.GenError(f"{gid}: no game entry found in its package")
    if game["harder"]:
        name += "For(harder: true)"
    years = game["years"]
    limits = f", minYear: {years[0]}, maxYear: {years[1]}" if years else ""
    return f"  RegistryEntry({name}{limits}),\n"


def app_dart(name: str, color: str, version: str, games: list[dict], years: tuple[int, int] | None,
             games_dir: Path = ng.GAMES_DIR) -> str:
    """lib/app.dart: what this app is, for tv_container."""
    packages = sorted(g["id"] for g in games if g["id"] != "quick_quiz")
    hosts = [g for g in packages if ng.ARCADE.get(g, {}).get("host")]
    imports = ["package:flutter/material.dart", "package:game_core/game_core.dart", "package:tv_container/tv_container.dart"]
    imports += [f"package:game_{g}/{g}.dart" for g in packages if g not in hosts]
    text = "".join(f"import '{i}';\n" for i in sorted(imports))
    if hosts:
        text += "\n" + "".join(f"import 'host/{g}/{g}_host.dart';\n" for g in hosts)
    entries = "".join(_entry(g, games_dir) for g in games)
    span = f"  years: (first: {years[0]}, last: {years[1]}),\n" if years else ""
    return (
        f"{text}\n/// This app: its name, its colour and its games. Written by game-factory/scripts/tv_app.py; change it there.\n"
        f"final TvAppConfig app = TvAppConfig(\n  title: '{name}',\n  seed: const Color(0xFF{color[1:].upper()}),\n"
        f"  version: '{version}',\n{span}  games: MiniGameRegistry([\n{entries}  ]),\n);\n"
    )


def write_adapter(out: Path, game_id: str, app_package: str) -> None:
    """The phone apps' own adapter for a host game, over the TV shell's services (same names, other package)."""
    ng.write_adapter(out, game_id, app_package)
    for f in (out / "lib" / "host" / game_id).glob("*.dart"):
        text = f.read_text(encoding="utf-8")
        f.write_text(text.replace(f"package:{app_package}/core/", "package:tv_container/core/"), encoding="utf-8")


def sync_content(source: Path, dest: Path, years: tuple[int, int]) -> dict:
    """Copies the live free packs (and their lessons) of `years` from the content repository into dest (assets/content)."""
    packs_dir = source / "packs"
    if not packs_dir.is_dir() or not (source / "topics.yaml").is_file():
        raise ng.GenError(f"no packs/ and topics.yaml in the content folder {source}")
    if dest.exists():
        shutil.rmtree(dest)
    (dest / "packs").mkdir(parents=True)
    entries, lessons = [], 0

    def copy(src: Path) -> dict:
        # Written without the spaces of the source file: a third smaller, and the app reads it faster.
        data = json.dumps(json.loads(src.read_text(encoding="utf-8")), ensure_ascii=False, separators=(",", ":")).encode()
        (dest / "packs" / src.name).write_bytes(data)
        return {"path": f"packs/{src.name}", "sha256": hashlib.sha256(data).hexdigest(), "size": len(data)}

    for folder in sorted(p for p in packs_dir.iterdir() if p.is_dir()):
        src = folder / f"{folder.name}.json"
        if not src.is_file():
            continue
        pack = json.loads(src.read_text(encoding="utf-8"))
        if pack.get("product_id") or pack.get("status", "live") != "live" or not years[0] <= pack["year"] <= years[1]:
            continue
        entry = {
            "id": pack["id"], "version": pack["version"], "subject": pack["subject"], "year": pack["year"], "topic": pack["topic"],
            "title": pack["title"], "product_id": None, "status": "live", "items": len(pack["items"]), "file": copy(src), "assets": [],
        }
        lesson = folder / f"{folder.name}.lesson.json"
        if lesson.is_file() and not json.loads(lesson.read_text(encoding="utf-8")).get("hidden"):
            entry["lesson"] = copy(lesson)
            lessons += 1
        entries.append(entry)
    if not entries:
        raise ng.GenError(f"no live packs for years {years[0]} to {years[1]} in {source}")
    index = {"format": 1, "app": "tv", "lang": "en-AU", "version": 1, "packs": entries}
    (dest / "index.json").write_text(json.dumps(index, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    shutil.copyfile(source / "topics.yaml", dest / "topics.yaml")
    head = subprocess.run(["git", "-C", str(source), "rev-parse", "HEAD"], capture_output=True, text=True, check=False)
    lock = {"commit": head.stdout.strip() or "unknown", "years": list(years), "packs": len(entries),
            "questions": sum(e["items"] for e in entries), "lessons": lessons}
    (dest.parent / "content.lock.json").write_text(json.dumps(lock, indent=1) + "\n", encoding="utf-8")
    (dest.parent / "LICENSES.md").write_text(
        "# Asset licences\n\n`assets/content/**`: original questions and lessons written for the studio, copied from the studio's content "
        "repository at the commit in `assets/content.lock.json`. Do not edit them here.\n", encoding="utf-8")
    return lock


def generate_tv(app_id: str, name: str, package: str, color: str, out: Path, *, games: str | None, res: Path | None,
                years: str | None = None, content: Path | None = None, version: str = "1.0.0", ref: str | None = None,
                local: bool = False, template: Path = TV_TEMPLATE, games_dir: Path = ng.GAMES_DIR) -> Path:
    ng.validate_id(app_id)
    ng.validate_name(name)
    ng.validate_package(package)
    ng.validate_color(color)
    if not VERSION_RE.match(version):
        raise ng.GenError(f"invalid --app-version {version!r}: expected x.y.z")
    span = parse_years(years)
    game_list = parse_games(games, games_dir)
    if span and content is None:
        raise ng.GenError("--years needs --content")
    if not span and any(g["id"] not in ng.ARCADE for g in game_list):
        raise ng.GenError("a game with questions needs --years and --content")
    if res is None or not all((res / f).is_file() for f in NEEDED_RES):
        raise ng.GenError(f"--res must be an Android res folder with {' and '.join(NEEDED_RES)}")
    ref = ref or ng.factory_head()
    if not ng.SHA_RE.match(ref):
        raise ng.GenError(f"invalid --ref {ref!r}: a full 40-character commit sha of game-factory main")
    if out.exists() and (not out.is_dir() or any(out.iterdir())):
        raise ng.GenError(f"refusing to overwrite non-empty or non-directory --out: {out}")

    shutil.copytree(template, out, dirs_exist_ok=True, ignore=shutil.ignore_patterns(
        ".dart_tool", "build", "local.properties", "README.md", "pubspec.lock"))
    shutil.copytree(res, out / "android" / "app" / "src" / "main" / "res", dirs_exist_ok=True)
    packages = sorted(g["id"] for g in game_list if g["id"] != "quick_quiz")
    deps = [("game_core", "game_core"), ("tv_container", "tv_container")] + [(f"game_{g}", f"games/{g}") for g in packages]
    marks = {
        "__APP_ID__": app_id, "__DISPLAY_NAME__": name, "__PACKAGE__": package, "__VERSION__": version,
        "__DEPS__\n": "".join(ng._git_dep(n, p, ref) for n, p in deps) + "\n",
        "__OVERRIDES__\n": ng._git_dep("game_core", "game_core", ref) + "\n",
        "__ASSETS__\n": "  assets:\n    - assets/content/\n    - assets/content/packs/\n" if span else "",
    }
    for f in sorted(p for p in out.rglob("*") if p.is_file() and p.suffix not in (".png", ".webp")):
        text = f.read_text(encoding="utf-8")
        new = text
        for k, v in marks.items():
            new = new.replace(k, v)
        if new != text:
            f.write_text(new, encoding="utf-8")
    pkg = f"{app_id}_tv"
    (out / "lib" / "app.dart").write_text(app_dart(name, color, version, game_list, span, games_dir), encoding="utf-8")
    for g in packages:
        if ng.ARCADE.get(g, {}).get("host"):
            write_adapter(out, g, pkg)
    if span:
        sync_content(content, out / "assets" / "content", span)
    if local:
        (out / "pubspec_overrides.yaml").write_text(
            "dependency_overrides:\n" + "".join(f"  {n}:\n    path: {ng.REPO_ROOT / p}\n" for n, p in deps), encoding="utf-8")
    if shutil.which("dart"):
        subprocess.run(["dart", "format", "lib", "test"], cwd=out, capture_output=True, check=False)
    return out
