# Storm UI feature overview

[Back to installation and client support](../README.md)

**New in 8.4** · [Encounter review, raid tools, shopping targets, storage filters and diagnostics](8.4-review.md)

[Questing](#questing-and-maps) · [Quest chains](#quest-chains) ·
[Dungeon Loot](#dungeon-loot) · [Group Frames](#party-and-raid-frames) ·
[Spell Tracking and Alerts](#spell-tracking-cooldowns-and-alerts) ·
[Bags and automation](#bags-bank-and-merchant-automation) ·
[Arrange Frames and Bind Mode](#arrange-frames-and-bind-mode)

## New in 8.0

Open **General → Readability** for compact settings, contrast and reduced
motion. Use **Arrange frames → Layout options** for alignment, attachment
and visibility controls. Enter `/suilayout` to share a module or layout.
Review the changes before applying them. Equipment, automation and key
bindings stay local.

In combat, try **Smart grouping** on the debuff timeline. The **Others**
row groups repeated effects by spell and shows the earliest expiry. Hover
an icon for each target's remaining time. After a pull, check **Interrupts**
or **Death recap** on the damage meter.

One Bag now includes a separate bank view with shared category settings.
Right-click the category control for layout options. The display remembers
item positions during sales and transfers without physically sorting stacks.

## Questing and maps

- See quest starters, objectives, and turn-ins on the world map and
  minimap. Hover over a pin for the quest level, giver, and current
  objective count. Item objectives can show the source and its drop
  chance when known.
- Click an objective to focus its locations. Nearby pins can cluster
  into one marker, with a list you can expand when several quests share
  the same spot.
- Filter low-level and PvP quests, or Shift-click a quest pin to hide
  that quest. Remove entries from the persistent ignore list in
  **Questing** settings.
- Search the quest log and use the map's **Watched quests** list to
  follow active objectives. Optional tracking layers cover rares,
  gathering points, services, and Epoch coins.

![Badlands map with quest objectives and a quest tooltip](screenshots/quest-map.png)

<img src="screenshots/quest-minimap.png" alt="Pearl Diving objective, rare enemy, and drop chance on a minimap tooltip" width="475">

## Quest chains

Open a chain from the quest log to see completed steps, your current
step, and what follows. The chain distinguishes a quest that's ready to
turn in from one you've already turned in. Select a step to read its
objectives and description. Hover over objective items and rewards for
their tooltips when the quest data is available. **Back** returns to the
chain without closing the quest log.

<img src="screenshots/quest-chain-list.png" alt="Encrypted Letter chain with completed steps, a step ready to turn in, and later quests" width="380">
<img src="screenshots/quest-chain.png" alt="The Tower of Althalaxx quest-chain detail with objectives and rewards" width="380">

## Dungeon Loot

Select a dungeon on the world map and open **Loot**. While you're inside
an instance, **Loot** opens that instance's table directly. Browse by
boss or wing, search for an item by name, and hover over an item for
its stats and drop chance. Where the dataset includes multiple modes,
switch difficulty or raid size to see the corresponding drops.

The Reborn release includes data for 21 of the 27 indexed Epoch instances.

## Combat HUD and meter

Arrange action bars, unit frames, cast and swing timers, and Resources
around your character. Show health and class power as segmented meters
or continuous bars. Nameplates can show quest objectives, raid marks,
and combo points on your target.

If you reach full health and your health meter hides mid-cast, the cast bar
keeps its position and curve until the cast ends, in either lane layout.

<img src="screenshots/combat-hud.png" alt="Combat HUD showing class resources, unit frames, and combo points" width="560">

**Combat Meter** records damage and healing by pull, boss encounter, or
dungeon run. Check totals, rates, or each player's share. Right-click a
player to see their top sources and biggest hit or heal. The meter can
fade out of combat, reveal its header on hover, and report the top five
to group chat. The Arrange Frames preview below uses sample data.

<img src="screenshots/combat-meter.png" alt="Combat Meter preview with three class-colored damage rows" width="560">

## Party and raid frames

Arrange the party and raid layouts independently in **Group Frames**.
Preview 10, 20, 25 or 40 players to check how the layout fits on screen.
The preview size does not change your real roster.
Adjust frame size and spacing, health text, and out-of-range opacity.
Show role and leader badges, tracked buffs and debuffs, and power bars
alongside health.

<img src="screenshots/party-frames.png" alt="Live party frames with class-colored health bars, power bars, aura icons, and a group buff coverage tooltip" width="820">

**Healing & Absorbs** controls incoming-heal estimates, shield overlays,
and heals over time. The display can show how much of a health deficit an
incoming heal may cover. Configure tracked spells from the group settings.

<img src="screenshots/healing-and-absorbs.png" alt="Healing and Absorbs settings with an incoming-heal preview" width="700">

## Spell Tracking, cooldowns, and Alerts

- **Buff reminders** show when you or group members are missing a
  tracked buff. The tooltip shows who has it and who still needs it.
  Outside combat, click a reminder to buff an eligible player in range.
  Open **Bind Mode** from Arrange Frames or choose **Bind auto-buffs**
  under **Spell Tracking → Buff: Missing**. Hover a spell in the
  **Auto-buff** row and press a key.
  This row also shows learned reminders when everyone is buffed.
  A key tries its assigned spell first, then any unbound spells in
  tracker order. Binding Mark of the Wild and Thorns separately keeps
  each on its own key. Each press casts at most one buff outside combat.
  Hover a bound spell and press **Delete** to clear its shortcut.
- **Proc tracking and triggers** surface selected spell effects,
  priority debuffs, cooldowns, and conditions such as a target entering
  execute range. Customize tracked spells and, where supported, choose
  a sound when an effect starts or ends.
- **CD Tracking** controls countdown numbers, cooldown shading, and
  expiry flashes. Use shared settings or override them for player auras,
  party and raid frames, action bars, and other timer displays.
- **Alerts** shows loss-of-control effects with their remaining time.
  Choose sounds and optional chat announcements for interrupts,
  resurrections, and selected utility casts, including Rebirth.

<img src="screenshots/buff-reminders.png" alt="Missing-buff reminder with a Thorns tooltip and a click-to-buff action" width="640">

## Bags, bank, and merchant automation

The unified bags pool your items into one window with search, item
quality borders, and a sort button. Under **Automation**, enable
automatic bag and bank sorting, fast auto-loot, and the merchant actions
you want. Sell junk with item exceptions, repair with personal gold, and
replenish chosen class reagents to a set number of stacks. Hold **Shift**
when opening a merchant to skip repairs, junk sales, and restocking.

Hover a bag or bank title for shortcuts. In compact One Bag, hover the
backpack icon when the title is hidden. Drag either title to move its
window. One Bag remembers the two positions separately.

In category view, searching gathers matching items at the top and hides
empty sections. Clear the search to return to your previous layout. Items
stay in their original bag slots. New loot and crafts fill the **New / free**
area in reading order while the bag stays open.

The bank shares the backpack’s category and grid settings. Drag equipped
bag icons to reorder them, drop a replacement on a slot, or right-click an
icon to swap, empty or remove a bag. Emptying a bank bag keeps its contents
in the bank. Click **Buy slot** or a red slot to review the next purchase
in the game's confirmation dialog.

**Alt-right-click** a bag item to mark all eligible copies or remove the mark.
In categorized One Bag, marked sellable items move to **Junk for sale**.
White consumables with a use effect and materials that fit specialty bags
receive a **sale only** mark. The trash button skips them.
Sellable marks get priority when auto-sell is enabled. Left-click the
trash button to review eligible stacks. Right-click it to destroy all
eligible junk within the stack limit, including marked items with vendor
value. Search for `#marked` to see your marks. A gold coin on
equipment means the item is outside your saved Gear Rack sets. The coin
alone never authorizes a sale.

<img src="screenshots/unified-bags.png" alt="Unified bags with search, a sort tooltip, and item-quality borders" width="480">
<img src="screenshots/bag-automation.png" alt="Automation settings for bag and bank sorting, junk sales, repairs, and class reagent stack targets" width="760">

## Gear and professions

Save equipment sets in Gear Rack, choose an icon, and assign a key.
Switch sets from the quick menu or define when an automatic swap should
happen. Floating trinket slots expose equipment and swap controls near
your action bars.

<img src="screenshots/gear-rack.png" alt="Gear Rack quick menu with saved Feral and Heal sets" width="480">

Search recipes and use the scroll, ingot, and coin buttons to restore category
order, sort by material cost, or sort by profit. Green shows a gain and red
shows a loss. An asterisk means the estimate excludes the auction cut.
Missing prices stay blank. Hover an unlearned recipe to see its estimated
profit when a matching catalogue and prices are available. Icons distinguish
trainer skills from recipes that bind on pickup or on equip. A question
mark means the source or binding is still unknown. Hold **Shift** over a
learned recipe for a breakdown of material prices and fees.

With Market enabled, opening a profession tracks recipe materials and products
for your next auction house visit. Automatic checks skip items checked in
the past 24 hours, including items with no listings. Under **Market → Prices**,
turn off **Auto refresh** to force a full check with **Refresh watched**.
**Buy missing mats** opens a shopping list for the selected craft quantity.
Use **Find stacks** for an exact item or **Search by text** for a partial
name. Ctrl-click individual stacks or Shift-click a range. Check the total,
then click once per stack as Market verifies each listing.

With enhanced tooltips enabled, hold **Alt** over an item to see its cached
auction price and the value of the hovered stack. In **Market → Prices**,
filter receipts to see spending, sale proceeds and net earnings for matching
auction mail recorded on this character.

![Leatherworking window with searchable learned and unlearned recipes](screenshots/profession-browser.png)

## Radial shortcuts and progress notifications

Bind a radial ring to keep forms, buffs, travel abilities, or items
within reach. Open the ring with its key and pick a slice. Use **Loot &
Progress** settings to choose which notifications appear, including
when a quest is ready to turn in and when you gain a reputation rank.

<img src="screenshots/radial-rings.png" alt="Radial ring opened to the druid Cat Form shortcut" width="380">
<img src="screenshots/progress-toast.png" alt="Reputation rank notification for reaching Honored with Gnomeregan Exiles" width="520">

## Arrange Frames and Bind Mode

Open `/sui` to start with Basic, Balanced, or Enhanced. In **Arrange
frames**, choose which frame groups to edit, then drag the outlined
frames into place. Scroll to scale, drag a supported corner to resize,
or click a frame for its quick settings. Hold Shift on drop to skip
snapping. Use **Add bar** when you want another action bar, then
**Lock layout** when you're done.

Alt-click a frame or choose **Focus** to clear other outlines and dim
unrelated previews. The picker lists frames in the current group, even
when the backpack covers them. Choose **Show all** to return. Escape
closes an open settings panel first, then leaves focus.

Arrow keys move the selection one UI pixel. Hold Shift for ten. A gold
guide appears near the screen center while dragging and brightens at
alignment. It does not change where the frame lands.

![Arrange Frames in Badlands with movable HUD, action bars, minimap, bag anchor, and backpack quick settings](screenshots/arrange-frames.png)

Select **Bind Mode** from the toolbar, hover over any action slot,
and press the key you want to assign. The hidden-slots panel gives you
access to slots on other pages and bars even when those slots are off
screen. If the key is occupied, press Enter to confirm the replacement
or move away to cancel it. Use Space to confirm a new binding for Enter.

<img src="screenshots/bind-mode.png" alt="Bind Mode showing hidden slots by bar and page above the player's visible action bars" width="650">
