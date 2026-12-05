"""Build compact recipe and form tables from Epoch DBCs and a pinned WotLK reference."""
import argparse
from collections import defaultdict
from pathlib import Path
import re
from runpy import run_path

from mpyq import MPQArchive


ROOT = Path(__file__).resolve().parent
PROFESSIONS = {129, 164, 165, 171, 185, 186, 197, 202, 333, 755, 773}
FORM_FAMILIES = {3, 4, 5, 6, 7, 8, 9, 10, 11, 15}
SOURCE_REVISION = "4d9d1d4b5723e819c5c390f6ca1177283dbfb8e3"
SQL_FIELD = re.compile(r"'(?:[^'\\]|\\.)*'|[^,]+")


def read_sql(source, name, required):
    columns = []
    with (source / f"{name}.sql").open(encoding="utf-8-sig") as stream:
        for line in stream:
            if line.startswith("  " + chr(96)):
                columns.append(line.split(chr(96), 2)[1].lower())
            if line.startswith("INSERT INTO"):
                indices = [columns.index(column.lower()) for column in required]
                break
        for line in stream:
            if line.startswith("("):
                yield line, indices


def reference_sources(source, recipes, spells):
    trainers = defaultdict(set)
    for line, indices in read_sql(source, "trainer_spell", ("spellid", "reqskillline", "reqskillrank")):
        fields = line[1:].split(",")
        spell, skill, rank = [int(fields[i]) for i in indices]
        row = spells.get(spell)
        learned = [child for effect, child in zip(row[71:74], row[116:119]) if effect == 36] if row else []
        for candidate in [spell, *learned]:
            if candidate in recipes and (skill == recipes[candidate][0] or skill == 0):
                trainers[candidate].add(rank)

    plans = defaultdict(list)
    item_fields = ("entry", "class", "RequiredSkill", "RequiredSkillRank", "bonding",
                   *(f"spellid_{i}" for i in range(1, 6)))
    for line, indices in read_sql(source, "item_template", item_fields):
        if not re.match(r"\(\d+,9,", line):
            continue
        fields = SQL_FIELD.findall(line[1:])
        item, _, skill, rank, bind, *learned = [int(fields[i]) for i in indices]
        for spell in learned:
            if spell in recipes and (skill == 0 or recipes[spell][0] == skill):
                plans[item].append((spell, skill, rank, bind))

    vendor = {int(line.split(",", 2)[1]) for line, _ in read_sql(source, "npc_vendor", ("entry", "item"))}
    drops = set()
    for table in ("creature_loot_template", "reference_loot_template", "gameobject_loot_template"):
        for line, _ in read_sql(source, table, ("entry", "item")):
            item = int(line.split(",", 2)[1])
            if item in plans:
                drops.add(item)

    data = {}
    for spell, ranks in trainers.items():
        data[spell] = [1, 0, min(ranks)]
    for item, records in sorted(plans.items()):
        for spell, _, rank, bind in records:
            flags = (2 if item in vendor else 0) | (4 if item in drops else 0) | (8 if bind in (0, 2) else 0) | 16
            prior, old_item, old_rank = data.get(spell, (0, 0, rank))
            data[spell] = [prior | flags, old_item or item, min(old_rank, rank) if rank else old_rank]
    return data


def minimum_yields(spells, products):
    lines = ["-- Guaranteed base output per craft from Spell.dbc, excluding bonus procs.",
             "EpochModsStormscion.ProfessionMinimumCraftYield={"]
    for spell, product in sorted(products.items()):
        row = spells.get(spell)
        if not product or not row:
            continue
        effects = [(i, item) for i, item in enumerate(row[107:110])
                   if item and row[71 + i] in (24, 59, 157)]
        if len(effects) != 1 or effects[0][1] != product:
            continue
        index = effects[0][0]
        if row[77 + index]:  # No fixed base yield when scaled by player level.
            continue
        sides = signed(row[74 + index])
        base = signed(row[80 + index])
        count = max(1, base + (min(1, sides) if sides else 0))
        lines.append(f" [{spell}]={count},")
    return "\n".join(lines + ["}", ""])


def signed(value):
    return value if value < 2**31 else value - 2**32


def trivial_ranks(abilities, recipe_skills):
    ranks = defaultdict(list)
    for row in abilities:
        _, skill, spell = row[:3]
        if recipe_skills.get(spell) == skill:
            ranks[spell].append(row[10])
    lines = [
        "-- Gray skill-up thresholds from the installed Epoch SkillLineAbility.dbc.",
        "EpochModsStormscion.ProfessionTrivialRanks={",
    ]
    entries = [f"[{spell}]={max(values)}," for spell, values in sorted(ranks.items()) if all(values)]
    for start in range(0, len(entries), 10):
        lines.append(" " + "".join(entries[start:start + 10]))
    return "\n".join(lines + ["}", ""])


