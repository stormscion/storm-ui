"""Prepare standalone 3.3.5 quest packs from pinned SQL and local Epoch sources."""
import argparse
from array import array
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
import shutil
import struct

from mpyq import MPQArchive

from quest_chain_index import packaged_quests, write_chain_details, write_chain_pack


TOKEN = re.compile(r"'(?:\\.|[^'\\])*'|[^,]+")
COLUMN = re.compile(r"^  `([^`]+)`")
PACK_VERSION = 1
REGIONS = {0: "Eastern", 1: "Kalimdor", 530: "Outland", 571: "Northrend"}
QUEST_CATEGORIES = {1: "Group", 41: "PvP", 62: "Raid", 81: "Dungeon", 82: "Event",
                    83: "Legendary", 84: "Escort", 85: "Heroic", 88: "Raid (10)", 89: "Raid (25)"}
KINDS = ("quests", "units", "objects", "items", "zones", "areatrigger", "quests-itemreq")
# Client-only placeholder maps with obfuscated names and no playable map.
EPOCH_PLACEHOLDER_WORLDS = {729, 735, 737, 750}

def instance_key(name):
    key = name.lower().split(":", 1)[-1].strip().removeprefix("the ")
    if key.startswith("scarlet monastery "):
        return "scarlet monastery"
    return {"stockade": "stormwind stockade", "stockades": "stormwind stockade",
            "stormwind stockades": "stormwind stockade",
            "temple of atal'hakkar": "sunken temple", "baradin hold": "tol barad",
            "black morass": "opening of the dark portal",
            "old hillsbrad foothills": "escape from durnholde"}.get(key, key)


def word(value):
    if value is None:
        return ""
    if isinstance(value, bytes):
        value = value.decode("utf-8", errors="replace")
    return re.sub(r"[\x00-\x1f\x7f|;]", " ", str(value)).strip()


def sql(folder, name, columns):
    with (folder / (name + ".sql")).open(encoding="utf-8-sig") as stream:
        schema = []
        for line in stream:
            if match := COLUMN.match(line):
                schema.append(match[1])
            if line.startswith("INSERT INTO"):
                break
        selection = [schema.index(col) for col in columns.split()]
        for line in stream:
            if not line.startswith("("):
                continue
            values = TOKEN.findall(line[1:].rstrip().rstrip(",;")[:-1])
            result = []
            for index in selection:
                value = values[index]
                if value.startswith("'"):
                    result.append(word(re.sub(r"\\(.)", r"\1", value[1:-1])))
                else:
                    result.append(0 if value == "NULL" else float(value) if "." in value or "e" in value.lower() else int(value))
            yield result


class Maps:
    def __init__(self, client, custom=False):
        self.archives = []
        self.dbc_hashes = {}
        data = client / "Data"
        stock = ("enUS/patch-enUS-3.MPQ", "patch-3.MPQ", "enUS/patch-enUS-2.MPQ", "patch-2.MPQ",
                 "enUS/patch-enUS.MPQ", "patch.MPQ", "enUS/locale-enUS.MPQ", "lichking.MPQ")
        epoch = ("patch-Y.MPQ", "patch-M.MPQ", "patch-D.MPQ", "patch-C.MPQ", "patch-B.MPQ", "patch-A.MPQ")
        for path in (epoch + stock if custom else stock):
            if (data / path).is_file():
                self.archives.append(MPQArchive(str(data / path), listfile=False))
        self.terrain_archives = self.archives + [
            MPQArchive(str(data / path), listfile=False)
            for path in ("expansion.MPQ", "common-2.MPQ", "common.MPQ") if (data / path).is_file()
        ]
        self.terrain_tiles = {}
        self.npc_sides = {}
        self.quest_categories = {}
        self.spawn_worlds = defaultdict(set)
        self.areas = {}
        self.world = defaultdict(list)
        self.info = {}
        self.projections = {}
        continents = {}
        zones = {}
        area_names = {}
        rows, names = self.dbc("AreaTable")
        self.area_parents = {row[0]: row[2] for row in rows}
        self.area_worlds = {row[0]: row[1] for row in rows}
        for row in rows:
            area_names[row[0]] = self.string(names, row[11])
        rows, names = self.dbc("Map")
        self.map_directories = {row[0]: self.string(names, row[1]) for row in rows}
        map_rows = rows
        self.dungeons = {row[0]: word(self.string(names, row[5])) for row in rows
                         if row[2] in (1, 2) and row[5] and row[0] not in EPOCH_PLACEHOLDER_WORLDS}
        self.dungeons = {world: name for world, name in self.dungeons.items()
                         if name and not name.startswith("<")}
        self.raid_worlds = {row[0] for row in rows if row[2] == 2}
        rows, names = self.dbc("WorldMapArea")
        chart_names = defaultdict(dict)
        for row in rows:
            map_area_id, world, area, offset = row[:4]
            token = self.string(names, offset)
            if token:
                chart_names[world][map_area_id] = token
            left, right, top, bottom = (struct.unpack("<f", struct.pack("<I", v))[0] for v in row[4:8])
            if not token or not left > right or not top > bottom:
                continue
            outdoor = area != 0 and (world in REGIONS or area == 4714)
            row_info = (token, world, left, right, top, bottom, outdoor)
            self.areas[area] = row_info
            self.info[token] = (round(left - right, 2), round(top - bottom, 2), area_names.get(area, ""), map_area_id)
            if area == 0 and world in REGIONS:
                continents[world] = row_info
            if outdoor:
                zones[token] = (row_info, row[8])
                self.world[world].append(row_info)
        for rows in self.world.values():
            rows.sort(key=lambda r: (r[2] - r[3]) * (r[4] - r[5]))
        self.outdoor_zones = self.outdoor_zone_index(area_names, map_rows, chart_names)
        rows, _ = self.dbc("WorldMapTransforms")
        transforms = {}
        for row in rows:
            source, destination = row[1], row[6]
            if source != destination and destination in continents:
                rectangle = struct.unpack("<4f", struct.pack("<4I", *row[2:6]))
                dx, dy = struct.unpack("<2f", struct.pack("<2I", *row[7:9]))
                transforms[source, destination] = (*rectangle, dx, dy)
        for token, ((_, world, left, right, top, bottom, _), virtual_world) in zones.items():
            transform = transforms.get((world, virtual_world))
            if transform:
                max_y, min_y, max_x, min_x, dx, dy = transform
                if min_y <= (left + right) / 2 <= max_y and min_x <= (top + bottom) / 2 <= max_x:
                    left, right, top, bottom = left + dy, right + dy, top + dx, bottom + dx
                    world = virtual_world
            if world in continents:
                continent, _, cl, cr, ct, cb, _ = continents[world]
                self.projections[token] = (continent, (cl - left) / (cl - cr), (ct - top) / (ct - cb),
                                           (left - right) / (cl - cr), (top - bottom) / (ct - cb))

    @staticmethod
    def string(names, offset):
        return names[offset:].split(b"\0", 1)[0].decode("utf-8", errors="replace")

    def dbc(self, name):
        for archive in self.archives:
            try:
                raw = archive.read_file("DBFilesClient\\" + name + ".dbc")
            except (NotImplementedError, KeyError):
                continue
            if raw:
                magic, count, fields, width, _ = struct.unpack_from("<4s4I", raw)
                assert magic == b"WDBC" and width == fields * 4
                self.dbc_hashes[name] = hashlib.sha256(raw).hexdigest()
                return list(struct.iter_unpack("<" + "I" * fields, raw[20:20+count*width])), raw[20+count*width:]
        raise ValueError(f"Missing {name}.dbc in installed client")

    def area_position(self, area, world, latitude, longitude):
        while area:
            known = self.areas.get(area)
            if known and known[1] == world and known[6]:
                point = self.project((known,), latitude, longitude)
                if point:
                    return point
            area = self.area_parents.get(area, 0)

    def outdoor_zone_index(self, area_names, map_rows, chart_names):
        names = defaultdict(set)
        for area, name in area_names.items():
            world = self.area_worlds[area]
            parent = area
            while parent and name:
                chart = self.areas.get(parent)
                if chart and chart[1] == world and chart[6]:
                    names[name.lower()].add(chart[0])
                    break
                parent = self.area_parents.get(parent, 0)
        dungeon_areas = defaultdict(set)
        for area, name in area_names.items():
            if name and self.area_worlds[area] in self.dungeons and not self.area_parents[area]:
                dungeon_areas[self.area_worlds[area]].add(name.lower())
        charts = {}
        for row in map_rows:
            world = row[0]
            if world not in self.dungeons:
                continue
            aliases = dungeon_areas[world] | {self.dungeons[world].lower()}
            candidates = {parent for alias in aliases for parent in names.get(alias, ())}
            entrance_map, x, y = struct.unpack("<iff", struct.pack("<III", *row[59:62]))
            if entrance_map in REGIONS:
                area = self.terrain_area(entrance_map, x, y)
                point = self.position(entrance_map, area, x, y)
                if point:
                    candidates.add(point[0])
            if not candidates:
                continue
            for alias in aliases:
                names[alias].update(candidates)
            for chart_id, token in chart_names.get(world, {}).items():
                parents = ",".join(sorted(candidates))
                charts[chart_id] = parents
                charts[token.lower()] = parents
        return {**{name: ",".join(sorted(zones)) for name, zones in names.items()}, **charts}

    def terrain_tile(self, directory, x, y):
        path = f"World\\Maps\\{directory}\\{directory}_{x}_{y}.adt"
        if path in self.terrain_tiles:
            return self.terrain_tiles[path]
        self.terrain_tiles[path] = None
        for archive in self.terrain_archives:
            try:
                raw = archive.read_file(path)
            except (NotImplementedError, KeyError):
                continue
            except RuntimeError as error:
                if str(error) != "Unsupported compression type.":
                    raise
                continue
            if not raw:
                continue
            cells = array("I", [0]) * 256
            offset = 0
            while offset + 8 <= len(raw):
                tag, size = struct.unpack_from("<4sI", raw, offset)
                payload = offset + 8
                offset = payload + size
                if offset > len(raw):
                    break
                if tag == b"KNCM" and size >= 56:
                    ix, iy = struct.unpack_from("<II", raw, payload + 4)
                    if ix < 16 and iy < 16:
                        cells[iy * 16 + ix] = struct.unpack_from("<I", raw, payload + 52)[0]
            if any(cells):
                self.terrain_tiles[path] = cells
                return cells

    def terrain_area(self, world, latitude, longitude):
        directory = self.map_directories.get(world)
        x = 32 - longitude / (1600 / 3)
        y = 32 - latitude / (1600 / 3)
        if directory and 0 <= x < 64 and 0 <= y < 64:
            tile = self.terrain_tile(directory, int(x), int(y))
            if tile:
                return tile[int(y * 16) % 16 * 16 + int(x * 16) % 16]
        return 0

    def position(self, world, zone, latitude, longitude):
        known = self.area_position(zone, world, latitude, longitude)
        if known:
            return known
        candidates = [row for row in self.world[world]
                      if row[3] <= longitude <= row[2] and row[5] <= latitude <= row[4]]
        if len(candidates) > 1:
            area = self.terrain_area(world, latitude, longitude)
            known = self.area_position(area, world, latitude, longitude)
            if known:
                return known
        return self.project(candidates, latitude, longitude)

    @staticmethod
    def project(candidates, latitude, longitude):
        for token, _, left, right, top, bottom, _ in candidates:
            if right <= longitude <= left and bottom <= latitude <= top:
                return token, round(10000 * (left - longitude) / (left - right)), round(10000 * (top - latitude) / (top - bottom))

    def percent(self, area, x, y):
        row = self.areas.get(area)
        if row and row[6] and 0 <= x <= 100 and 0 <= y <= 100:
            return row[0], round(x * 100), round(y * 100)

    def region(self, token):
        return next((REGIONS.get(r[1], "Other") for r in self.areas.values() if r[0] == token), "Other")


