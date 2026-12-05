"""Build standalone dungeon loot packs from pinned GPLv2 AtlasLoot 3.3.5 data."""

import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
import runpy
import subprocess

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parent
SOURCES = {
    "Wrath": ("https://github.com/endless-addons/AtlasLoot", "f8fe26a095121a87a1aca8a97750d0daf8411d52"),
    "Epoch": ("https://github.com/reneas/AtlasLootProjectEpoch", "7b9281777cebb042f1c9e0832fcfdc82b1ca9f6b"),
}

# Title | WorldMapArea IDs | native map tokens | Atlas layouts. A * prefix entry
# selects the encounter tables in original source order where Atlas lacks a layout.
CLASSIC = """
Blackfathom Deeps|688|BlackfathomDeeps|BlackfathomDeeps
Blackrock Depths|704|BlackrockDepths|BlackrockDepths
Blackrock Spire|721|BlackrockSpire|BlackrockSpireLower BlackrockSpireUpper
Blackwing Lair|755|BlackwingLair|BlackwingLair *BWL
Dire Maul|699|DireMaul|DireMaulNorth DireMaulWest DireMaulEast
Gnomeregan|691|Gnomeregan|Gnomeregan
Maraudon|750|Maraudon|Maraudon
Molten Core|696|MoltenCore|MoltenCore *MC
Onyxia's Lair|718|OnyxiasLair|OnyxiasLair *Onyxia
Ragefire Chasm|680|Ragefire|RagefireChasm
Razorfen Downs|760|RazorfenDowns|RazorfenDowns
Razorfen Kraul|761|RazorfenKraul|RazorfenKraul
Ruins of Ahn'Qiraj|717|RuinsofAhnQiraj|TheRuinsofAhnQiraj *AQ20
Scarlet Monastery|762|ScarletMonastery|SMGraveyard SMLibrary SMArmory SMCathedral
Scholomance|763|Scholomance|Scholomance
Shadowfang Keep|764|ShadowfangKeep|ShadowfangKeep
Stormwind Stockade|690|TheStockade|TheStockade
Stratholme|765|Stratholme|Stratholme
Sunken Temple|687|TheTempleOfAtalHakkar|TheSunkenTemple
Temple of Ahn'Qiraj|766|AhnQiraj|TheTempleofAhnQiraj *AQ40
The Deadmines|756,9003|TheDeadmines|TheDeadmines
Uldaman|692|Uldaman|Uldaman
Wailing Caverns|749,9002|WailingCaverns|WailingCaverns
Zul'Farrak|686|ZulFarrak|ZulFarrak
Zul'Gurub|697|ZulGurub|ZulGurub *ZG
"""
NORTHREND = """
Ahn'kahet: The Old Kingdom|522|Ahnkahet|AhnKahet
Azjol-Nerub|533|AzjolNerub|AzjolNerub
Drak'Tharon Keep|534|DrakTharonKeep|DrakTharonKeep
Gundrak|530|Gundrak|Gundrak
Halls of Lightning|525|HallsofLightning|UlduarHallsofLightning
Halls of Reflection|603|HallsofReflection|FHHallsOfReflection
Halls of Stone|526|Ulduar77|UlduarHallsofStone
Icecrown Citadel|604|IcecrownCitadel|IcecrownCitadelA IcecrownCitadelB IcecrownCitadelC
Naxxramas|535|Naxxramas|Naxxramas
Pit of Saron|602|PitofSaron|FHPitOfSaron
The Culling of Stratholme|521|CoTStratholme|CoTOldStratholme
The Eye of Eternity|527|TheEyeofEternity|TheEyeOfEternity
The Forge of Souls|601|TheForgeofSouls|FHTheForgeOfSouls
The Nexus|520|TheNexus|TheNexus
The Obsidian Sanctum|531|TheObsidianSanctum|ObsidianSanctum
The Oculus|528|Nexus80|TheOculus
The Ruby Sanctum|609|TheRubySanctum|RubySanctum
Trial of the Champion|542||TrialOfTheChampion
Trial of the Crusader|543||TrialOfTheCrusader
Ulduar|529|Ulduar|UlduarA UlduarB UlduarC UlduarD UlduarE
Utgarde Keep|523|UtgardeKeep|UtgardeKeep
Utgarde Pinnacle|524|UtgardePinnacle|UtgardePinnacle
Vault of Archavon|532|VaultofArchavon|VaultOfArchavon
Violet Hold|536|VioletHold|VioletHold
"""
OUTLAND = """
Auchenai Crypts|||AuchAuchenaiCrypts
Mana-Tombs|||AuchManaTombs
Sethekk Halls|||AuchSethekkHalls
Shadow Labyrinth|||AuchShadowLabyrinth
Black Temple|||BlackTempleStart BlackTempleBasement BlackTempleTop
Serpentshrine Cavern|||CFRSerpentshrineCavern
The Slave Pens|||CFRTheSlavePens
The Steamvault|||CFRTheSteamvault
The Underbog|||CFRTheUnderbog
The Black Morass|||CoTBlackMorass
Hyjal Summit|||CoTHyjal
Old Hillsbrad Foothills|||CoTOldHillsbrad
Gruul's Lair|||GruulsLair
The Blood Furnace|||HCBloodFurnace
Hellfire Ramparts|||HCHellfireRamparts
Magtheridon's Lair|||HCMagtheridonsLair
The Shattered Halls|||HCTheShatteredHalls
Karazhan|||KarazhanStart KarazhanEnd
Magisters' Terrace|||MagistersTerrace
Sunwell Plateau|||SunwellPlateau
The Arcatraz|||TempestKeepArcatraz
The Botanica|||TempestKeepBotanica
The Mechanar|||TempestKeepMechanar
Tempest Keep|||TempestKeepTheEye
Zul'Aman|||ZulAman
"""
EPOCH = """
Glittermurk Mines|9000|GlittermurkMines|GlittermurkMines *Glittermurk
Tol Barad|9001|BaradinHold|BaradinHold
"""
WINGS = {
    "SMGraveyard": "Graveyard", "SMLibrary": "Library", "SMArmory": "Armory", "SMCathedral": "Cathedral",
    "DireMaulNorth": "Gordok Commons", "DireMaulWest": "Capital Gardens", "DireMaulEast": "Warpwood Quarter",
    "BlackrockSpireLower": "Lower Blackrock Spire", "BlackrockSpireUpper": "Upper Blackrock Spire",
    "IcecrownCitadelA": "Lower Spire", "IcecrownCitadelB": "Upper Spire", "IcecrownCitadelC": "The Frozen Throne",
}
ALIASES = {"deadmines": "thedeadmines", "stockade": "stormwindstockade", "thestockade": "stormwindstockade",
           "stormwindstockades": "stormwindstockade", "templeofatalhakkar": "sunkentemple",
           "ahnqirajtemple": "templeofahnqiraj", "mounthyjal": "hyjalsummit", "theblacktemple": "blacktemple"}
