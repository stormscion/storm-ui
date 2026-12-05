"""Build opt-in Storm UI tracking overlays from the same maps as Questing."""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import runpy
import shutil

from lupa.lua51 import LuaRuntime


ROOT = Path(__file__).resolve().parent
QUEST = runpy.run_path(str(ROOT / "build-quest-data.py"))
TYPES = ("rares", "chests", "herbs", "mines", "fish", "flight", "innkeeper", "repair", "banker",
         "auctioneer", "mailbox", "vendor", "stablemaster", "spirithealer", "battlemaster", "meetingstone")
PARENT_REGIONS = {"Azeroth": "Eastern", "Kalimdor": "Kalimdor", "Expansion01": "Outland", "Northrend": "Northrend"}


def read_meta(files):
    lua = LuaRuntime(encoding=None)
    lua.execute(b"store={pfDB={}};function read(text) return setfenv(assert(loadstring(text)),store)()end")
    categories = {name: {} for name in TYPES}
    for path, slot in files:
        lua.globals().read(path.read_bytes())
        data = lua.globals().store[b"pfDB"][slot.encode()]
        for name in TYPES:
            if values := data[name.encode()]:
                categories[name].update({int(ident): value.decode() if isinstance(value, bytes) else value
                                         for ident, value in values.items()})
    return categories


def supplement_objects(categories, source, maps):
    locks = {row[0]: row for row in maps.dbc("Lock")[0]}
    for ident, kind, lock_id in QUEST["sql"](source, "gameobject_template", "entry type Data0"):
        if kind == 25:
            categories["fish"].setdefault(-ident, 0)
        if kind != 3 or lock_id not in locks:
            continue
        row = locks[lock_id]
        for key_type, method, skill in zip(row[1:9], row[9:17], row[17:25]):
            if key_type != 2:
                continue
            if method in (2, 3):
                categories["herbs" if method == 2 else "mines"].setdefault(-ident, skill)
            elif method == 1 and -ident in categories["chests"]:
                categories["chests"][-ident] = max(categories["chests"][-ident], skill)


def index_entities(entities):
    result = {}
    for (kind, ident), coords in entities.items():
        if kind not in ("U", "O") or not coords:
            continue
        zones = defaultdict(list)
        for token, x, y in sorted(set(coords)):
            zones[token].append(f"{16384*x+y:07x}")
        result[ident if kind == "U" else -ident] = {token: "".join(points) for token, points in zones.items()}
    return result


def write_overlay(out, provider, category, zones):
    parent = f"StormUIQuestData{provider}"
    name = parent + "Track" + category[0].upper() + category[1:]
    folder = out / name
    folder.mkdir(parents=True, exist_ok=True)
    (folder / (name + ".toc")).write_text(
        f"## Interface: 30300\n## Title: Storm UI Tracking - {provider} {category}\n"
        f"## Version: 1\n## LoadOnDemand: 1\n## Dependencies: {parent}\nData.lua\n", encoding="utf-8")
    dump = lambda value: json.dumps(value, ensure_ascii=False)
    records = "".join(f"[{dump(token)}]={dump(chr(10).join(rows))},\n" for token, rows in sorted(zones.items()))
    (folder / "Data.lua").write_text(
        f"EpochModsStormscion.QuestTracking.Register({dump(provider)},{dump(category)},{{\n{records}}})\n",
        encoding="utf-8")


def build(out, provider, dataset, categories, maps, inputs):
    _, names, entities, _, stats, _ = dataset
    locations = index_entities(entities)
    zones_by_search_region = defaultdict(lambda: defaultdict(list))

    def record(ident, condition, coordinates):
        kind = "U" if ident > 0 else "O"
        name = names.get((kind, abs(ident)), "")
        if not name:
            return
        low, high, rank = stats.get(ident, (0, 0, 0))
        return f"{ident}|{name}|{condition}|{low}|{high}|{rank}|{coordinates}"

    for ident, zones in sorted(locations.items()):
        for token, coordinates in zones.items():
            parent = maps.projections.get(token, (None,))[0]
            region = PARENT_REGIONS.get(parent) or maps.region(token)
            row = record(ident, "", coordinates)
            if row:
                zones_by_search_region[region][token].append(row)
    for region, zones in sorted(zones_by_search_region.items()):
        write_overlay(out, provider, "search" + region, zones)

    # Rank data also supplies expansion and Epoch rares absent from the curated list.
    for ident, (_, _, rank) in stats.items():
        if rank in (2, 4):
            categories["rares"][ident] = 0
    counts = {}
    for category, tracked in categories.items():
        zones = defaultdict(list)
        for ident, condition in sorted(tracked.items()):
            if category == "rares" and (ident not in stats or stats[ident][2] not in (2, 4)):
                continue
            for token, coordinates in locations.get(ident, {}).items():
                row = record(ident, condition, coordinates)
                if row:
                    zones[token].append(row)
        write_overlay(out, provider, category, zones)
        counts[category] = sum(map(len, zones.values()))

    parent = out / f"StormUIQuestData{provider}"
    shutil.copy2(inputs[0][0].parent / "PFQUEST-META-LICENSE", parent / "LICENSE-TRACKING.txt")
    manifest = {"inputs": {path.name: hashlib.sha256(path.read_bytes()).hexdigest() for path, _ in inputs},
                "dbc_inputs": maps.dbc_hashes, "entity_zone_counts": counts}
    (parent / "TRACKING-PROVENANCE.json").write_text(json.dumps(manifest, indent=2)+"\n", encoding="utf-8")
    print(f"{provider}: {len(counts)} tracking categories, {sum(counts.values())} entity-zone records, "
          f"{len(zones_by_search_region)} search shards", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--client", type=Path, required=True)
    parser.add_argument("--standard-source", type=Path, default=ROOT / "quest-data-source")
    parser.add_argument("--out", type=Path, default=ROOT / "quest-data-packs")
    parser.add_argument("--epoch-source", type=Path)
    parser.add_argument("--epoch-out", type=Path, default=ROOT / "quest-data-local")
    args = parser.parse_args()
    inputs = [(args.standard_source / "pfquest-meta.lua", "meta"),
              (args.standard_source / "pfquest-meta-tbc.lua", "meta-tbc")]
    for provider, out in [("Standard", args.out)] + ([("Epoch", args.epoch_out)] if args.epoch_source else []):
        custom = provider == "Epoch"
        maps = QUEST["Maps"](args.client, custom=custom)
        dataset = QUEST["standard"](args.standard_source, maps)
        meta = inputs
        if custom:
            dataset = QUEST["epoch"](args.epoch_source, maps, *dataset)
            meta = inputs + [(args.epoch_source / "db/meta-epoch.lua", "meta-epoch")]
        categories = read_meta(meta)
        supplement_objects(categories, args.standard_source, maps)
        build(out, provider, dataset, categories, maps, meta)


if __name__ == "__main__":
    main()