def quest(title, minimum=0, races=0, classes=0, pre=0, blocked=0, skill=0, rank=0, max_level=0, exclusive=(), recommended=0):
    return [title, minimum, races, classes, pre, int(bool(blocked)), skill, rank, max_level, exclusive, recommended, []]


def offer_text(value):
    return " ".join(re.sub(r"\$[bB]", " ", word(value)).split())

def write_dungeon_details(source, out, provider, maps, epoch_source=None):
    from lupa.lua51 import LuaRuntime

    pack = "StormUIQuestData" + provider
    lua = LuaRuntime(encoding=None)
    lua.execute(b"""
        local environment = {pfDB={quests={}}, EpochModsStormscion={QuestData={}}}
        environment.EpochModsStormscion.QuestData.Register=function(...)
            dungeonCategories=select(11,...)
        end
        function readQuestData(code, name)
            setfenv(assert(loadstring(code, name)), environment)()
            return environment.pfDB.quests
        end
    """)
    read = lua.globals().readQuestData
    directory = out / pack / "Directory.lua"
    read(directory.read_bytes(), b"quest categories")
    ids = {ident for ident, data in lua.globals().dungeonCategories.items() if b"|" in data}
    overridden, descriptions = set(), {}
    if epoch_source:
        data_file = epoch_source / "db/quests-epoch.lua"
        custom = read(data_file.read_bytes(), b"Epoch quests")[b"data-epoch"]
        overridden = set(custom.keys())
        localization = epoch_source / "db/enUS/quests-epoch.lua"
        labels = read(localization.read_bytes(), b"Epoch descriptions")[b"enUS-epoch"]
        for ident, label in labels.items():
            if ident in ids and hasattr(label, "items") and label[b"D"]:
                descriptions[ident] = word(label[b"D"])

    fixed_fields = " ".join(f"RewardItem{i} RewardAmount{i}" for i in range(1, 5))
    choice_fields = " ".join(f"RewardChoiceItemID{i} RewardChoiceItemQuantity{i}" for i in range(1, 7))
    experience = {row[0]: row[1:] for row in maps.dbc("QuestXP")[0]}
    rewards, wanted_items = {}, set()
    for ident, description, money, spell, level, difficulty, *items in sql(
            source, "quest_template",
            f"ID QuestDescription RewardMoney RewardDisplaySpell QuestLevel RewardXPDifficulty {fixed_fields} {choice_fields}"):
        if ident not in ids or ident in overridden:
            continue
        descriptions.setdefault(ident, description)
        fixed = [(item, max(1, count)) for item, count in zip(items[0:8:2], items[1:8:2]) if item]
        choices = [(item, max(1, count)) for item, count in zip(items[8::2], items[9::2]) if item]
        wanted_items.update(item for item, _ in fixed + choices)
        xp_row = experience.get(level, ())
        xp = xp_row[difficulty] if 0 <= difficulty < len(xp_row) else 0
        rewards[ident] = fixed, choices, max(0, money), spell, xp
    names = {ident: name for ident, name in sql(source, "item_template", "entry name") if ident in wanted_items}
    dump = lambda value: json.dumps(value, ensure_ascii=False)

    def rows(items):
        return "{" + ",".join(f"{{{item},{count},{dump(names.get(item, f'Item #{item}'))}}}" for item, count in items) + "}"

    result = []
    for ident, description in sorted(descriptions.items()):
        fixed, choices, money, spell, xp = rewards.get(ident, ([], [], 0, 0, 0))
        description = re.sub(r"\$[bB]", "\n", description or "").strip()
        if description or fixed or choices or money or spell or xp:
            result.append(f"[{ident}]={{{dump(description)},{rows(fixed)},{rows(choices)},{money},{spell},{xp}}},")
    offers = out / (pack + "Offers") / "Data.lua"
    marker = "EpochModsStormscion.QuestData.RegisterDungeonDetails("
    original = offers.read_text(encoding="utf-8").split(marker, 1)[0].rstrip()
    offers.write_text(original + "\n" + marker + dump(provider) + ",{\n" + "\n".join(result) + "\n})\n", encoding="utf-8")
    print(f"{provider}: {len(result)} dungeon quest descriptions and known rewards")