SKIP = {"WrathKeys", "OldKeys", "PVPRewards", "AshenVerdict", "ScaleSands", "T0SET", "T1SET", "T2SET",
        "T4T5T6SET", "T7T8SET", "T8SET", "T9SET", "T10SET"}
DIFFICULTY = {"#j1#": "N", "#j3#": "H", "#j27#": "H", "#j47#": "H",
              "#j37#": "R", "#j38#": "L", "#j46#": "X", "#j53#": "X"}
DATA_FILES = {"Epoch": ["AtlasLoot_OriginalWoW/originalwow.lua", "AtlasLoot_OriginalWoW/raids.lua"],
              "Wrath": ["AtlasLoot_OriginalWoW/originalwow.lua", "AtlasLoot_BurningCrusade/burningcrusade.lua",
                        "AtlasLoot_WrathoftheLichKing/wrathofthelichking.lua"]}


def clean(text):
    return re.sub(r"[\x00-\x1f|]", " ", str(text or "")).replace("Dak\ufffdmal", "Dak'mal").strip()


def label(text):
    return clean(re.sub(r"=[a-z]+\d*=", "", str(text or "")))


def index_key(text):
    return re.sub(r"[^a-z0-9]", "", text.lower())


def lua_string(text):
    return json.dumps(text, ensure_ascii=False).replace("\u007f", "")


