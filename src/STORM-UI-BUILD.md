# Build Storm UI

The source archive stores the build inputs under `src`. To reproduce the
Epoch Reborn release with the bundled data and baseline defaults, run these
commands from that directory. Choose an empty output directory.

```powershell
uv run --python 3.12 --with lupa==2.8 python build-epoch-mods.py --baseline --local-data --output-dir staging-reborn
uv run --python 3.12 --with lupa==2.8 python run-regressions.py staging-reborn
uv run --python 3.12 --with lupa==2.8 python validate-public-storm-ui.py --reborn staging-reborn
```

To build the smaller runtime without the optional data packs, use the
public preset.

```powershell
uv run --python 3.12 python build-epoch-mods.py --public
uv run --python 3.12 --with lupa==2.8 python validate-public-storm-ui.py staging-public
```

`staging-public` contains the addon directories that go under
`Interface/AddOns`. Choose an empty folder with `--output-dir` for
another build. The compiler uses source files within this checkout and
generates the status bar, shield, and spell effect artwork.

## Local data

The generators take a local 3.3.5a client and the relevant permitted
upstream sources. Generate only the features you use, then run
`python build-epoch-mods.py --local-data` to build the portable runtimes
with the generated data present in the checkout.

| Feature | Local inputs and generator |
| --- | --- |
| Quest overlays, NPC locations, quest chains | `build-quest-data.py` accepts the client, pinned AzerothCore SQL with its license, and a `--out quest-data-packs` destination. The optional Epoch input uses `--epoch-source` and `--epoch-out quest-data-local`. The local-data build includes the Epoch folders when they are present. |
| Dungeon Loot | `build-dungeon-loot-data.py` accepts pinned Wrath and Epoch AtlasLoot checkouts and a local client. It generates the map index and the matching item packs. |
| Profession catalogue, future ranks, and smart mouseover casting | `export-profession-data.py`, `export-spell-ranks.py`, and `export-mouseover-targets.py` read local client tables. The profession exporter also takes a directory with the pinned Wrath SQL reference. |
| Disenchant outcomes | `export-disenchant-data.py` uses a pinned AzerothCore snapshot. Generate into `disenchant-data-local` to stage the optional pack with `--local-data`. [Data setup and provenance](DISENCHANT-DATA.md) |
| Extended search and ring spell colors | `export-spell-catalogue.py` and `export-radial-spell-schools.py` use local client tables. |

Run the generators with their listed arguments using Python 3.12. The
quest and loot generators require `lupa==2.8` and `mpyq`. Keep the
notices provided by the input sources and generated packs.

The Reborn source ZIP already includes the inputs required to
rebuild its installer. From the extracted `src` directory, run
`uv run --python 3.12 python build-epoch-mods.py --local-data --baseline`.

Check the full Reborn build and run the regression suite from `src`.

```powershell
uv run --python 3.12 --with lupa==2.8 python validate-public-storm-ui.py --reborn staging-local-data
uv run --python 3.12 --with lupa==2.8 python run-regressions.py staging-local-data
```
