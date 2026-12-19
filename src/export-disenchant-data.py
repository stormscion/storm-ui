"""Generate a local Wrath reference addon from the pinned AzerothCore SQL dumps."""

import argparse
from collections import defaultdict
from decimal import Decimal
import hashlib
import json
from pathlib import Path
import re


REVISION = "4d9d1d4b5723e819c5c390f6ca1177283dbfb8e3"
SOURCE = f"https://github.com/azerothcore/azerothcore-wotlk/tree/{REVISION}"
SQL_DIR = Path("data/sql/base/db_world")
CHECKSUMS = {
    Path("LICENSE"): "f9c375a1be4a41f7b70301dd83c91cb89e41567478859b77eef375a52d782505",
    SQL_DIR / "item_template.sql": "bd4859be01946ca1521f7896f558f665e1e1d98890757a3df30e717b62768cc6",
    SQL_DIR / "disenchant_loot_template.sql": "241a5b646cfbf42c2a657eacaaf4c4f896a38c28d1d7c6e8be6853bc29ea4931",
    SQL_DIR / "conditions.sql": "1a40806e454211118e0b459e09eb70e0e09807987ead6b321bbd371b93ffeb7d",
}
ADDON = "StormUIDisenchantDataWrath"
COLUMN = re.compile(r"^  `([^`]+)`")
FIELD = re.compile(r"'(?:[^'\\]|\\.)*'|[^,]+")
LUA_CONTROL = re.compile(r'[\x00-\x1f\x7f"\\]')
HUNDRED = Decimal(100)
WRATH_BUILDS = {"9767", "10314", "10505", "11159", "11723", "12340"}


def sql_rows(source, table, columns):
    """Read selected columns of the pinned mysqldump layout."""
    header = []
    with (source / SQL_DIR / f"{table}.sql").open(encoding="utf-8-sig") as stream:
        for line in stream:
            if match := COLUMN.match(line):
                header.append(match[1].lower())
            if line.startswith("INSERT INTO"):
                break
        indices = [header.index(column.lower()) for column in columns.split()]
        for line in stream:
            if line.startswith("("):
                fields = FIELD.findall(line[1:].rstrip().rstrip(",;")[:-1])
                if len(fields) != len(header):
                    raise ValueError(f"{table}: unexpected SQL row layout near {fields[0]}")
                yield tuple(fields[index] for index in indices)


def lua_string(value):
    escapes = {'"': '\\"', "\\": "\\\\"}
    return '"' + LUA_CONTROL.sub(lambda match: escapes.get(match[0], f"\\{ord(match[0]):03}"), value) + '"'


def outcome_tables(source):
    # Source type 2 associates a condition with a disenchant loot template.
    unsupported = {
        int(entry) for kind, entry in sql_rows(source, "conditions", "SourceTypeOrReferenceId SourceGroup")
        if int(kind) == 2
    }
    grouped = defaultdict(lambda: defaultdict(list))
    columns = "Entry Item Reference Chance QuestRequired LootMode GroupId MinCount MaxCount"
    for entry, item, ref, chance, quest, mode, group, low, high in sql_rows(
        source, "disenchant_loot_template", columns
    ):
        entry, item, group, low, high = map(int, (entry, item, group, low, high))
        chance = Decimal(chance)
        if int(ref) or int(quest) or int(mode) != 1 or not (0 <= chance <= 100 and 0 < low <= high):
            unsupported.add(entry)
        elif group == 0 and chance == 0:
            unsupported.add(entry)
        else:
            grouped[entry][group].append((item, chance, low, high))

    tables = {}
    for entry, groups in grouped.items():
        if entry in unsupported:
            continue
        outcomes, no_drop = [], Decimal(1)
        for group, rows in sorted(groups.items()):
            if group == 0:
                for item, chance, low, high in rows:
                    outcomes.append((item, chance / HUNDRED, low, high, group))
                    no_drop *= 1 - chance / HUNDRED
                continue
            remaining = HUNDRED - sum(chance for _, chance, _, _ in rows)
            if remaining < 0:
                # An overfull group depends on the server's row order.
                unsupported.add(entry)
                break
            equal_rows = sum(chance == 0 for _, chance, _, _ in rows)
            share = remaining / equal_rows if equal_rows else Decimal(0)
            for item, chance, low, high in rows:
                effective = chance or share
                if effective:
                    outcomes.append((item, effective / HUNDRED, low, high, group))
            no_drop *= 0 if equal_rows else remaining / HUNDRED
        if entry not in unsupported and outcomes:
            tables[entry] = no_drop, sorted(outcomes, key=lambda row: (-row[1], row[0]))
    return tables, unsupported