def read_text(path):
    data = path.read_bytes()
    try:
        return data.decode("utf-8-sig")
    except UnicodeDecodeError:
        return data.decode("cp1252", errors="replace")


def upstream(path, provider):
    url, commit = SOURCES[provider]
    actual = subprocess.check_output(["git", "-C", str(path), "rev-parse", "HEAD"], text=True).strip()
    if actual != commit:
        raise ValueError(f"{provider} input needs {commit}, got {actual}")
    lua = LuaRuntime()
    run = lua.eval(r"""function()
        local labels = setmetatable({}, {__index = function(_,key) return key end})
        local names, data, order = {}, {}, {}
        setmetatable(data, {__newindex = function(t,key,value)
            order[#order+1] = key
            rawset(t,key,value)
        end})
        local env = {
            AtlasLoot_Data = data, AtlasLoot_TableNames = names,
            AtlasLoot_GetLocaleLibBabble = function() return labels end,
            LibStub = function() return {GetLocale = function() return labels end} end,
            LOCALIZED_CLASS_NAMES_MALE = labels,
            GetLocale = function() return 'enUS' end,
            GetSpellInfo = function(id) return 'Spell '..id, '' end,
            select = select, ipairs = ipairs, pairs = pairs, type = type, tostring = tostring,
            string = {format = string.format, gsub = string.gsub}, format = string.format,
            tonumber = tonumber, strsub = string.sub,
        }
        return function(text,name)
            local chunk = assert(loadstring(text, '@'..name))
            setfenv(chunk, env)
            chunk()
            return data, names, order, env.AtlasLootNewBossButtons, env.AtlasLootBossButtons
        end
    end""")()
    consumed = DATA_FILES[provider] + ["AtlasLoot/TableRegister/loottables.en.lua", "AtlasLoot/AtlasLayout/instances.en.lua"]
    for filename in consumed:
        data, titles, order, beta, old = run(read_text(path / filename), filename)
    keys = list(order.values())
    tables = {key: [[data[key][i][column] for column in range(1, 8)] for i in range(1, len(data[key]) + 1)]
              for key in keys}
    names = {k: label(v[1]) for k, v in titles.items()}
    layouts = {k: [v[i] for i in range(1, len(v) + 1)] for source in (old, beta) for k, v in source.items()}
    return tables, names, layouts, {"url": url, "commit": commit,
        "files": {name: hashlib.sha256((path / name).read_bytes()).hexdigest() for name in consumed}}


def item_metadata(client, provider):
    maps = runpy.run_path(str(ROOT / "build-quest-data.py"))["Maps"](client, custom=provider == "Epoch")
    rows, _ = maps.dbc("Item")
    displays, string_table = maps.dbc("ItemDisplayInfo")
    icons = {row[0]: maps.string(string_table, row[5]) for row in displays}
    return {row[0]: (row[1], row[2], row[6], icons.get(row[5], "")) for row in rows}, dict(maps.dbc_hashes)


def bracket(text, field):
    match = re.search(fr"#{field}(\d+)#", text)
    return int(match[1]) if match else 0


def category(description, metadata, name):
    item_class, sub, inventory, _ = metadata
    slot, material, weapon = (bracket(description, s) for s in ("s", "a", "w"))
    if "#m3#" in description or item_class == 12:
        return 5, 0
    if inventory == 14 or weapon == 8:
        return 2, 520
    if inventory in (2, 11, 12, 16, 23, 28) or slot in (2, 13, 14, 4, 15, 16):
        return 3, {2: 1, 11: 2, 12: 3, 16: 4, 23: 5, 28: 6}.get(inventory,
                                      {2: 1, 13: 2, 14: 3, 4: 4, 15: 5, 16: 6}.get(slot, 7))
    if item_class == 2 or weapon:
        return 1, (sub if item_class == 2 else weapon) * 10 + bracket(description, "h")
    if material or item_class == 4 and inventory > 0:
        return 2, (material or sub or 5) * 100 + (slot or inventory)
    recipe = item_class == 9 or name.startswith(("Pattern:", "Plans:", "Recipe:", "Formula:", "Schematic:", "Design:"))
    return 4, sub if recipe else 100 + (item_class if item_class >= 0 else 90)


