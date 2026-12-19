# Project Epoch Reborn data

Storm UI's MIT license covers its original code. Each data pack retains
its own license notices and provenance.

- The Epoch quest and tracking tables are converted from pfQuest-epoch
  with redistribution permission for this release. [pfQuest-epoch](https://github.com/Bennylavaa/pfQuest-epoch)
- The standard quests use AzerothCore data. The tracking pack also
  includes data derived from pfQuest. [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk)
- The load-on-demand disenchant tables use the pinned AzerothCore Wrath
  reference. Reborn outcomes can differ. See the [data notes](src/DISENCHANT-DATA.md)
  and the pack's license and source hashes.
- Dungeon loot and instance indexes use AtlasLoot data and client tables.
  The Epoch snapshot covers 21 of 27 indexed instances. [AtlasLoot for Project Epoch](https://github.com/reneas/AtlasLootProjectEpoch)

The pack folders contain the exact notices and source identifiers. The
source ZIP includes the generators and inputs needed to reproduce the
installer. From its `src` folder, run
`uv run --python 3.12 python build-epoch-mods.py --local-data --baseline`.