def export(data_path, reference):
    read = run_path(str(ROOT / "export-spell-ranks.py"))["read"]
    archive = MPQArchive(data_path / "patch-C.MPQ", listfile=False)
    rows, strings = read(archive, "Spell", 234)
    spells = {row[0]: row for row in rows}
    abilities, _ = read(archive, "SkillLineAbility", 14)
    abilities = list(abilities)
    skill_lines, names = read(archive, "SkillLine", 56)
    professions = {row[0]: names(row[3]) for row in skill_lines if row[0] in PROFESSIONS}
    recipes = {}
    for _, skill, spell, race, classes, _, _, rank, _, acquire_method, *_ in abilities:
        row = spells.get(spell)
        if skill not in professions or not row or not strings(row[136]):
            continue
        effects = row[71:74]
        output = next((item for effect, item in zip(effects, row[107:110]) if effect in (24, 59, 157) and item), 0)
        reagents = [(item, amount) for item, amount in zip(row[52:60], row[60:68]) if item and amount]
        if not reagents or not (output or set(effects) & {53, 54, 92, 156}) or rank > 300 or row[39] > 60:
            continue
        prior = recipes.get(spell)
        if not prior or rank < prior[1]:
            recipes[spell] = (skill, rank, output, reagents, race, classes, acquire_method)
    sources = reference_sources(reference, recipes, spells)
    items = {}
    for mpq in (data_path / "patch-C.MPQ", *sorted((data_path / "enUS").glob("patch*.MPQ"), reverse=True),
                *sorted(data_path.glob("patch*.MPQ"), reverse=True), data_path / "common.MPQ"):
        if not mpq.exists():
            continue
        src = MPQArchive(mpq, listfile=False)
        raw = src.read_file(r"DBFilesClient\Item.dbc")
        if not raw:
            continue
        rows, _ = read(src, "Item", 8)
        for row in rows:
            items.setdefault(row[0], row[1])
    lines = ["-- Epoch client recipe data. Acquisition flags are WotLK reference, not live Epoch observations.",
             f"-- Source: https://github.com/azerothcore/azerothcore-wotlk/tree/{SOURCE_REVISION}/data/sql/base/db_world",
             "-- Each row: spell, skill, rank, product, item class + 1 (0 = enchant), source flags, plan, race, class, reagent pairs.",
             "EpochModsStormscion.ProfessionRecipes={"]
    products = {}
    for skill in sorted(professions):
        lines.append(f" [{skill}]={{ -- {professions[skill]}")
        for spell, (owner, rank, output, reagents, race, classes, acquire_method) in sorted(recipes.items()):
            if owner != skill:
                continue
            flags, plan, reference_rank = sources.get(spell, (0, 0, 0))
            if rank <= 1:
                # Epoch uses a placeholder of 1 for many custom and
                # item-taught recipes. Only the auto-learn flag, an actual
                # trainer rank or a recipe item's requirement corroborates it.
                rank = reference_rank or (1 if acquire_method == 1 or flags & 1 else 0)
            if rank > 300 and spell < 100000:
                continue
            category = items.get(output, 15) + 1 if output else 0
            values = [spell, skill, rank, output, category, flags, plan, race, classes, *(n for pair in reagents for n in pair)]
            lines.append("  {" + ",".join(map(str, values)) + "},")
            products[spell] = output
        lines.append(" },")
    lines.extend(["}", ""])
    assert recipes[2149][:3] == (165, 1, 2302)
    assert len(recipes) > 900 and len(sources) > 650
    thresholds = trivial_ranks(abilities, {spell: recipes[spell][0] for spell in products})
    (ROOT / "epoch-mods-profession-data.lua").write_text(
        "\n".join(lines) + "\n" + minimum_yields(spells, products) + "\n" + thresholds, encoding="utf-8",
    )

    forms = ["-- Spell form masks from the installed Epoch Spell.dbc.", "EpochModsStormscion.AuraCooldownForms={"]
    for spell, row in sorted(spells.items()):
        if row[208] in FORM_FAMILIES and (row[12] or row[13] or row[14] or row[15]) and strings(row[136]):
            forms.append(f" [{spell}]={{{row[12]},{row[13]},{row[14]},{row[15]}}},")
    forms.extend(["}", ""])
    (ROOT / "cpa-aura-form-data.lua").write_text("\n".join(forms), encoding="utf-8")
    print(f"{len(recipes)} recipes, {len(sources)} acquisition references, {len(forms) - 4} form restrictions")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("client_data", type=Path)
    parser.add_argument("reference_sql", type=Path)
    args = parser.parse_args()
    export(args.client_data, args.reference_sql)