INVENTORY_TAGS = {
    1: "head helm", 2: "neck necklace", 3: "shoulder shoulders", 4: "shirt",
    5: "chest", 6: "waist belt", 7: "legs", 8: "feet boots", 9: "wrist bracers",
    10: "hands gloves", 11: "finger ring", 12: "trinket", 13: "one-hand 1h",
    14: "shield off-hand", 15: "ranged", 16: "back cloak cape", 17: "two-hand 2h",
    18: "bag", 19: "tabard", 20: "chest robe", 21: "main-hand", 22: "off-hand",
    23: "held in off-hand", 24: "ammo", 25: "thrown ranged", 26: "ranged",
    27: "quiver", 28: "relic",
}
ATLAS_SLOTS = (0, 1, 2, 3, 16, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 23, 28)
ATLAS_HANDS = ("", "one-hand 1h", "two-hand 2h", "main-hand", "off-hand")
ATLAS_WEAPONS = ("", "axe", "bow", "crossbow", "dagger", "gun", "mace", "polearm", "shield",
                 "staff", "sword", "thrown", "wand", "fist weapon", "idol", "totem", "libram",
                 "arrow", "bullet", "quiver", "ammo pouch", "sigil")
ATLAS_EXTRAS = ("", "bag", "potion", "food", "drink", "bandage", "trade goods", "gem", "reagent",
                "key", "book", "scope", "mount", "pet", "banner", "token")
WEAPON_SUBCLASSES = {0: "axe", 1: "axe", 2: "bow", 3: "gun", 4: "mace", 5: "mace", 6: "polearm",
                     7: "sword", 8: "sword", 10: "staff", 13: "fist weapon", 15: "dagger",
                     16: "thrown", 18: "crossbow", 19: "wand", 20: "fishing pole"}
ARMOR_SUBCLASSES = ("", "cloth", "leather", "mail", "plate", "", "shield", "libram", "idol", "totem", "sigil")
ITEM_CLASSES = {0: "consumable", 1: "bag", 3: "gem", 5: "reagent", 6: "ammo", 7: "trade goods",
                9: "recipe", 11: "quiver", 12: "quest item", 13: "key", 16: "glyph"}
RECIPE_PROFESSIONS = ("book", "leatherworking", "tailoring", "engineering", "blacksmithing", "cooking",
                      "alchemy", "first aid", "enchanting", "fishing", "jewelcrafting")


def tag(labels, index):
    return labels[index] if 0 <= index < len(labels) else ""


def search_tags(description, metadata, name):
    item_class, subclass, inventory, _ = metadata
    part = INVENTORY_TAGS.get(inventory) or INVENTORY_TAGS.get(tag(ATLAS_SLOTS, bracket(description, "s")), "")
    material = tag(ARMOR_SUBCLASSES, bracket(description, "a"))
    weapon = tag(ATLAS_WEAPONS, bracket(description, "w"))
    if item_class == 4:
        material = material or tag(ARMOR_SUBCLASSES, subclass)
    if item_class == 2:
        weapon = weapon or WEAPON_SUBCLASSES.get(subclass, "")
    recipe = name.startswith(("Pattern:", "Plans:", "Recipe:", "Formula:", "Schematic:", "Design:"))
    profession = tag(RECIPE_PROFESSIONS, subclass) if item_class == 9 else ""
    return " ".join(dict.fromkeys(word for source in (
        part, material, weapon, tag(ATLAS_HANDS, bracket(description, "h")),
        tag(ATLAS_EXTRAS, bracket(description, "e")), ITEM_CLASSES.get(item_class, ""),
        "recipe" if recipe else "", profession,
    ) for word in source.split()))


