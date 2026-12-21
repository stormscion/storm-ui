# Quest coverage checks

Run these from `src` after changing a quest pack, the map model or the objective parser.

```powershell
uv run --python 3.12 --with lupa==2.8 python run-lua51.py test-quest-corpus.lua "$env:TEMP/StormUI-objectives.tsv"
uv run --python 3.12 --with lupa==2.8 python run-lua51.py test-quest-objective-classification.lua
uv run --python 3.12 --with lupa==2.8 python run-lua51.py test-quest-instance-index.lua
uv run --python 3.12 --with lupa==2.8 python run-lua51.py test-quest-conversations.lua
```

The regression runner includes all four tests. The optional TSV comes from the first command. The audit runs outside WoW and uses the same Lua data decoder and snapshot code that feed the world map and minimap. It also checks Standard when its directory is installed.

## Review each data update

1. Compare TSV rows by provider, quest, target and label. Inspect new or changed symbols. Check the **review** column for dialogue, item, exploration or proxy clues on a sword. A summary can mention returning to a different NPC, so treat these as leads.
2. The test completes each uniquely labelled step in isolation. A missing initial marker, stale marker, disappearing sibling or changed reference icon fails the test. These simulated lines use packaged labels. Verify real counter wording in the client for unusual quests.
3. For repeated or unnamed credits, look for a reliable native label or target ID. Several entrances can share one exploration goal. Never infer separate credit from their order in a data shard. Keep uncertain objectives visible until stronger evidence arrives.
4. Prefer a rule that also passes a mixed kill and interaction quest. Add a wording variant, a negative example and a partial completion to the classification test. Reserve provider-specific exceptions for verified credit targets whose names differ from the instructions. Add the reviewed examples to the corpus expectations.
5. Check instance membership per quest step. Include confirmed starters and objectives in separate instances. Exclude nearby camps, unlock destinations and unrelated steps. Test both factions and locked prerequisites.

## In-game checks

- **No One Drinks For Free** should show four conversations. Complete them out of order. Check the world map, minimap and NPC badges after each one.
- **Jasperlode Mine** has two trigger locations. Explore the mine before finishing the kobolds. Check that the mining area markers disappear while unfinished kills remain.
- At an NPC offering a new quest, check a ready turn-in first, then one pending dialogue. Multiple dialogue options should wait for a choice. Hold Shift to choose manually.
- Verify one genuine kill, one item applied to a living target and an item used after a kill. Check a crowded quest hub at two zoom levels and confirm a ready hand-in remains accessible.
