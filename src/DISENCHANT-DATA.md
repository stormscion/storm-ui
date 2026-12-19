# Disenchant data and integration

## Local Wrath reference

The runtime is `epoch-mods-disenchant.lua`. Load it after `epoch-mods-tooltip-vendor.lua` and before `epoch-mods-interface-sections.lua`. The Tooltips settings pick up its off-by-default Ctrl toggle and reset handler. The runtime resolves the Market and Auction House APIs when used.

From `src`, generate the optional addon with Python 3.12. The source directory must hold the pinned AzerothCore `LICENSE` and the three SQL dumps in `data/sql/base/db_world`.

```text
uv run --python 3.12 python export-disenchant-data.py <azerothcore-snapshot> <output-directory>
```

Place the generated `StormUIDisenchantDataWrath` directory in `Interface/AddOns` for a local installation. For a staged `--local-data` build, use `disenchant-data-local` as the output directory. The TOC marks the pack as load-on-demand. Storm UI calls `LoadAddOn('StormUIDisenchantDataWrath')` on the first outcome lookup that needs the reference, including an eligible equipment tooltip while Ctrl is held. With a missing or disabled pack, the runtime reports unavailable data and skips further load attempts for that UI session. The pack directory contains `LICENSE.txt` and `SOURCE.json`, including the input hashes. The generator verifies the pinned inputs and runs offline.

- The `item_template` join preserves item-specific loot mappings, including items that share class, quality, and item level but have different loot templates. Stock eligibility follows the weapon and armor class, quality, disenchant skill sentinel, and loot template checks in the pinned server code. [AzerothCore item schema](https://www.azerothcore.org/wiki/item_template) · [Pinned spell eligibility](https://github.com/azerothcore/azerothcore-wotlk/blob/4d9d1d4b5723e819c5c390f6ca1177283dbfb8e3/src/server/game/Spells/Spell.cpp#L6959-L6981)
- The extractor calculates group remainders, the chance of no materials, and each independent drop chance. Quantities in the source are uniform over the inclusive minimum and maximum at default server rates. The exporter leaves conditional, referenced, and other unsupported templates unresolved. These are AzerothCore's 3.3.5 reference values. [Pinned loot table](https://github.com/azerothcore/azerothcore-wotlk/blob/4d9d1d4b5723e819c5c390f6ca1177283dbfb8e3/data/sql/base/db_world/disenchant_loot_template.sql) · [Pinned loot rolls and quantities](https://github.com/azerothcore/azerothcore-wotlk/blob/4d9d1d4b5723e819c5c390f6ca1177283dbfb8e3/src/server/game/Loot/LootMgr.cpp)
- On Reborn, the estimate requires a stock item ID recorded against a Wrath client build and matching live class, quality, and item level. Gear without a matching stock record and stock-only eligibility exclusions stay unknown unless supported by Reborn evidence. Reborn's published information confirms custom enchanting and changes to individual disenchant tables. [Reborn professions](https://project-epoch.org/features/professions/) · [Reborn issue tracker](https://git.project-epoch.org/epoch-admin/bug-tracker/issues/12872)

## Runtime API

- `Lookup(item)` reports `available`, `ineligible`, or `unknown` for an item ID, link, or item reference. An item reference can carry already-known `classID`, `quality`, `itemLevel`, `vendor`, and `bindType` values. The lookup includes its source and any known provenance. Material outcomes include the chance as a fraction, an inclusive count range, and expected units per item.
- `Value(item)` returns nil for unresolved or ineligible items. Values are in copper. `gross` and `net` are complete expected material totals when the relevant quotes and fee are available. `knownGross` and `knownValue` are the gross and net subtotals supported by attributable, recent quotes. `missing`, `stale`, and `unverified` list the affected materials. The default maximum quote age is 24 hours. The result can include vendor value, a quote for the exact gear variant, and a margin against the direct AH quote when both net totals are available.
- The hover integration passes an exact ID or link and an already-known name to `E.MarketPrices.Get`. The shared store can use that name for cache lookups without requesting uncached material metadata.
- `Materials(item)` returns the materials as `{id,name,link}` records without reading market prices. `CollectMaterials(items)` deduplicates by material ID and returns the list plus a truncation flag. The limit is 24 distinct materials. `BagItems()` supplies the current carried bag links. A profession caller can supply the selected recipe's output link.
- Connect a Market or profession button's click handler to `QueueMaterialRefresh(items, label, callback)`. It uses `E.AuctionHouse.QueuePriceRefresh` and rejects an empty or over-limit selection. Ctrl and item hovers only read available data. No action casts Disenchant.

A local Reborn data provider with verified and permitted item-specific results can set `EpochModsStormscion.DisenchantDataReborn[itemID]` to a record containing `provenance`, `classID`, `quality`, and `itemLevel`. Supply `eligible=false` for a verified exclusion. For an outcome table, supply an `outcomes` array of records with `id`, `name`, `chance`, `min`, and `max`, with optional `link` and `group`. Include `noDrop` and `skill` when the evidence supports them. The repository includes no Reborn overrides.

## Verification

```text
uv run --python 3.12 --with lupa==2.8 python run-lua51.py test-disenchant.lua
uv run --python 3.12 --with lupa==2.8 python run-lua51.py test-disenchant.lua <output-directory>/StormUIDisenchantDataWrath/Data.lua
```

The first run exercises the lazy tooltip lookup and missing-pack behavior. The second verifies the generated TOC and uses the same lazy loading path to check template assignments, rare crystal chances, quantity ranges, an empty roll, and static exclusions.
