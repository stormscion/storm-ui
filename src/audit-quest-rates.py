"""Read the shipped rate coverage and optionally compare its pinned Epoch inputs."""

import argparse
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path
import runpy

from lupa.lua51 import LuaRuntime


HERE = Path(__file__).resolve().parent


def epoch_evidence(source, provenance):
    for name, expected in json.loads(provenance.read_text(encoding="utf-8"))["inputs"].items():
        if hashlib.sha256((source / name).read_bytes()).hexdigest() != expected:
            raise ValueError(f"Epoch input hash differs: {name}")
    builder = runpy.run_path(str(HERE / "build-quest-data.py"))
    db, _ = builder["load_epoch_data"](source)
    return {item: builder["source_rates"](builder["epoch_item_sources"](row))
            for item, row in db[b"items"][b"data-epoch"].items()}


def audit(pack, provider, evidence):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("EpochModsStormscion={}")
    lua.execute((HERE / "epoch-mods-quest-data.lua").read_bytes())
    lua.execute((HERE / "epoch-mods-quest-model.lua").read_bytes())
    base = f"StormUIQuestData{provider}"
    directory = lua.execute("""
        local root,provider,base=...
        local D=EpochModsStormscion.QuestData
        dofile(root..'/'..base..'/Directory.lua')
        D.provider=provider;D.selected=D.directories[provider]
        return D.selected
    """, pack.as_posix(), provider, base)
    dofile = lua.globals().dofile
    for addon in set(directory.index.values()) | set(directory.spawns.values()):
        dofile((pack / addon / "Data.lua").as_posix())
    data = lua.globals().EpochModsStormscion.QuestData
    display = lua.globals().EpochModsStormscion.QuestModel.DropChance
    exact = defaultdict(set)
    for zone in data.spawns[provider].values():
        for key, links in zone.items():
            if not key.startswith("I"):
                continue
            for link in links.split(";"):
                source, _, rate = link.partition(",")
                exact[int(key[1:]), source[0], int(source[1:])].add(float(rate) if rate else None)
    counts, pairs, candidates = Counter(), defaultdict(set), {}
    objective_items = set()
    slots = lua.eval("function(points) local t={} for slot in points:gmatch('@(%d+)')do t[tonumber(slot)]=true end return t end")
    for quest_id in directory.index.keys():
        for ref in data.Quest(quest_id).refs.values():
            if (ref.role, ref.kind) != ("A", "I"):
                continue
            objective_items.add(ref.id)
            counts["item objectives"] += 1
            sources, pinned = {}, slots(ref.points)
            for index, source in (data.Sources(ref) or {}).items():
                if source.kind in ("U", "O"):
                    key = (source.kind, source.id)
                    sources[key] = sources.get(key, False) or bool(pinned[index])
            for npc in ref.units.split(",") if ref.units else ():
                sources.setdefault(("U", int(npc)), False)
            has_npc = shows_npc = shows_drop = has_known = False
            for (kind, ident), pin in sources.items():
                pair = ref.id, kind, ident
                rate, _, conflict = data.SourceRate(ref, kind, ident)
                counts["source rows without sampled pins"] += not pin
                counts["conflicting packed source rows"] += bool(conflict)
                has_known |= rate is not None and 0 < rate <= 100
                if kind == "U":
                    counts["NPC source rows"] += 1
                    counts["NPC source rows without sampled pins"] += not pin
                    counts["NPC source rows with displayable rates and no sampled pin"] += not pin and bool(display(rate))
                    counts["NPC source rows with unknown rates"] += rate is None or not 0 < rate <= 100
                    has_npc = True
                    shows_npc |= bool(display(rate))
                    pairs[pair].add(rate)
                    verified = evidence.get(ref.id, {}).get((kind, ident))
                    if (rate is None and not conflict and verified and
                            exact.get(pair, {verified}) <= {None, verified}):
                        candidates[pair] = verified
                shows_drop |= bool(display(rate))
            counts["item objectives without an NPC source"] += not has_npc
            counts["item objectives with an NPC rate to display"] += shows_npc
            counts["item objectives with an NPC or object rate to display"] += shows_drop
            counts["item objectives without any known NPC or object rate"] += not has_known
    unknown = {pair for pair, values in pairs.items() if not any(rate and 0 < rate <= 100 for rate in values)}
    counts["item objectives with an NPC source"] = counts["item objectives"] - counts["item objectives without an NPC source"]
    counts["unique item and NPC pairs"] = len(pairs)
    counts["unique item and NPC pairs with unknown rates"] = len(unknown)
    counts["unknown NPC pairs with a nonblank exact-map rate"] = sum(any(exact.get(pair, ())) for pair in unknown)
    counts["NPC pairs missing from objective lookup with a nonblank exact-map rate"] = sum(
        kind == "U" and item in objective_items and (item, kind, ident) not in pairs and any(rates)
        for (item, kind, ident), rates in exact.items())
    counts["verified Epoch NPC pairs with a rate missing from objective lookup"] = sum(
        kind == "U" and rate > 0 and (item, kind, ident) not in pairs
        for item in objective_items for (kind, ident), rate in evidence.get(item, {}).items())
    counts["unique NPC pairs with disagreement across objective or map rows"] = sum(
        len(rates | exact.get(pair, set())) > 1 for pair, rates in pairs.items())
    changes = {}
    for (item, kind, ident), rates in pairs.items():
        raw = evidence.get(item, {}).get((kind, ident))
        if raw is not None and any(display(rate) != display(raw) for rate in rates):
            changes[item, kind, ident] = raw, rates
    counts["NPC pairs whose packed percentage differs from the verified input"] = len(changes)
    counts["verified Epoch recovery candidates"] = sum(pair in unknown for pair in candidates)
    for label, count in counts.items():
        print(f"{count:>7,}  {label}")
    for pair in sorted(unknown & candidates.keys()):
        print(f"  candidate {pair}: {candidates[pair]}%")
    for pair, (raw, rates) in sorted(changes.items()):
        print(f"  percentage differs {pair}: {raw}% raw, {rates} packed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--epoch-source", type=Path)
    args = parser.parse_args()
    pack = HERE / "quest-data-local"
    provenance = pack / "StormUIQuestDataEpoch/PROVENANCE.json"
    evidence = epoch_evidence(args.epoch_source, provenance) if args.epoch_source else {}
    print("Epoch rate audit" + (" with hash-verified inputs" if args.epoch_source else " (packed data only)"))
    audit(pack, "Epoch", evidence)