def add_ref(record, role, kind, ident, count=0):
    if ident > 0:
        ref = (role, kind, ident, count)
        if ref not in record[-1]:
            record[-1].append(ref)


def add_object_preparation(ident, record, sources, keys_by_object, supplied_item=0):
    refs = record[-1]
    tracked_items = {item for role, kind, item, _ in refs
                     if role in ("A", "P", "K") and kind in ("I", "R")}
    objects_by_item = defaultdict(set)
    for role, kind, target, _ in refs:
        if role == "A" and kind == "O":
            item = keys_by_object.get(target)
            if item and item != supplied_item and item not in tracked_items:
                objects_by_item[item].add(target)
    for item, targets in objects_by_item.items():
        sources["K", ident, item] = targets
        add_ref(record, "K", "I", item, 1)


def object_lock_items(source, maps):
    # Lock slots can allow alternative keys or skill checks. Only infer a
    # required key where exactly one slot is populated and it requires an item.
    locks = {}
    for row in maps.dbc("Lock")[0]:
        slots = [(kind, item) for kind, item in zip(row[1:9], row[9:17]) if kind]
        if len(slots) == 1 and slots[0][0] == 1 and slots[0][1]:
            locks[row[0]] = slots[0][1]
    objects = {}
    for ident, kind, data0, data1 in sql(source, "gameobject_template", "entry type Data0 Data1"):
        lock = data1 if kind in (0, 1) else data0 if kind in (2, 3, 10) else 0
        if lock in locks:
            objects[ident] = locks[lock]
    return objects


def prerequisite_rules(ids, known, groups):
    rules = []
    for ident in dict.fromkeys(ids):
        group = known.get(abs(ident), (0,) * 7)[3]
        if ident > 0:
            mode = "&" if group < 0 else "+"
        else:
            mode = "^" if group < 0 else "@"
        required = tuple(groups[group]) if group < 0 else (abs(ident),)
        if (mode, required) not in rules:
            rules.append((mode, required))
    if not rules:
        return 0
    # The normal packed format already expresses alternatives of single quests.
    if all(mode == rules[0][0] for mode, _ in rules) and rules[0][0] in ("+", "@"):
        return rules[0][0], [ident for _, required in rules for ident in required]
    if len(rules) == 1:
        mode, required = rules[0]
        return mode, list(required)
    return ";".join(mode + ",".join(map(str, required)) for mode, required in rules)


def standard(source, maps):
    records, names = {}, {}
    npc_stats, offers = {}, {}
    entities, sources = defaultdict(list), defaultdict(list)
    lock_items = object_lock_items(source, maps)
    groups, known, next_priors = defaultdict(list), {}, defaultdict(list)
    for ident, maximum, classes, prior, nxt, exclusive, breadcrumb, skill, rank, minrep, maxrep, flags in sql(
            source, "quest_template_addon", "ID MaxLevel AllowableClasses PrevQuestID NextQuestID ExclusiveGroup BreadcrumbForQuestId RequiredSkillID RequiredSkillPoints RequiredMinRepFaction RequiredMaxRepFaction SpecialFlags"):
        known[ident] = maximum, classes, prior, exclusive, skill, rank, minrep or maxrep or flags & 1
        if exclusive:
            groups[exclusive].append(ident)
        if nxt > 0 and nxt != ident:
            next_priors[nxt].append(ident)
    hidden = {r[0] for r in sql(source, "conditions", "SourceEntry SourceTypeOrReferenceId") if r[1] in (19, 20)}
    for name in ("game_event_creature_quest", "game_event_gameobject_quest"):
        hidden.update(row[0] for row in sql(source, name, "quest"))
    required = " ".join(f"RequiredNpcOrGo{i} RequiredNpcOrGoCount{i}" for i in range(1, 5))
    required += " " + " ".join(f"RequiredItemId{i} RequiredItemCount{i}" for i in range(1, 7))
    components = " ".join(f"ItemDrop{i} ItemDropQuantity{i}" for i in range(1, 5))
    for ident, title, summary, minimum, level, races, item, flags, rep1, rep2, sort_id, info_id, *refs in sql(
            source, "quest_template", f"ID LogTitle LogDescription MinLevel QuestLevel AllowableRaces StartItem Flags RequiredFactionId1 RequiredFactionId2 QuestSortID QuestInfoID {required} {components}"):
        if not title:
            continue
        dungeon = maps.dungeons.get(maps.area_worlds.get(sort_id), "")
        category = QUEST_CATEGORIES.get(info_id) or ("PvP" if flags & 8192 else None)
        if dungeon and category in (None, "Group"):
            category = "Raid" if maps.area_worlds[sort_id] in maps.raid_worlds else "Dungeon"
        if not category:
            category = "Daily" if flags & 4096 else "Weekly" if flags & 32768 else None
        if category:
            maps.quest_categories[ident] = (category, dungeon)
        maximum, classes, prior, exclusive, skill, rank, blocked = known.get(ident, (0,) * 7)
        blocked = blocked or rep1 or rep2 or ident in hidden or flags & (4096 | 32768)
        # The server builds the predecessor list from both fields. Several
        # converging quest chains are recorded only on the predecessor rows.
        predecessors = ([prior] if prior and abs(prior) != ident else []) + next_priors[ident]
        prerequisites = prerequisite_rules(predecessors, known, groups)
        record = records[ident] = quest(title, minimum, races, classes, prerequisites, blocked, skill, rank, maximum,
                                        [n for n in groups[exclusive] if n != ident] if exclusive > 0 else (), level)
        if summary:
            offers[ident] = offer_text(summary)
        goals, drops = refs[:20], refs[20:]
        for index, (target, count) in enumerate(zip(goals[::2], goals[1::2])):
            if count:
                add_ref(record, "A", "I" if index >= 4 else "U" if target > 0 else "O", abs(target), count)
        required_items = {target for role, kind, target, _ in record[-1] if role == "A" and kind == "I"}
        if required_items:
            for target, count in zip(drops[::2], drops[1::2]):
                if count > 0 and target not in required_items and target != item:
                    add_ref(record, "P", "I", target, count)
        add_object_preparation(ident, record, sources, lock_items, item)
    for kind, prefix in (("U", "creature"), ("O", "gameobject")):
        items = set()
        for role, relation in (("S", "starter"), ("F", "ender")):
            for entity, qid in sql(source, f"{prefix}_quest{relation}", "id quest"):
                if qid in records:
                    add_ref(records[qid], role, kind, entity)
        for ident, ref, *obj_type in sql(source, f"{prefix}_template", "entry lootid" if kind == "U" else "entry Data1 type"):
            entities[kind, ident] = []
            if ref > 0 and (not obj_type or obj_type[0] == 3):
                items.add((ident, ref))
        loot = defaultdict(list)
        reference = defaultdict(list)
        for ref, item, child in sql(source, "reference_loot_template", "Entry Item Reference"):
            reference[ref].append((item, child))
        def loot_items(item, ref, visited):
            if not ref:
                return {item}
            if ref in visited:
                return set()
            return set().union(*(loot_items(i, r, visited | {ref}) for i, r in reference[ref]))
        wanted_items = {ref[2] for record in records.values() for ref in record[-1] if ref[1] == "I"}
        wanted_items.update(item for item, starter in sql(source, "item_template", "entry startquest") if starter)
        for group, item, child, chance in sql(source, f"{prefix}_loot_template", "Entry Item Reference Chance"):
            for candidate in loot_items(item, child, set()) & wanted_items:
                # The outer reference roll is not the rate for an individual
                # item. Keep its location and leave that source's rate unknown.
                loot[group].append((candidate, abs(chance) if not child and 0 < abs(chance) <= 100 else 0))
        for ident, loot_id in sorted(items):
            for item, rate in loot.get(loot_id, ()):
                sources[item].append((kind, ident, rate))
        columns = "entry name minlevel maxlevel rank" if kind == "U" else "entry name"
        for ident, title, *stats in sql(source, f"{prefix}_template", columns):
            names[kind, ident] = title
            if stats:
                npc_stats[ident] = tuple(stats)
        columns = "id1 id2 id3" if kind == "U" else "id"
        for *ids, world, zone, mask, lat, lon in sql(source, prefix, columns + " map zoneId phaseMask position_x position_y"):
            if not mask & 1:
                continue
            point = maps.position(world, zone, lat, lon)
            for ident in ids:
                if ident:
                    maps.spawn_worlds[kind, ident].add(world)
                    if point:
                        entities[kind, ident].append(point)
    for entry, name, ident in sql(source, "item_template", "entry name startquest"):
        names["I", entry] = name
        if ident in records:
            add_ref(records[ident], "S", "I", entry)
    wanted_items = set(sources) | {ref[2] for row in records.values() for ref in row[-1] if ref[1] == "I"}
    factions = {row[0]: (row[3] & 6, row[5]) for row in maps.dbc("FactionTemplate")[0]}
    for ident, faction in sql(source, "creature_template", "entry faction"):
        side, enemies = factions.get(faction, (0, 0))
        if side == 2 and enemies & 4:
            maps.npc_sides[ident] = "Alliance"
        elif side == 4 and enemies & 2:
            maps.npc_sides[ident] = "Horde"
    for vendor, item in sql(source, "npc_vendor", "entry item"):
        if item in wanted_items:
            sources[item].append(("V", vendor, 0))
    rows, _ = maps.dbc("AreaTrigger")
    for area, world, *coords in rows:
        maps.spawn_worlds["T", area].add(world)
        lat, lon = (struct.unpack("<f", struct.pack("<I", value))[0] for value in coords[:2])
        point = maps.position(world, 0, lat, lon)
        if point:
            entities["T", area] = [point]
    for area, ident in sql(source, "areatrigger_involvedrelation", "id quest"):
        if ident in records:
            add_ref(records[ident], "A", "T", area)
    return records, names, entities, sources, npc_stats, offers