def item_profiles(source, materials):
    columns = "entry class Quality ItemLevel DisenchantID RequiredDisenchantSkill bonding VerifiedBuild name"
    items, profiles, names = {}, {}, {}
    for entry, kind, quality, level, template, skill, binding, build, name in sql_rows(
        source, "item_template", columns
    ):
        entry, kind, quality, level, template, skill, binding = map(
            int, (entry, kind, quality, level, template, skill, binding)
        )
        if entry in materials:
            names[entry] = re.sub(r"\\(.)", r"\1", name[1:-1])
        if kind not in (2, 4):
            continue
        if quality not in (2, 3, 4) or skill == -1 or not template:
            template, skill = 0, 0
        profile = kind, quality, level, template, skill, binding, int(build in WRATH_BUILDS)
        items[entry] = profiles.setdefault(profile, len(profiles) + 1)
    return items, profiles, names


def write_addon(source, destination):
    for relative, expected in CHECKSUMS.items():
        # A Windows checkout can convert text files to CRLF.
        raw = (source / relative).read_bytes().replace(b"\r\n", b"\n")
        if hashlib.sha256(raw).hexdigest() != expected:
            raise ValueError(f"{relative} does not match the pinned revision {REVISION}")

    tables, unsupported = outcome_tables(source)
    material_ids = {row[0] for _, rows in tables.values() for row in rows}
    items, profiles, names = item_profiles(source, material_ids)
    if names.keys() != material_ids:
        raise ValueError("A disenchant material has no matching item template")
    addon = destination / ADDON
    addon.mkdir(parents=True, exist_ok=True)
    (addon / f"{ADDON}.toc").write_text(
        "## Interface: 30300\n## Title: Storm UI Disenchant Data (Wrath)\n"
        "## Notes: Local 3.3.5 reference generated from AzerothCore.\n"
        "## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\nData.lua\n",
        encoding="utf-8",
    )
    (addon / "LICENSE.txt").write_bytes((source / "LICENSE").read_bytes())
    (addon / "SOURCE.json").write_text(json.dumps({
        "source": SOURCE,
        "revision": REVISION,
        "sha256": {path.as_posix(): digest for path, digest in CHECKSUMS.items()},
        "unsupportedLootTemplates": sorted(unsupported),
        "assumptions": "Base world snapshot, default rates and unconditional loot.",
    }, indent=2) + "\n", encoding="utf-8")

    lines = [
        "-- Local Wrath reference generated by export-disenchant-data.py.",
        "-- See SOURCE.json and LICENSE.txt beside this file.",
        "EpochModsStormscion.DisenchantDataWrath={",
        f" provenance={lua_string(SOURCE)},",
        " names={",
    ]
    lines.extend(f"  [{item}]={lua_string(name)}," for item, name in sorted(names.items()))
    lines.extend((" },", " templates={"))
    for entry, (no_drop, outcomes) in sorted(tables.items()):
        rows = "".join("{" + ",".join(map(str, row)) + "}," for row in outcomes)
        lines.append(f"  [{entry}]={{noDrop={no_drop},{rows}}},")
    lines.extend((" },", " profiles={"))
    lines.extend("  {" + ",".join(map(str, row)) + "}," for row in profiles)
    lines.extend((" },", " items={"))
    entries = [f"[{item}]={profile}," for item, profile in sorted(items.items())]
    lines.extend("  " + "".join(entries[i:i + 8]) for i in range(0, len(entries), 8))
    lines.extend((" },", "}", ""))
    (addon / "Data.lua").write_text("\n".join(lines), encoding="utf-8")
    print(f"{addon}: {len(items)} items, {len(tables)} outcome templates, {len(unsupported)} unsupported templates.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help=f"Local AzerothCore snapshot at {REVISION}")
    parser.add_argument("destination", type=Path, help=f"Parent directory for the generated {ADDON} folder")
    args = parser.parse_args()
    try:
        write_addon(args.source, args.destination)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")
