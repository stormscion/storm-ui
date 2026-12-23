# Storm UI

Storm UI is a modular addon for the original World of Warcraft: Wrath of
the Lich King 3.3.5a client (build 12340). Start with a preset, then
enable and arrange the modules you want to use.

<img src="docs/screenshots/combat-hud.png" alt="Storm UI combat HUD with player frames, resources and a target nameplate" width="560">

[See the illustrated feature overview](docs/overview.md)

## What's new in 9.9.2

- **Keep your bags organized.** One Bag groups your class's auto-buy
  reagents under **Consumables** in both bags and bank. Open the trash
  button's **My marks** list to remove saved sale and destruction rules,
  even for items you no longer carry.
- **Check a set before equipping it.** Gear Rack flags missing pieces,
  distinguishes spare copies and asks before equipping gear that would
  bind to your character. Set hotkeys use the same confirmation.
- **Compare prices and keep posting.** Hold **Alt** to compare unit,
  current stack and full stack prices. Hover the selected item in
  **Market → Sell** to inspect it. After a post, the item stays selected
  while you still have more to sell.
- **Tune your combat display.** Set trinket and action bar opacity
  independently from 0% to 100% outside combat. In **Resources → Combo
  points**, choose **Number in a circle** for a count that clears at zero.
- **Spot panel boundaries more easily.** Rounded gradient borders now
  separate sections in character stats, professions, settings and other
  panels. Right-clicking the minimap once again uses the game's controls.