def load_epoch_data(source):
    # Evaluate table constructors and the provider's data-only manual fixes
    # in a restricted Lua state. Nothing from the addon runtime is executed.
    from lupa.lua51 import LuaRuntime
    lua = LuaRuntime(encoding=None)
    lua.execute(b"""
        store = {pfDB={}, pairs=pairs, ipairs=ipairs, type=type, tonumber=tonumber, table={insert=table.insert}}
        function data(code,filename)
            local f=assert(loadstring(code,filename))
            return setfenv(f,store)()
        end
    """)
    load = lua.globals().data
    db = lua.globals().store[b"pfDB"]
    for key in KINDS:
        db[key.encode()] = lua.table()
        for file in (source / "db" / (key + "-epoch.lua"), source / "db/enUS" / (key + "-epoch.lua")):
            if file.is_file():
                load(file.read_bytes(), str(file).encode())
    for key in ("meta-epoch", "minimap-epoch"):
        file = source / "db" / (key + ".lua")
        if file.is_file():
            load(file.read_bytes(), str(file).encode())
    fixes = source / "overwrites.lua"
    load(fixes.read_bytes(), str(fixes).encode())
    return db, load


def epoch(source, maps, base, base_names, base_entities, base_sources, base_stats, base_offers):
    db, load = load_epoch_data(source)
    fallback = source.parent / "pfQuest-wotlk/db"
    for suffix in ("", "-tbc"):
        name = fallback / ("quests-itemreq" + suffix + ".lua")
        if name.is_file():
            load(name.read_bytes(), str(name).encode())
    records, names = base.copy(), base_names.copy()
    entities, sources = base_entities.copy(), base_sources.copy()
    npc_stats = base_stats.copy()
    offers = base_offers.copy()
    old_races = (1, 2, 4, 8, 16, 32, 64, 128, 512, 1024)

    def category(name, lang=b"data-epoch"):
        return db[name.encode()][lang] or {}

    def item_requirements(item):
        for layer in (b"data-epoch", b"data-tbc", b"data"):
            rows = category("quests-itemreq", layer)
            candidates = rows.get(item) if isinstance(rows, dict) else rows[item]
            if candidates is not None:
                return [("U" if ref > 0 else "O", abs(ref), 100)
                        for ref, _ in (candidates.items() if hasattr(candidates, "items") else ())
                        if isinstance(ref, (int, float))]
        return []

    # The standard database supplies an unverified Shadowforge Commander drop
    # for Blue Pearl. Keep the Stranglethorn sources in the Epoch fallback.
    # An explicit Epoch item record takes precedence below.
    if 4611 in sources:
        sources[4611] = [source for source in sources[4611] if source[:2] != ("U", 2744)]

    def count_values(values):
        if isinstance(values, (int, float)):
            return [int(values)]
        return [int(value) for _, value in sorted((values or {}).items()) if isinstance(value, (int, float))]

    zone_labels = category("zones", b"enUS-epoch")
    dungeon_worlds = {instance_key(name): world for world, name in maps.dungeons.items()}

    def spawn_world(area):
        base_area = area % 10000
        world = maps.area_worlds.get(base_area)
        # The provider stores dungeon floors under synthetic zone IDs. Match
        # its zone label against the client's dungeon names when no outdoor
        # map owns that coordinate.
        if world in maps.dungeons or maps.percent(area, 50, 50):
            return world
        label = zone_labels.get if isinstance(zone_labels, dict) else zone_labels.__getitem__
        return dungeon_worlds.get(instance_key(word(label(area) or label(base_area))), world)

    for kind, key in (("U", "units"), ("O", "objects"), ("T", "areatrigger"), ("I", "items")):
        for ident, label in category(key, b"enUS-epoch").items():
            if isinstance(label, bytes):
                names[kind, ident] = word(label)
        for ident, row in category(key).items():
            if kind == "I":
                sources[ident] = epoch_item_sources(row)
            else:
                coords = (row[b"coords"] or {}) if row != b"_" else {}
                entities[kind, ident] = [point for _, value in coords.items()
                                         if (point := maps.percent(value[3], value[1], value[2]))]
                if coords:
                    maps.spawn_worlds[kind, ident] = {spawn_world(int(value[3])) for _, value in coords.items()}
                elif row == b"_":
                    maps.spawn_worlds.pop((kind, ident), None)
                if kind == "U":
                    npc_stats.pop(ident, None)
                    if row != b"_":
                        faction = row[b"fac"]
                        if faction == b"A":
                            maps.npc_sides[ident] = "Alliance"
                        elif faction == b"H":
                            maps.npc_sides[ident] = "Horde"
                        elif faction == b"AH":
                            maps.npc_sides.pop(ident, None)
                        level = word(row[b"lvl"])
                        known = re.fullmatch(r"(\d+)(?:-(\d+))?", level)
                        if known:
                            lo, hi = known.groups()
                            npc_stats[ident] = (int(lo), int(hi or lo), int(row[b"rnk"] or 0))
    inherited_gates = {}
    for ident, row in category("quests").items():
        label = category("quests", b"enUS-epoch").get(ident) if isinstance(category("quests", b"enUS-epoch"), dict) else category("quests", b"enUS-epoch")[ident]
        if row == b"_" or not len(list(row.items())) and label == b"":
            records.pop(ident, None)
            offers.pop(ident, None)
            continue
        existing = base.get(ident)
        title = word(label[b"T"]) if label and not isinstance(label, bytes) else (existing[0] if existing else "")
        if not title:
            continue
        if label and not isinstance(label, bytes) and label[b"O"] is not None:
            summary = offer_text(label[b"O"])
            if summary:
                offers[ident] = summary
            else:
                offers.pop(ident, None)
        race = int(row[b"race"] or 0)
        # pfQuest's expanded race masks are already WoW race-ID masks.
        race = sum(bit for bit in old_races if race & bit)
        prior = count_values(row[b"pre"])
        if ident in prior and any(other != ident for other in prior):
            # A follow-up cannot unlock itself. Keep its recorded predecessors.
            prior = [other for other in prior if other != ident]
        if ident == 27037:
            # Tyraeth sends players after Lady Sarevess after the final Annals
            # turn-in. The Solarsal Report is a separate drop from that boss.
            prior = [27029]
        # Abandoning The Estate follows the return from Aerie Peak. Save The
        # Animals alone only unlocks the start of the Fireplume chain.
        prior_mode = "&" if ident == 26567 and set(prior) == {26559, 26566} else "+"
        record = records[ident] = quest(title, row[b"min"] or 0, race, row[b"class"] or 0,
                                        (prior_mode, prior) if prior else 0, row[b"event"], row[b"skill"] or 0,
                                        row[b"skillmin"] or 0, exclusive=count_values(row[b"close"] or row[b"closes"]),
                                        recommended=row[b"lvl"] or 0)
        if row[b"pre"] is None and existing and existing[4] and title.casefold() == existing[0].casefold():
            inherited_gates[ident] = existing[4]
        for role, field in (("S", b"start"), ("F", b"end"), ("A", b"obj")):
            part = row[field] or {}
            for group, ids in part.items():
                kind = group.decode()
                if kind == "IR":
                    for item in count_values(ids):
                        sources["R", item] = item_requirements(item)
                        add_ref(record, role, "R", item)
                elif kind in ("I", "U", "O", "A"):
                    for ref in count_values(ids):
                        add_ref(record, role, "T" if kind == "A" else kind, ref)
        if existing:
            original_items = {i for r, k, i, _ in existing[-1] if (r, k) == ("A", "I")}
            current_items = {i for r, k, i, _ in record[-1] if (r, k) == ("A", "I")}
            if original_items & current_items:
                for role, kind, component, count in existing[-1]:
                    if role == "P" and component not in current_items:
                        add_ref(record, role, kind, component, count)

    # A direct object objective can omit the key that's used on it. Only
    # supplement an explicit, unambiguous Epoch key-to-object link with loot.
    object_keys = defaultdict(list)
    for item, _ in category("quests-itemreq").items():
        if not re.search(r"\bkey\b", names.get(("I", item), ""), re.IGNORECASE):
            continue
        endpoints = item_requirements(item)
        if len(endpoints) == 1 and endpoints[0][0] == "O":
            object_keys[endpoints[0][1]].append(item)
    object_keys = {target: keys[0] for target, keys in object_keys.items() if len(keys) == 1}
    for ident, record in records.items():
        add_object_preparation(ident, record, sources, object_keys)

    # Sparse Epoch overlays sometimes omit an unchanged quest's prerequisite.
    # Reuse supported stock gates while honoring explicit Epoch predecessors.
    for ident, gate in inherited_gates.items():
        ids = map(int, re.findall(r"\d+", gate)) if isinstance(gate, str) else gate[1]
        if all(prior in records for prior in ids):
            records[ident][4] = gate

    # Epoch's reworked Coldridge chain ends The Frostmancer with Senir's Observations.
    senir = records.get(282)
    if senir and senir[4] == ("+", [218]) and 28745 in records:
        records[282] = senir[:4] + [("+", [28745])] + senir[5:]

    # pfQuest Epoch omits these legacy prerequisites. Keep each follow-up's
    # quest-log details, and suppress speculative offers until a gate is known.
    retired_gates = {
        218: 182, 554: 551, 1289: 1288,
        5526: 5527, 6762: 6761, 8182: 8181, 8447: 8446,
        7922: 7876, 7923: 7875, 7924: 7874, 7925: 7789, 8293: 8294,
        11486: 11454, 11487: 11454, 11696: 11955, 13931: 11409, 13932: 11318,
    }
    for ident, retired in retired_gates.items():
        record = records.get(ident)
        if record and record[4] == ("+", [retired]) and retired not in records:
            records[ident] = record[:4] + [0, 1] + record[6:]
    return records, names, entities, sources, npc_stats, offers


