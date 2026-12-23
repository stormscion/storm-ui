"""Run the Storm UI fixtures in isolated Lua 5.1 processes against a staged build."""
import argparse
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parent


def cases(test, stage):
    host = stage / "EpochModsStormscion"
    resource = host / "CPAResources.lua"
    if test.stem == "test-cpa-resource":
        yield [resource]
        modes = set(re.findall(r"arg\[2\]=='(--[\w-]+)'", test.read_text(encoding="utf-8")))
        for mode in sorted(modes - {"--export"}):
            yield [resource, mode]
    elif test.stem in {"test-storm-shield", "test-resource-editor"}:
        yield [resource, host / "CPAShield.lua", stage / "StormUIShieldRuntime/Engine.lua"]
    else:
        yield []
        if test.stem.startswith("test-storm-gear-rack-"):
            yield [stage]
        if test.stem == "test-healing-provider-owned":
            yield ["native"]
        if test.stem == "test-disenchant" and (stage / "StormUIDisenchantDataWrath").is_dir():
            yield [stage / "StormUIDisenchantDataWrath/Data.lua"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", type=Path)
    stage = parser.parse_args().stage.resolve(strict=True)
    failed = total = 0
    for test in sorted(ROOT.glob("test-*.lua")):
        # The owned shield test imports the legacy shield harness as fixture data.
        if test.stem.endswith("-fixture") or test.stem == "test-cpa-shield":
            continue
        for args in cases(test, stage):
            total += 1
            print(test.name, *args, flush=True)
            result = subprocess.run([sys.executable, ROOT / "run-lua51.py", test, *args], cwd=ROOT)
            failed += result.returncode != 0
    print(f"{total} cases, {failed} failures")
    return int(bool(failed))


if __name__ == "__main__":
    sys.exit(main())
