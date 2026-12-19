"""Check the portable install tree with the original client's Lua version."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import xml.etree.ElementTree as ET

from lupa.lua51 import LUA_VERSION, LuaRuntime


HOST = "EpochModsStormscion"
REQUIRED = {"StormUIGearRack", "StormUIGearRackOptions", "StormUIShieldRuntime", "StormUIQuesting",
            "StormUIGroupFrames", "StormUICombatMeter", "StormUICombatText", HOST}
DATA_PREFIXES = ("StormUIQuestData", "StormUIDungeonLootData")
DATA_MODULES = {"StormUIDungeonLootMap", "StormUIProfessionData", "StormUISpellRanks", "StormUIMouseoverData",
                "StormUIDisenchantDataWrath"}
FORBIDDEN = {"wtf", "savedvariables", "libhealcomm-4.0", "itemrack.lua", "itemrackoptions.lua",
             "alertsframe.xml", "truewowhealprediction.lua", "minimalist.tga", "bantobar.tga", "litestep.tga"}


def validate(stage, reborn=False):
    folders = {path.name for path in stage.iterdir() if path.is_dir()}
    if not REQUIRED <= folders:
        raise ValueError(f"Missing public runtimes: {', '.join(sorted(REQUIRED - folders))}")
    if reborn:
        expected = DATA_MODULES | {"StormUIQuestDataEpoch", "StormUIQuestDataEpochChains",
                                   "StormUIQuestDataEpochChainDetails",
                                   "StormUIDungeonLootDataEpoch", "StormUIDungeonLootDataWrath"}
        expected.update(toc.stem for toc in (Path(__file__).parent / "quest-data-local").glob("StormUIQuestDataEpoch*/*.toc"))
        if expected - folders:
            raise ValueError(f"Missing Reborn packs: {sorted(expected - folders)}")
    elif any(name.startswith(DATA_PREFIXES) or name in DATA_MODULES for name in folders):
        raise ValueError("Client or external data pack was included in the public build.")
    if LUA_VERSION != (5, 1):
        raise ValueError(f"Expected Lua 5.1, received {LUA_VERSION}.")
    compile_file = LuaRuntime().eval("function(path) local chunk, err = loadfile(path); assert(chunk, err) end")
    hashes = {}
    lua_count = 0
    for path in sorted(stage.rglob("*")):
        relative = path.relative_to(stage).as_posix()
        parts = relative.lower().split("/")
        if path.is_symlink() or path.is_junction() or FORBIDDEN.intersection(parts) or path.suffix.lower() in {".wtf", ".bak"}:
            raise ValueError(f"Unexpected public build input: {relative}")
        if not path.is_file():
            continue
        hashes[relative] = hashlib.sha256(path.read_bytes()).hexdigest()
        if path.suffix == ".lua":
            compile_file(str(path))
            lua_count += 1
            text = path.read_text(encoding="utf-8-sig")
            fields = "bundledDefaults" if reborn else "bundledDefaults|SpellSearchRanges|EquipmentProcSpells|RadialSpellSchools"
            if re.search(rf"(?im)^\s*(?:E|EpochModsStormscion)\.({fields})\s*=", text):
                raise ValueError(f"Embedded personal or external data in {relative}.")
        elif path.suffix == ".xml":
            for element in ET.parse(path).iter():
                if element.tag.rsplit("}", 1)[-1] not in {"Script", "Include"} or "file" not in element.attrib:
                    continue
                ref = PurePosixPath(element.attrib["file"].replace("\\", "/"))
                if not (path.parent / ref).is_file():
                    raise ValueError(f"Missing XML script {ref} in {relative}.")
    for folder in sorted(folders):
        toc = stage / folder / f"{folder}.toc"
        lines = toc.read_text(encoding="utf-8-sig").splitlines()
        if "## Interface: 30300" not in lines:
            raise ValueError(f"Unexpected interface version in {folder}.")
        for line in lines:
            if line.startswith("## Dependencies:"):
                required = set(line.partition(":")[2].replace(",", " ").split())
                if not required <= folders:
                    raise ValueError(f"Missing public dependency for {folder}: {required - folders}")
            elif line.strip() and not line.lstrip().startswith("#"):
                if folder + "/" + line.strip().replace("\\", "/") not in hashes:
                    raise ValueError(f"Missing TOC entry in {folder}: {line}")
    return {"lua_5_1_files": lua_count, "addons": sorted(folders), "files": hashes}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", type=Path)
    parser.add_argument("--report", type=Path)
    parser.add_argument("--reborn", action="store_true", help="Require the full Reborn data packs.")
    args = parser.parse_args()
    report = validate(args.stage.resolve(), args.reborn)
    if args.report:
        args.report.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"PASS: {report['lua_5_1_files']} public Lua files, {len(report['addons'])} addon TOCs, "
          f"{len(report['files'])} files inventoried")