# These quests span the entrance, the interior, and outdoor turn-ins.
# Their source rows lack an instance tag or include outdoor objective sources.
GNOMEREGAN_QUESTS = {2904, 2922, 2928, 2930, 2947, 2949, 2951, 2952, 2953, 2962}
QUEST_INSTANCE_OVERRIDES = {
    **dict.fromkeys(GNOMEREGAN_QUESTS, "Gnomeregan"),
    # The quest category names the raid the attunement unlocks, not its objective.
    7487: "Blackrock Depths", 7848: "Blackrock Depths",
    # These bounties share the raid's zone in the quest table.
    11385: "Tempest Keep: The Botanica", 11387: "Tempest Keep: The Mechanar",
    11389: "Tempest Keep: The Arcatraz",
    # The summoned creature has no ordinary spawn in the Epoch data.
    **dict.fromkeys((9257, 9269, 9270, 9271), "Stratholme"),
}


def ref_worlds(kind, target, sources, maps):
    if kind in ("I", "R"):
        key = target if kind == "I" else ("R", target)
        sites = [(source_kind, entity) for source_kind, entity, _ in sources.get(key, ())]
    else:
        sites = [(kind, target)]
    return set().union(*(maps.spawn_worlds.get(site) or {None} for site in sites)) or {None}


def dungeon_starters(dataset, maps):
    records, _, _, sources, _, _ = dataset
    result = {}
    for ident, record in records.items():
        worlds = set().union(*(ref_worlds(kind, target, sources, maps)
                              for role, kind, target, _ in record[-1] if role == "S"))
        if worlds and all(world in maps.dungeons for world in worlds):
            names = {maps.dungeons[world] for world in worlds}
            if len(names) == 1:
                result[ident] = names.pop()
    return result


