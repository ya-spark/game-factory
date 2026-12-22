#!/usr/bin/env python3
"""Game qualification state (registry/qualification.yaml). Python 3 standard library only.

One entry per game and per question type it plays: constraint set (CS1..CS3), state, date, evidence.
Change it only with this script (it validates names and writes the date); do not hand-edit the yaml.

  qualification.py show [<game_id>] [--json]
  qualification.py set <game_id> <type|all> <state> [--set CS1] [--evidence TEXT] [--date YYYY-MM-DD]
                     [--title TEXT]            a new game: --title adds it (with a type and --set)
  qualification.py table [--update-doc FILE]   markdown table; with --update-doc it replaces the block between
                                               the markers <!-- qualification-table:start --> and <!-- ...:end -->
  qualification.py check                       validate the file (names, states, sets); exit 1 on a problem

States, weakest first: not_yet < testing < qualified. A game's overall state is the weakest over its types.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FILE = ROOT / "registry" / "qualification.yaml"
STATES = ["not_yet", "testing", "qualified"]
SETS = ["CS1", "CS2", "CS3"]
TYPES = ["multiple_choice", "series", "pairs", "match", "category", "number", "word", "fill_gaps"]
NONE = "none"  # a game with no question link
ID_RE = re.compile(r"^[a-z][a-z0-9_]*$")
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
MARK_START, MARK_END = "<!-- qualification-table:start -->", "<!-- qualification-table:end -->"
HEADER = """# Game qualification: the single source of which games are qualified for the question constraint sets
# (docs/FORMAT-CONSTRAINTS.md section 7 to 8). One entry per game and per question type it plays.
# Change it only with `python3 scripts/qualification.py set ...` (validates names, writes the date); do not hand-edit.
# state: not_yet (old rules) < testing (sets declared, being checked) < qualified (all checks passed, owner said yes).
# A game's overall state is the weakest state over its types. Type `none` = the game has no question link.
# Read by games-web/scripts/make_catalog.py (catalog.json `state`) and by the generated table in game-studio.
games:
"""
TYPE_RE = re.compile(r"^      (\w+): \{set: (\w+), state: (\w+), since: (\S+), evidence: (\".*\")\}\s*$")


class QualError(Exception):
    pass


def parse(text: str) -> dict:
    """{game_id: {"title": str, "types": {type: {set, state, since, evidence}}}} in file order."""
    games, cur = {}, None
    for n, raw in enumerate(text.splitlines(), 1):
        if not raw.strip() or raw.lstrip().startswith("#") or raw.strip() == "games:":
            continue
        m = re.match(r"^  (\w+):\s*$", raw)
        if m:
            cur = games[m.group(1)] = {"title": m.group(1), "types": {}}
            continue
        m = re.match(r"^    title: (\".*\")\s*$", raw)
        if m and cur is not None:
            cur["title"] = json.loads(m.group(1))
            continue
        if raw.strip() == "types:":
            continue
        m = TYPE_RE.match(raw)
        if m and cur is not None:
            cur["types"][m.group(1)] = {"set": m.group(2), "state": m.group(3), "since": m.group(4),
                                        "evidence": json.loads(m.group(5))}
            continue
        raise QualError(f"line {n}: cannot read {raw.strip()!r}")
    return games


def dump(games: dict) -> str:
    out = [HEADER.rstrip("\n")]
    for gid, g in games.items():
        out.append(f"  {gid}:\n    title: {json.dumps(g['title'])}\n    types:")
        for ty, t in g["types"].items():
            out.append(f"      {ty}: {{set: {t['set']}, state: {t['state']}, since: {t['since']}, "
                       f"evidence: {json.dumps(t['evidence'])}}}")
    return "\n".join(out) + "\n"


def load(path: Path = FILE) -> dict:
    if not path.exists():
        raise QualError(f"{path} not found")
    return parse(path.read_text())


def problems(games: dict) -> list[str]:
    bad = []
    for gid, g in games.items():
        if not ID_RE.match(gid):
            bad.append(f"{gid}: invalid game id (snake_case expected)")
        if not g["types"]:
            bad.append(f"{gid}: no types")
        for ty, t in g["types"].items():
            if ty != NONE and ty not in TYPES:
                bad.append(f"{gid}/{ty}: unknown type (one of {', '.join(TYPES)}, {NONE})")
            if ty == NONE and t["set"] != NONE:
                bad.append(f"{gid}/{ty}: a game with no question link has set 'none'")
            if ty != NONE and t["set"] not in SETS:
                bad.append(f"{gid}/{ty}: unknown set {t['set']!r} (one of {', '.join(SETS)})")
            if t["state"] not in STATES:
                bad.append(f"{gid}/{ty}: unknown state {t['state']!r} (one of {', '.join(STATES)})")
            if not DATE_RE.match(t["since"]):
                bad.append(f"{gid}/{ty}: bad date {t['since']!r}")
    return bad


def overall(game: dict) -> str:
    """The weakest state over the game's types."""
    return min((t["state"] for t in game["types"].values()), key=STATES.index, default="not_yet")