def family(key):
    suffix = re.search(r"_([AH])$", key)
    faction = suffix[1] if suffix else ""
    if faction:
        key = key[:-2]
    # Explicit suffixes may appear in either order. Only strip known modes.
    size = 0
    mode = ""
    while True:
        tail = re.search(r"(?i)(10man|25man|heroic|hardmode|hard)$", key)
        if not tail:
            break
        value = tail[1].lower()
        key = key[:tail.start()]
        if value.endswith("man"):
            size = int(value[:2])
        else:
            mode = "H" if value == "heroic" else "X"
    return key, size, mode, faction


def initial_variant(size, mode, raid):
    if raid or size:
        return ({25: "L"}.get(size, "R") + mode)
    return mode or "N"


def variant_for_header(header, initial):
    mode = DIFFICULTY.get(header)
    if not mode:
        return None
    if mode == "X" and initial[0] in "RL":
        return initial[0] + "X"
    return mode


def parse_table(key, rows, title, metadata, raid):
    _, size, mode, faction = family(key)
    initial = initial_variant(size, mode, raid)
    variants = [initial, initial]
    headings = [title, title]
    for row in rows:
        slot, item, texture, text, description = row[:5]
        description = str(description or "")
        name = label(text)
        if not isinstance(slot, (int, float)):
            continue
        col = min(1, max(0, (slot-1)//15))
        if item == 0:
            variant = variant_for_header(name, initial)
            if variant:
                variants[col] = variant
                continue
            if name and not name.startswith("#") and not re.match(r"^(?:Boss|Item) Loot$", name):
                # Multi-boss tables list named headers above each group of drops.
                headings[col], variants[col] = name, initial
            continue
        if not isinstance(item, (int, float)) or item < 1:
            continue
        item = int(item)
        if item == 99999:
            if "#m3#" not in description or not name or name.startswith("#"):
                continue
            item = 0
        if not name:
            continue
        fallback = metadata.get(item, (-1, 0, 0, ""))
        cat, sort = category(description, fallback, name)
        quality = re.search(r"=q([0-5])=", str(text or ""))
        icon = clean(texture or fallback[3]) or ("INV_Misc_Note_01" if cat == 5 else "INV_Misc_QuestionMark")
        # Rate is AtlasLoot's seventh column; blanks and editorial labels are unreported.
        rate = re.fullmatch(r"\s*(<?\s*\d+(?:\.\d+)?)%\s*", str(row[6])) if len(row) > 6 else None
        chance = re.sub(r"\s+", "", rate[1]) if rate else ""
        if chance and float(chance.lstrip("<")) > 100:
            chance = ""
        tags = search_tags(description, fallback, name)
        yield headings[col], variants[col], faction, item, int(quality[1]) if quality else 1, cat, sort, name, icon, chance, tags


def layout_keys(names, layouts, tables):
    result = []
    for name in names:
        keys = layouts.get(name)
        if name.startswith("*"):
            keys = [key for key in tables if key.startswith(name[1:])]
        for key in keys or ():
            if key and key in tables and key not in SKIP and not key.startswith(("LunarFestival", "Brewfest", "Hallow", "WinterVeil", "T0SET")):
                result.append((name, family(key)[0]))
    return result


def assemble(provider, tables, titles, layouts, metadata):
    packed, directory, areas, tokens = {}, {}, {}, {}
    families = defaultdict(list)
    for table in tables:
        families[family(table)[0]].append(table)
    catalog = CLASSIC + (EPOCH if provider == "Epoch" else OUTLAND + NORTHREND)
    for line in catalog.strip().splitlines():
        if not line.strip():
            continue
        title, ids, map_tokens, names = line.split("|")
        key = index_key(title)
        encounters = defaultdict(list)
        seen = set()
        had_raid_modes = provider == "Wrath" and title in {
            "Icecrown Citadel", "Naxxramas", "The Eye of Eternity", "The Obsidian Sanctum", "The Ruby Sanctum",
            "Trial of the Crusader", "Ulduar", "Vault of Archavon", "Onyxia's Lair"}
        for layout, base in dict.fromkeys(layout_keys(names.split(), layouts, tables)):
            if base in seen:
                continue
            seen.add(base)
            for source_key in sorted(families[base], key=lambda v: (v != base, v)):
                title_guess = "Herod" if base == "SMHerod" else titles.get(base) or titles.get(source_key) or "Other drops"
                title_guess = re.sub(r"\s+\((?:Heroic|Normal|10 Man|25 Man)\)$", "", title_guess, flags=re.I)
                for boss, variant, faction, item, quality, cat, sort, name, icon, chance, tags in parse_table(
                        source_key, tables[source_key], title_guess, metadata, had_raid_modes):
                    if "#" in boss:
                        boss = title_guess
                    encounters[(boss, WINGS.get(layout, ""))].append((variant, faction, item, quality, cat, sort, name, icon, chance, tags))
        if not encounters:
            print(f"{provider} coverage unavailable: {title}")
        records = []
        for (boss, wing), rows in encounters.items():
            # Keep one item per encounter, difficulty and faction. A reported rate beats a blank.
            distinct = {}
            for row in rows:
                dedupe = (*row[:2], row[2] or row[6])
                if dedupe not in distinct or row[-2] and not distinct[dedupe][-2]:
                    distinct[dedupe] = row
            records.append("^" + boss + "|" + wing + "\n" + "\n".join("|".join(map(str, row)) for row in distinct.values()))
        packed[key] = "\n".join(records)
        directory[key] = title
        areas.update({int(i): key for i in ids.split(",") if i})
        tokens.update({index_key(token): key for token in map_tokens.split()})
    return packed, directory, areas, tokens


def lua_map(items):
    return "{\n" + "".join(f"[{lua_string(k) if isinstance(k,str) else k}]={lua_string(v)},\n"
                           for k, v in sorted(items.items())) + "}"


def write_release_pack(provider, path, packed, inputs):
    directory = ROOT / "dungeon-loot-packs" / f"StormUIDungeonLootData{provider}"
    directory.mkdir(parents=True, exist_ok=True)
    name = directory.name
    (directory / f"{name}.toc").write_text(
        f"## Interface: 30300\n## Title: Storm UI - Dungeon Loot ({provider})\n## Version: 1\n"
        "## Dependencies: EpochModsStormscion\n## LoadOnDemand: 1\nData.lua\n", encoding="utf-8")
    entries = [f"[{lua_string(key)}]={lua_string(value)}," for key,value in sorted(packed.items())]
    payload = "-- Generated AtlasLoot data. See LICENSE.txt and SOURCE.json.\n"
    payload += f"EpochModsStormscion.DungeonLootLoader.Register('{provider}',{{\n" + "\n".join(entries) + "\n})\n"
    (directory / "Data.lua").write_text(payload, encoding="utf-8")
    (directory / "LICENSE.txt").write_bytes((path / "AtlasLoot/Documentation/LICENSE.txt").read_bytes())
    (directory / "SOURCE.json").write_text(json.dumps(inputs, indent=2) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--wrath", type=Path, required=True)
    parser.add_argument("--epoch", type=Path, required=True)
    parser.add_argument("--client", type=Path, required=True)
    args = parser.parse_args()
    output = ["-- Generated AtlasLoot dungeon index. Payloads load on demand.",
              "EpochModsStormscion.DungeonLootIndex={"]
    for provider, path in (("Wrath", args.wrath), ("Epoch", args.epoch)):
        tables, names, layouts, inputs = upstream(path, provider)
        metadata, inputs["client_dbc_sha256"] = item_metadata(args.client, provider)
        packed, directory, areas, tokens = assemble(provider, tables, names, layouts, metadata)
        output.append(provider + "={names=" + lua_map(directory) + ",areas=" + lua_map(areas) + ",tokens=" + lua_map(tokens) + "},")
        write_release_pack(provider, path, packed, inputs)
        covered = [value for value in packed.values() if value]
        print(f"{provider}: {len(covered)} instances, {sum(x.count(chr(10) + '^') + 1 for x in covered)} encounters")
    output.append("aliases=" + lua_map(ALIASES) + ",\n}\n")
    (ROOT / "epoch-mods-dungeon-loot-index.lua").write_text("\n".join(output), encoding="utf-8")


if __name__ == "__main__":
    main()