[Try the new controls in-game](docs/roadmap.md#992--release-guide)

## What's new in 9.9.1

**One Bag now covers your bank.** Search a single grid, switch categories
and right-click a bank bag to replace it. Buy another slot from the header.

<img src="docs/screenshots/bank-991.png" alt="One Bag bank showing profession materials, bag slots and the purchase button" width="520">

- **Plan a dungeon run.** Open **Preparation** on the dungeon map to check
  quests and prerequisites. Party members who opt into sharing can compare
  their progress. After a pull, open **Encounter review → Summary** in the meter.
- **Compare gear.** In **Gear Rack → Item comparison**, choose a role and
  compare drops, rewards and bag items against worn gear or a saved set.
- **Shop for a recipe.** **Buy missing mats** saves a shopping list that
  counts bags, known mail and confirmed purchases in transit. Ctrl-click
  individual stacks or Shift-click a range and buy with one click per stack.
- **Customize your HUD.** Add a [StormBar progress line](docs/stormbar.md#progress-displays)
  for XP, rested XP or reputation. Try standalone resource readouts, adjust
  combo point spacing and keep a cast in place when another meter disappears.
- **Bind buffs and revisit settings.** In Bind Mode, assign keys to individual
  auto-buffs. Each key prioritizes its own buff before checking unbound ones.
  Type `/sui recent` to reopen settings you visited this session.

[Explore the changes and try them in-game](docs/roadmap.md#where-to-start)

## What's new in 9.0

**StormBar** puts frequently used controls and live readouts along any screen edge.
Open `/sui bar`, right-click the strip to add widgets, and drag them while
customizing. Try Compact, Normal or Full. The Enhanced preset starts with a
top bar. Existing profiles keep their current layout.

![StormBar in Tanaris showing performance, experience, Feral gear, location, gold, bags and time](docs/screenshots/stormbar-90.png)

[Customize StormBar](docs/stormbar.md) to hide or dim it in combat, replace
the minimap zone title, or show durability only below 20%.

- **Character sheet** — One Stats button switches to extended stats, including
  armor mitigation. Reopening the sheet restores the panel state.
- **Bags and loot** — New items glow within their slots. Arrange frames shows
  the bag outline. Junk-sale messages are opt-in under Bags → Sell junk.
- **Chat** — The native font-size menu replaces experimental chat scaling.
  Automatic NPC dialogue no longer prints a message on every interaction.

## Highlights from 8.5

**Use `/sui` for settings and `/suilayout` for layout sharing.** Update any
macros that use the old shortcuts.

<img src="docs/screenshots/cast-bar-85.png" alt="Healing Touch with a green cast bar, bright progress edge and 1.2 seconds remaining" width="500">

- **Follow group rolls.** See choices beside the roll prompt, scroll through
  class-colored names and keep your Need or Greed result until dismissed.
  Open **Loot rolls** from the minimap menu or type `/suirolls`.
- **Read a cast.** The Storm style integrates the spell icon, a bright
  progress edge and optional contextual colors. Both timeline layouts
  use smaller dark markers with gold centers.
- **Manage junk.** Alt-right-click toggles one mark. Auto-sell prioritizes
  eligible items with vendor value. **Right-clicking the trash button
  destroys eligible marked stacks too**, up to the per-stack limit.
  Left-click to review first. Conjured water can now be marked.
- **Find objectives.** Ready hand-ins take priority in crowded clusters.
  Quest pins brighten and enlarge on minimap hover. Dungeon and quest
  item lookups cover more chained objectives.
- **Edit gear and resources.** Gear Rack follows set changes from hotkeys
  and the minimap. Cast and swing bars work without a segmented bar.

## What's new in 8.4

- **Review a pull.** Open the meter menu for **Encounter review**.
  Compare incoming damage by player or spell and inspect deaths,
  interrupts and defensive casts in order.
- **Lead a group.** **Raid tools & defensives** shows observed cooldown
  estimates, native ready checks and target markers.
- **Plan a purchase.** Shopping counts items in your bags and known mail
  toward your target. Select stacks, review the total and click once per
  stack to buy. Hold **Alt** over an item to see its cached auction price.
- **Find an item.** Try `#bank #mats silk`, `#bags #spare` or `#set #blue`.
  Clear the search to restore every slot.
- **Get to a setting.** Use `/sui find mana`, right-click a result to save
  it, then type `/sui favorites`. Use `/sui sample` and `/sui diagnostics`
  to investigate performance.

[8.4 changes, design decisions and in-game checks](docs/8.4-review.md)

## What's new in 8.0

- **Read the fight.** Smart grouping keeps your target and focus separate
  and combines repeated debuffs on other enemies. Hover a grouped spell to
  see individual timers. The meter adds encounter history, interrupts and
  death recaps. Group frames support click casting.
- **Organize inventory.** One Bag gives bank storage its own categorized
  window. Compact headers and thin outlines separate categories. Selling
  leaves gaps so the next item stays under your cursor.
- **Learn and quest.** The spellbook combines bundled Reborn data with
  offers seen at class trainers. Ready hand-ins take priority in map
  clusters. Recipe tooltips use recorded inventory across characters.
- **Customize and share.** Adjust contrast, density and motion. Align and
  attach frames in Arrange mode. Use `/suilayout` to preview, import and
  undo visual layouts without sharing bindings or inventory.

See the [in-game review checklist](docs/overhaul-review.md). The supported
client remains Project Epoch Reborn on WoW 3.3.5a.

## What's new in 7.2

- **Arrange without the clutter.** Alt-click a frame or choose **Focus**.
  Use the frame picker to reach covered frames. **Show all** restores the
  other guides. Escape closes the current panel first, then leaves focus.
- **Fine-tune positions.** Select a frame, then use the arrow keys for one
  UI pixel or Shift and an arrow for ten. Dragging temporarily clears
  competing guides. Text fields keep normal keyboard control.
- **Make changes safely.** Bind Mode asks before replacing a shortcut.
  Hover a setup section to see which modules would change. Profile controls
  group everyday actions separately from restore and reset.
- **Preview a raid.** Try 10, 20, 25 or 40 players without changing the saved
  layout. Healing samples distinguish direct healing from healing over time.
- **Check recipes.** With the recipe catalogue enabled, open **Vendor recipes**
  to search the merchant's stock or filter by your professions. Bag and
  merchant tooltips explain recipe status.
- **Return to settings.** Right-click a search result to save it. Search
  for `favorites` to see saved results and right-click again to remove one.
- **Share a timer layout.** In **Spell Tracking â†’ Combat timers**, copy a code
  or paste one to review before applying. **Undo import** restores the last
  import in the current session. Codes include display modes, dimensions,
  limits and positions. They exclude equipment, key bindings and identities.

## Highlights from 7.1

**School colors** are on by default for your debuffs and enemy buffs.
Under **Spell Tracking â†’ Combat timers**, switch either group back to
its original color independently. The colors apply to bar fills, icon
borders and timeline markers. Enemy cooldowns keep their blue color.

| Setup | Combat timers | Other highlights |
| --- | --- | --- |
| Basic | Off | Native layout, search and chat copy |
| Balanced | Up to three of your debuffs on the current target | Target range, nearby alerts and automatic tank threat colors |
| Enhanced | Multi-target debuff timeline, enemy buff bars and estimated cooldown icons | Animated portraits, categorized bags and Gear Rack when available |

New layouts apply when you choose a setup. You can keep your current
layout and adjust individual timers instead.

## Highlights from 7.0

- **Combat timelines** show your debuffs, major enemy buffs and estimated
  enemy cooldowns. Choose Timeline, Timer bars or Icons for each group in
  **Spell Tracking â†’ Combat timers**.
- **Nearby targets** alerts you to tracked quest enemies, rares and hostile
  players. Manage watched and ignored names from the minimap menu.
- **One Bag categories** group equipment sets, quests, supplies and more
  without moving items. Gold badges highlight gear to review before selling.
- **Animated portraits, target range and tank threat colors** bring more
  combat information to unit frames and nameplates.

[Read the 7.0 release notes](https://github.com/stormscion/storm-ui/releases/tag/v7.0.0)

## Features

- Follow quest pins and objectives, open quest chains, and browse
  dungeon loot by boss, wing, or item.
- Customize party and raid frames, incoming healing and absorbs,
  action bars, and the combat HUD. Preview 20 raid members with
  different health and status effects. The healer preset uses compact
  tiles with health filling upward.
- Collect prices from auction searches, refresh selected items, and
  compare recipe costs with estimated sale proceeds. Enable the Ctrl
  disenchant tooltip for Wrath reference estimates where available.
- Track buffs, procs, cooldowns, damage, and healing. Configure alerts
  and group announcements for the spells you care about.
- Search unified bags, sort the bank, and configure merchant repairs,
  junk sales, and reagent restocking. Save gear sets and key bindings.
- See how the layout editor and hidden action slots work in
  [Arrange Frames and Bind Mode](docs/overview.md#arrange-frames-and-bind-mode).

## Install

Download the install ZIP from the [Storm UI releases page](https://github.com/stormscion/storm-ui/releases/latest).

1. Extract the addon folders from the install ZIP into `Interface/AddOns`.
2. Restart WoW and enable Storm UI on the character selection screen.
3. Open `/sui` in-game and choose a setup.

| Setup | Starting layout |
| --- | --- |
| Basic | Blizzard layout with bag and quest-log search, map coordinates, and chat shortcuts. |
| Balanced | Blizzard action bars and aura rows with class trackers, cooldown numbers, and combat alerts. |
| Enhanced | Custom action bars, expanded unit frames, Resources, unified bags, group tools, and the party and raid Combat Meter. |

Use **Arrange frames** to move and resize supported frames. Configure or
enable individual modules from the Storm UI sidebar.

## Client and game data

Project Epoch Reborn is the current test realm. Quest locations, dungeon
loot, profession recipes, and spell tables are specific to their data and
client version. The addon activates those features when it finds the
matching data packs.

The Project Epoch Reborn release includes the quest and tracking packs,
dungeon loot, and client-derived tables. The Epoch loot snapshot has
entries for 21 of 27 indexed instances.

For a clean upgrade from v6.4.8 on Reborn, move the old
`StormUIQuestDataStandard*` folders out of `Interface/AddOns` before
restarting. The Reborn installer includes the Epoch quest provider.

## Source and license

Storm UI's original code is available under the [MIT License](LICENSE).
Bundled artwork, fonts, and data carry their own notices. Build and data
instructions are in `src/STORM-UI-BUILD.md` in the source ZIP.