def set_state(games: dict, game_id: str, type_: str, state: str, set_: str | None = None,
              evidence: str | None = None, today: str | None = None, title: str | None = None) -> list[str]:
    """Change one type (or `all` types) of a game; returns the types changed. Raises QualError on a bad name.
    A game not in the file yet is added when [title] is given (with a known type and a set)."""
    if game_id not in games and title is not None:
        if not ID_RE.match(game_id):
            raise QualError(f"invalid game id {game_id!r} (snake_case expected)")
        if not title.strip() or '"' in title or "\\" in title:
            raise QualError("a title is plain text without quotes or backslashes")
        if type_ not in TYPES or set_ is None:
            raise QualError("a new game needs a known type and --set")
        games[game_id] = {"title": title.strip(), "types": {}}
    if game_id not in games:
        raise QualError(f"unknown game {game_id!r} (known: {', '.join(games)}; a new game needs --title)")
    if state not in STATES:
        raise QualError(f"unknown state {state!r} (one of {', '.join(STATES)})")
    if set_ is not None and set_ not in SETS:
        raise QualError(f"unknown set {set_!r} (one of {', '.join(SETS)})")
    g = games[game_id]
    if type_ == "all":
        names = list(g["types"])
    elif type_ in g["types"]:
        names = [type_]
    elif type_ in TYPES and set_ is not None:
        names = [type_]  # a new type for this game needs its set
        g["types"][type_] = {"set": set_, "state": "not_yet", "since": today or date.today().isoformat(), "evidence": ""}
    else:
        raise QualError(f"game {game_id!r} has no type {type_!r} (has: {', '.join(g['types'])}; "
                        f"to add a type pass a known type and --set)")
    for n in names:
        t = g["types"][n]
        if n == NONE and state != "not_yet":
            raise QualError(f"{game_id} has no question link: it stays not_yet until a question type is added")
        if set_ is not None and n != NONE:
            t["set"] = set_
        t["state"] = state
        t["since"] = today or date.today().isoformat()
        if evidence is not None:
            t["evidence"] = evidence
    return names


def _label(ty: str) -> str:
    return ty.replace("_", " ")


def table(games: dict) -> str:
    """Markdown table: one row per game with questions; the games without a question link share one row."""
    lines = ["| Game | Types (set) | State | Note |", "|---|---|---|---|"]
    none_titles, none_state, none_note = [], "not_yet", ""
    for gid, g in games.items():
        if list(g["types"]) == [NONE]:
            none_titles.append(g["title"])
            none_state = min(none_state, overall(g), key=STATES.index)
            none_note = "no question type; qualification applies if a question link is added"
            continue
        types = ", ".join(f"{_label(ty)} ({t['set']})" for ty, t in g["types"].items())
        notes = sorted({t["evidence"] for t in g["types"].values() if t["evidence"]} - {"not declared or not measured"})
        lines.append(f"| {g['title']} | {types} | {overall(g)} | {'; '.join(notes)} |")
    if none_titles:
        lines.append(f"| {', '.join(none_titles)} | no question link | {none_state} | {none_note} |")
    return "\n".join(lines) + "\n"


def update_doc(path: Path, games: dict) -> None:
    text = path.read_text()
    block = f"{MARK_START}\n{table(games)}{MARK_END}"
    if MARK_START in text and MARK_END in text:
        text = re.sub(re.escape(MARK_START) + r".*?" + re.escape(MARK_END), lambda _: block, text, flags=re.S)
    else:
        # first run: replace the first markdown table that starts with "| Game |"
        m = re.search(r"^\| Game \|.*?(?=\n\n|\Z)", text, flags=re.S | re.M)
        if not m:
            raise QualError(f"{path}: no table starting with '| Game |' and no markers")
        text = text[:m.start()] + block + text[m.end():]
    path.write_text(text)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--file", default=str(FILE), help="the yaml (default registry/qualification.yaml)")
    sub = ap.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("show"); s.add_argument("game", nargs="?"); s.add_argument("--json", action="store_true")
    s = sub.add_parser("set")
    s.add_argument("game"); s.add_argument("type"); s.add_argument("state")
    s.add_argument("--set"); s.add_argument("--evidence"); s.add_argument("--date"); s.add_argument("--title")
    s = sub.add_parser("table"); s.add_argument("--update-doc")
    sub.add_parser("check")
    a = ap.parse_args(argv)
    path = Path(a.file)
    try:
        games = load(path)
        if a.cmd == "show":
            if a.game and a.game not in games:
                raise QualError(f"unknown game {a.game!r}")
            pick = {a.game: games[a.game]} if a.game else games
            if a.json:
                print(json.dumps({k: {**v, "state": overall(v)} for k, v in pick.items()}, indent=1))
            else:
                for gid, g in pick.items():
                    print(f"{gid}: {overall(g)}")
                    for ty, t in g["types"].items():
                        print(f"  {ty} {t['set']} {t['state']} since {t['since']}  {t['evidence']}")
        elif a.cmd == "set":
            if a.date and not DATE_RE.match(a.date):
                raise QualError(f"bad date {a.date!r} (YYYY-MM-DD)")
            names = set_state(games, a.game, a.type, a.state, a.set, a.evidence, a.date, a.title)
            bad = problems(games)
            if bad:
                raise QualError("; ".join(bad))
            path.write_text(dump(games))
            print(f"{a.game}: {', '.join(names)} -> {a.state} (game is now {overall(games[a.game])})")
        elif a.cmd == "table":
            if a.update_doc:
                update_doc(Path(a.update_doc), games)
                print(f"updated {a.update_doc}")
            else:
                print(table(games), end="")
        elif a.cmd == "check":
            bad = problems(games)
            for b in bad:
                print(b, file=sys.stderr)
            if bad:
                return 1
            print(f"ok: {len(games)} games")
        return 0
    except QualError as e:
        print(f"error: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