def quest_categories(dataset, maps):
    records, _, _, sources, _, _ = dataset
    categories = {}
    for ident, record in records.items():
        category, dungeon = maps.quest_categories.get(ident, ("", ""))
        if ident in QUEST_INSTANCE_OVERRIDES:
            category, dungeon = "Dungeon", QUEST_INSTANCE_OVERRIDES[ident]
        instances = [dungeon] if dungeon else []
        if not instances and category != "PvP":
            located = {}
            for role, kind, target, _ in record[-1]:
                if role not in ("A", "S", "F"):
                    continue
                worlds = ref_worlds(kind, target, sources, maps)
                if all(world in maps.dungeons for world in worlds):
                    for world in sorted(worlds):
                        located.setdefault(maps.dungeons[world], world)
            instances = list(located)
            if instances and category in ("", "Group"):
                category = "Raid" if all(world in maps.raid_worlds for world in located.values()) else "Dungeon"
        if category:
            categories[ident] = "|".join([category, *instances])
    return categories


def packed_fields(*values):
    return "|".join(map(str, values))


def spread(points, maximum):
    buckets, result = set(), []
    for token, x, y in sorted(set(points)):
        bucket = token, x // 180, y // 180
        if bucket not in buckets:
            buckets.add(bucket)
            result.append((token, x, y))
    by_map = defaultdict(list)
    for point in result:
        by_map[point[0]].append(point)
    return [point for batch in by_map.values()
            for point in (batch if len(batch) <= maximum else [batch[i * len(batch) // maximum] for i in range(maximum)])]


def epoch_item_sources(row):
    return [(kind, ident, float(rate) if type(rate) in (int, float) and 0 < rate <= 100 and kind != "V" else 0)
            for kind in ("U", "O", "V")
            for ident, rate in ((row[kind.encode()] or {}).items() if row != b"_" else ())]


def source_rates(matches):
    rates = {}
    for kind, ident, chance in matches:
        key = kind, ident
        old = rates.setdefault(key, chance)
        if old != chance:
            rates[key] = 0
    return rates


def encode_source_rate(kind, source_kind, rate):
    # Keep the raw threshold intact on both sides of 5% and 100%. Fixed
    # significant-digit rounding can turn a suppressed rate into a visible one.
    if kind == "I" and source_kind != "V" and 0 < rate <= 100:
        return str(int(rate) if rate == int(rate) else rate)
    return ""


def source_points(rates, entities):
    ordered = sorted(rates, key=lambda pair: (-rates[pair], pair))
    preferred = [key for key in ordered if rates[key] >= 1 or key[0] == "V"]
    locations = {}
    for kind, ident in preferred or ordered:
        for point in entities.get(("U" if kind == "V" else kind, ident), ()):
            locations.setdefault(point, (kind, ident, rates[kind, ident]))
    return locations


def precise_spawns(dataset):
    records, names, entities, sources, _, _ = dataset
    wanted = set()
    item_links = defaultdict(list)
    for record in records.values():
        for _, kind, ident, _ in record[-1]:
            wanted.add((kind, ident))
    for kind, ident in sorted(wanted):
        if kind not in ("I", "R"):
            continue
        matches = sources.get(ident if kind == "I" else ("R", ident), ())
        for (source_kind, source_id), rate in source_rates(matches).items():
            chance = encode_source_rate(kind, source_kind, rate)
            item_links[source_kind, source_id].append((f"{kind}{ident}", chance))

    positions, links = defaultdict(dict), defaultdict(lambda: defaultdict(list))
    direct = {key for key in wanted if key[0] not in ("I", "R")}
    for kind, ident in sorted(direct | item_links.keys()):
        physical = ("U" if kind == "V" else kind, ident)
        coordinates = defaultdict(list)
        for token, x, y in sorted(set(entities.get(physical, ()))):
            coordinates[token].append(f"{16384 * x + y:07x}")
        key = f"{kind}{ident}"
        for token, packed in coordinates.items():
            positions[token][key] = names.get(physical, "") + "|" + "".join(packed)
            for item, chance in item_links.get((kind, ident), ()):
                links[token][item].append(f"{key},{chance}")
    return {token: rows | {key: ";".join(values) for key, values in links[token].items()}
            for token, rows in positions.items()}


def objective_texts(source):
    columns = " ".join(f"RequiredNpcOrGo{i} ObjectiveText{i}" for i in range(1, 5))
    labels = {}
    for ident, *objectives in sql(source, "quest_template", f"ID {columns}"):
        for target, text in zip(objectives[::2], objectives[1::2]):
            label = word(text)
            if target and label:
                labels[ident, "U" if target > 0 else "O", abs(target)] = label
    return labels


def dialogue_objective_texts(dataset):
    records, names, _, _, _, summaries = dataset
    dialogue = re.compile(r"^(?:speak (?:with|to)|talk (?:with|to)|listen to|hear|interact with) (.+)$", re.I)
    other_actions = re.compile(
        r"\b(?:kill|slay|defeat|fight|attack|defend|destroy|escort|collect|capture|summon|"
        r"challenge|lure|deal with|use|obtain)\b", re.I,
    )
    labels = {}
    for ident, summary in summaries.items():
        match = dialogue.match(summary)
        if not match or ident not in records:
            continue
        objectives = [ref for ref in records[ident][-1] if ref[0] == "A"]
        if len(objectives) != 1:
            continue
        _, kind, npc, count = objectives[0]
        name = names.get(("U", npc), "")
        if kind != "U" or count > 1 or not name:
            continue
        person = match[1]
        words = name.split()
        # A title and surname can identify the sole NPC even if the text
        # omits their given name, as with Lord Ravenholdt's story.
        aliases = [name] + ([f"{words[0]} {words[-1]}"] if len(words) >= 3 else [])
        for alias in aliases:
            target = re.match(re.escape(alias) + r"(?=$|[ .,!?]|['’]s\b)", person, re.I)
            if target and not other_actions.search(person[target.end():]):
                labels[ident, kind, npc] = summary
                break
    return labels


def encode(dataset, maps, labels):
    records, names, entities, sources, _, _ = dataset
    output, index, starters, item_starters = {}, defaultdict(list), defaultdict(list), {}
    npc_starters = defaultdict(list)
    for ident, (title, minimum, races, classes, pre, blocked, skill, rank, max_level, exclusive, recommended, refs) in sorted(records.items()):
        prerequisite = pre if isinstance(pre, str) else pre[0] + ",".join(map(str, pre[1])) if pre else ""
        lines = [packed_fields(title, minimum, races, classes, prerequisite, blocked, skill, rank, max_level, ",".join(map(str, exclusive)), recommended)]
        regions, start_maps = [], set()
        for role, kind, target, count in sorted(refs, key=lambda ref: ("SFAPK".index(ref[0]), ref[1], ref[2])):
            required_objects = None
            if role == "K":
                role = "P"
                required_objects = sources["K", ident, target]
                if not any(k in ("U", "O") and (k != "O" or code not in required_objects)
                           for k, code, _ in sources.get(target, ())):
                    continue
            by_location = {}
            rates = {}
            if role == "S" and kind == "U":
                npc_starters[target].append(ident)
            if kind in ("I", "R"):
                if kind == "I" and role == "S":
                    item_starters.setdefault(target, packed_fields(ident, title))
                matches = sources.get(target if kind == "I" else ("R", target), ())
                rates = source_rates(matches)
                by_location = source_points(rates, entities)
                locations = by_location
                units = sorted({code for k, code, _ in matches if k == "U"})
            else:
                locations = entities.get((kind, target), ())
                units = []
            if role == "P" and not locations:
                continue
            points = spread(locations, 14 if role in ("A", "P") else 5)
            if role == "S" and kind != "I":
                start_maps.update(point[0] for point in points)
            regions.extend(maps.region(point[0]) for point in points)
            locations_by_map = defaultdict(list)
            source_ids, source_fields = {}, []
            for token, x, y in points:
                source = by_location.get((token, x, y))
                if source and role in ("A", "P"):
                    if source not in source_ids:
                        source_kind, ident_source, rate = source
                        label = names.get(("U" if source_kind == "V" else source_kind, ident_source), "")
                        chance = encode_source_rate(kind, source_kind, rate)
                        source_fields.append(f"{source_kind},{ident_source},{chance},{label}")
                        source_ids[source] = len(source_fields)
                    token += f"@{source_ids[source]}"
                locations_by_map[token].extend((x, y))
            encoded_points = ";".join(f"{token}," + ",".join(map(str, coords))
                                      for token, coords in locations_by_map.items())
            row = packed_fields(role, kind, target, count, names.get(("I" if kind == "R" else kind, target), ""),
                                ",".join(map(str, units)), encoded_points)
            if role in ("A", "P"):
                # Keep the source lookup independent of coordinate selection.
                # Append after pinned sources so their positional indexes stay valid.
                for (source_kind, source_id), rate in sorted(rates.items()):
                    if (source_kind, source_id, rate) not in source_ids:
                        label = names.get(("U" if source_kind == "V" else source_kind, source_id), "")
                        chance = encode_source_rate(kind, source_kind, rate)
                        source_fields.append(f"{source_kind},{source_id},{chance},{label}")
            label = labels.get((ident, kind, target)) if role == "A" else None
            if source_fields or label or required_objects:
                row += "|" + ";".join(source_fields)
            if label or required_objects:
                row += "||" + (label or "")
            if required_objects:
                row += "|" + ",".join(map(str, sorted(required_objects)))
            lines.append(row)
        output[ident] = "\n".join(lines)
        index[regions[0] if regions else "Other"].append(ident)
        for token in sorted(start_maps):
            starters[token].append(ident)
    return output, index, starters, item_starters, npc_starters


def write_pack(out, provider, built, spawns, npc_stats, offers, maps, provenance, classifications, dungeon_entries, license_file=None):
    records, routes, starts, items, npc_starters = built
    if provider == "Epoch":
        from quest_instance_index import epoch_instances
        classifications = epoch_instances(classifications, dungeon_entries, offers, records)
    prefix = "StormUIQuestData" + provider
    folder = out / prefix
    folder.mkdir(parents=True, exist_ok=True)
    dump = lambda value: json.dumps(value, ensure_ascii=False)

    def table(data, sequence=False):
        rows = sorted(data.items(), key=lambda row: (isinstance(row[0], str), row[0]))
        return "{\n" + "".join(f"[{key if isinstance(key, int) else dump(key)}]={dump(','.join(map(str, value)) if sequence else value)},\n" for key, value in rows) + "}"

    name = prefix + "Offers"
    path = out / name
    path.mkdir(exist_ok=True)
    (path / f"{name}.toc").write_text(f"## Interface: 30300\n## Title: Storm UI Quest Offers - {provider}\n## Version: {PACK_VERSION}\n## LoadOnDemand: 1\n## Dependencies: {prefix}\nData.lua\n", encoding="utf-8")
    (path / "Data.lua").write_text(f"EpochModsStormscion.QuestData.RegisterOffers({dump(provider)},{table(offers)})\n", encoding="utf-8")

    shard_index = {}
    spawn_index = {}
    for region, ids in sorted(routes.items()):
        if not ids:
            continue
        name = prefix + region
        shard_index[name] = ids
        path = out / name
        path.mkdir(exist_ok=True)
        (path / f"{name}.toc").write_text(f"## Interface: 30300\n## Title: Storm UI Quest Data - {provider} {region}\n## Version: {PACK_VERSION}\n## LoadOnDemand: 1\n## Dependencies: {prefix}\nData.lua\n", encoding="utf-8")
        (path / "Data.lua").write_text("EpochModsStormscion.QuestData.RegisterShard(" + dump(name) + "," +
                                      table({ident: records[ident] for ident in ids}) + ")\n", encoding="utf-8")

    regions = defaultdict(dict)
    for token, rows in spawns.items():
        regions[maps.region(token)][token] = rows
    for region, zones in sorted(regions.items()):
        name = prefix + "Spawns" + region
        path = out / name
        path.mkdir(exist_ok=True)
        (path / f"{name}.toc").write_text(f"## Interface: 30300\n## Title: Storm UI Quest Spawns - {provider} {region}\n## Version: {PACK_VERSION}\n## LoadOnDemand: 1\n## Dependencies: {prefix}\nData.lua\n", encoding="utf-8")
        data = "{\n" + "".join(f"[{dump(token)}]={table(rows)},\n" for token, rows in sorted(zones.items())) + "}"
        (path / "Data.lua").write_text(f"EpochModsStormscion.QuestData.RegisterSpawns({dump(provider)},{data})\n", encoding="utf-8")
        spawn_index.update({token: name for token in zones})

    def map_values(token, w, h, label, map_id):
        values = [str(w), str(h), dump(label), str(map_id)]
        if token in maps.projections:
            parent, x, y, sx, sy = maps.projections[token]
            values.extend([dump(parent), *(f"{value:.8g}" for value in (x, y, sx, sy))])
        return ",".join(values)

    geometry = "{\n" + "".join(f"[{dump(token)}]={{{map_values(token, *row)}}},\n"
                                for token, row in sorted(maps.info.items())) + "}"
    mapped_npcs = {int(key[1:]) for rows in spawns.values() for key in rows if key.startswith("U")}
    levels = {ident: lo * 1048576 + hi * 1024 + rank for ident in mapped_npcs
              if ident in npc_stats for lo, hi, rank in [npc_stats[ident]]}
    npc_sides = {ident: maps.npc_sides[ident] for ident in npc_starters if ident in maps.npc_sides}
    (folder / f"{prefix}.toc").write_text(
        f"## Interface: 30300\n## Title: Storm UI Quest Data - {provider}\n## Version: {PACK_VERSION}\n## LoadOnDemand: 1\n## Dependencies: EpochModsStormscion\nDirectory.lua\n", encoding="utf-8")
    (folder / "Directory.lua").write_text(f"EpochModsStormscion.QuestData.Register({dump(provider)},{PACK_VERSION},"
                                         + ",".join((table(shard_index, True), table(starts, True), table(items), geometry, table(spawn_index), table(levels),
                                                     table(npc_starters, True), table(npc_sides),
                                                     table(classifications), table(dungeon_entries), table(maps.outdoor_zones))) + ")\n", encoding="utf-8")
    (folder / "PROVENANCE.json").write_text(json.dumps(provenance, indent=2) + "\n", encoding="utf-8")
    if license_file:
        shutil.copy2(license_file, folder / "LICENSE.txt")
    print(f"{provider}: {len(records)} quest records, {len(starts)} starter maps, {sum(len(ids) for ids in shard_index.values())} packaged records")


def standard_chain_links(source):
    forward, breadcrumbs = {}, {}
    for ident, nxt, target in sql(source, "quest_template_addon", "ID NextQuestID BreadcrumbForQuestId"):
        if nxt:
            forward[ident] = nxt
        if target:
            breadcrumbs[ident] = target
    return forward, breadcrumbs


def chain_details(source, ids, epoch_source, experience):
    def prose(text):
        if isinstance(text, bytes):
            text = text.decode("utf-8", errors="replace")
        text = re.sub(r"\$[bB]", "\n", text or "")
        return re.sub(r"[\x00-\x08\x0b-\x1f\x7f]", "", text).strip()

    overridden, rows = set(), {}
    if epoch_source:
        from lupa.lua51 import LuaRuntime

        lua = LuaRuntime(encoding=None)
        lua.execute(b"pfDB={quests={}}")
        lua.execute((epoch_source / "db/quests-epoch.lua").read_bytes())
        lua.execute((epoch_source / "db/enUS/quests-epoch.lua").read_bytes())
        quests = lua.globals().pfDB[b"quests"]
        overridden = set(quests[b"data-epoch"].keys())
        for ident, label in quests[b"enUS-epoch"].items():
            if ident in ids and hasattr(label, "items"):
                rows[ident] = prose(label[b"O"]), prose(label[b"D"]), [], [], 0, 0, 0

    fixed_fields = " ".join(f"RewardItem{i} RewardAmount{i}" for i in range(1, 5))
    choice_fields = " ".join(f"RewardChoiceItemID{i} RewardChoiceItemQuantity{i}" for i in range(1, 7))
    columns = "ID LogDescription QuestDescription RewardMoney RewardDisplaySpell QuestLevel RewardXPDifficulty"
    wanted_items = set()
    for ident, objective, story, money, spell, level, difficulty, *items in sql(
            source, "quest_template", f"{columns} {fixed_fields} {choice_fields}"):
        if ident not in ids or ident in overridden or ident in rows:
            continue
        fixed = [(item, max(1, count)) for item, count in zip(items[0:8:2], items[1:8:2]) if item]
        choices = [(item, max(1, count)) for item, count in zip(items[8::2], items[9::2]) if item]
        wanted_items.update(item for item, _ in fixed + choices)
        xp_row = experience.get(level, ())
        xp = xp_row[difficulty] if 0 <= difficulty < len(xp_row) else 0
        rows[ident] = prose(objective), prose(story), fixed, choices, max(0, money), spell, xp

    names = {ident: name for ident, name in sql(source, "item_template", "entry name") if ident in wanted_items}
    quote = lambda value: json.dumps(value, ensure_ascii=False)

    def items_lua(items):
        return "{" + ",".join(f"{{{ident},{count},{quote(names.get(ident, 'Item #' + str(ident)))}}}"
                              for ident, count in items) + "}"

    return {
        ident: f"{{{quote(objective)},{quote(story)},{items_lua(fixed)},{items_lua(choices)},{money},{spell},{xp}}}"
        for ident, (objective, story, fixed, choices, money, spell, xp) in rows.items()
        if objective or story or fixed or choices or money or spell or xp
    }


def write_chains(args, out, provider, maps=None, details_only=False):
    experience = {row[0]: row[1:] for row in maps.dbc("QuestXP")[0]} if maps else {}
    if not details_only:
        links = standard_chain_links(args.standard_source) if provider == "Standard" else (None, None)
        write_chain_pack(out, provider, dict(packaged_quests(out, provider)), *links)
    epoch_source = args.epoch_source if provider == "Epoch" else None
    write_chain_details(out, provider, lambda ids: chain_details(args.standard_source, ids, epoch_source, experience))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--client", type=Path)
    parser.add_argument("--standard-source", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--epoch-source", type=Path)
    parser.add_argument("--epoch-out", type=Path)
    parser.add_argument("--details-only", action="store_true")
    parser.add_argument("--chains-only", action="store_true", help="Generate quest chains and details from existing provider packs")
    parser.add_argument("--chain-details-only", action="store_true", help="Add quest details to existing chain indexes")
    args = parser.parse_args()
    if args.epoch_source and args.epoch_out is None:
        parser.error("--epoch-source requires a separate --epoch-out for the local data pack")
    if args.chain_details_only and args.epoch_out and not args.epoch_source:
        parser.error("Epoch quest details require --epoch-source")
    if args.chains_only or args.chain_details_only:
        maps = Maps(args.client) if args.client else None
        write_chains(args, args.out, "Standard", maps, args.chain_details_only)
        if args.epoch_out:
            if args.epoch_source:
                write_chains(args, args.epoch_out, "Epoch", maps, args.chain_details_only)
            else:
                write_chain_pack(args.epoch_out, "Epoch", dict(packaged_quests(args.epoch_out, "Epoch")))
        return
    if not args.client:
        parser.error("--client is required to build quest map data")
    maps = Maps(args.client)
    if args.details_only:
        write_dungeon_details(args.standard_source, args.out, "Standard", maps)
        if args.epoch_source:
            write_dungeon_details(args.standard_source, args.epoch_out, "Epoch", maps, args.epoch_source)
        return
    base = standard(args.standard_source, maps)
    labels = objective_texts(args.standard_source)
    built = encode(base, maps, labels | dialogue_objective_texts(base))
    assert 76 in built[0] and 11613 in built[0] and 12847 in built[0]
    rev = (args.standard_source / "azerothcore-revision.txt").read_text().strip()
    write_pack(args.out, "Standard", built, precise_spawns(base), base[4], base[5], maps, {
        "source": "https://github.com/azerothcore/azerothcore-wotlk/tree/" + rev,
        "inputs": {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(args.standard_source.glob("*.sql"))},
        "map_inputs": maps.dbc_hashes,
    }, quest_categories(base, maps), dungeon_starters(base, maps), license_file=args.standard_source / "AZEROTHCORE-LICENSE")
    write_dungeon_details(args.standard_source, args.out, "Standard", maps)
    write_chains(args, args.out, "Standard", maps)
    if args.epoch_source:
        maps = Maps(args.client, custom=True)
        epoch_data = epoch(args.epoch_source, maps, *standard(args.standard_source, maps))
        labels[26561, "U", 45563] = "Fireplume spotted"
        override = encode(epoch_data, maps, labels | dialogue_objective_texts(epoch_data))
        assert 76 in override[0] and override[0][76] != built[0][76]
        write_pack(args.epoch_out, "Epoch", override, precise_spawns(epoch_data), epoch_data[4], epoch_data[5], maps, {
            "source": "https://github.com/Bennylavaa/pfQuest-epoch", "built_for": "local use",
            "map_inputs": maps.dbc_hashes,
            "inputs": {p.relative_to(args.epoch_source).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                       for p in sorted(args.epoch_source.rglob("*.lua")) if p.name == "overwrites.lua" or p.parent.name in ("db", "enUS")},
        }, quest_categories(epoch_data, maps), dungeon_starters(epoch_data, maps), license_file=args.standard_source / "AZEROTHCORE-LICENSE")
        write_dungeon_details(args.standard_source, args.epoch_out, "Epoch", maps, args.epoch_source)
        write_chains(args, args.epoch_out, "Epoch", maps)
        notice = args.epoch_source / "LICENSE"
        if not notice.is_file():
            notice = args.standard_source / "PFQUEST-EPOCH-LICENSE"
        if notice.is_file():
            shutil.copy2(notice, args.epoch_out / "StormUIQuestDataEpoch/LICENSE-EPOCH.txt")


if __name__ == "__main__":
    main()
