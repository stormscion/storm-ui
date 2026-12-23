"""Compose the host's Resources lanes and shield integration for either runtime."""
from pathlib import Path
import shutil


ROOT = Path(__file__).resolve().parent


def write_host(stage_root):
    out = Path(stage_root) / "EpochModsStormscion"
    out.mkdir(parents=True, exist_ok=True)
    chunks = (
        "cpa-shield-host.lua", "cpa-timer-lanes.lua", "cpa-resource-lane-editor.lua", "cpa-timer-playlists.lua",
        "cpa-resource-swings.lua", "cpa-resource-lane-layout.lua", "cpa-resource-swing-effects.lua",
        "cpa-resource-duration-icons.lua", "cpa-resource-readouts.lua", "cpa-resource-combo.lua", "cpa-merged-shield.lua",
        "cpa-shield-warning.lua", "cpa-resource-controls.lua", "cpa-resource-native-cast.lua",
    )
    (out / "CPAShield.lua").write_text(
        "\n".join((ROOT / name).read_text(encoding="utf-8") for name in chunks), encoding="utf-8"
    )
    shutil.copy2(ROOT / "cpa-horizontal-timers.lua", out / "HorizontalBars.lua")
