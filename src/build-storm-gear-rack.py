"""Stage only authored Storm UI Gear Rack sources."""

from pathlib import Path
import shutil


ROOT = Path(__file__).resolve().parent
LEGACY = {
    "StormUIGearRack": (
        "Brackets.tga", "ItemRack.lua", "ItemRack.xml", "ItemRackButtons.blp",
        "ItemRackButtons.lua", "ItemRackButtons.xml", "ItemRackEquip.lua",
        "ItemRackEvents.lua", "ItemRackGear.blp", "ItemRackIcon.blp", "ItemRackQueue.lua",
        "Lifecycle.lua",
    ),
    "StormUIGearRackOptions": (
        "ItemRackOptions.lua", "ItemRackOptions.xml", "ItemRackOptTabs.tga",
        "ItemRackScriptIcon.tga",
    ),
}


def build(output):
    packages = (
        (
            "StormUIGearRack",
            "Storm UI - Gear Rack",
            "EpochModsStormscion",
            "## SavedVariables: ItemRackSettings, ItemRackEvents, ItemRackItems\n"
            "## SavedVariablesPerCharacter: StormUIGearRackDB, ItemRackUser\n",
            (("gear-rack-owned-runtime.lua", "Runtime.lua"), ("gear-rack-owned-flyout.lua", "Flyout.lua")),
        ),
        (
            "StormUIGearRackOptions",
            "Storm UI - Gear Rack Editor",
            "EpochModsStormscion, StormUIGearRack",
            "",
            (("gear-rack-owned-editor.lua", "Editor.lua"),),
        ),
    )
    output = Path(output).resolve()
    for folder, title, dependencies, metadata, files in packages:
        package = output / folder
        package.mkdir(parents=True, exist_ok=True)
        if package.resolve() != package:
            raise ValueError(f"Refusing to write through a directory link: {package}")
        for obsolete in LEGACY[folder]:
            (package / obsolete).unlink(missing_ok=True)
        toc = (
            f"## Interface: 30300\n## Title: {title}\n## Author: Storm UI\n"
            f"## Dependencies: {dependencies}\n## LoadOnDemand: 1\n{metadata}"
        )
        for source, destination in files:
            shutil.copyfile(ROOT / source, package / destination)
            toc += destination + "\n"
        (package / (folder + ".toc")).write_text(toc, encoding="utf-8")


if __name__ == "__main__" or __name__ == "<run_path>":
    import sys

    build(Path(sys.argv[1]) if __name__ == "__main__" and len(sys.argv) > 1
          else globals().get("STAGE_ROOT", ROOT / "staging-companion"))
    print("Staged Storm UI Gear Rack and its load-on-demand editor")
