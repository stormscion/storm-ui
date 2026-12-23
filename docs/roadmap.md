# Storm UI release plan

## 9.9.2 · Release guide

- Open One Bag or the bank and search for `#consumables`. Your class's
  auto-buy reagents stay here even if you turn off restocking. Crafting
  materials keep their usual category. Quest indicators and your manual
  category choices still take priority.

- In **Arrange frames**, click the trinkets and set **Outside combat opacity**
  to 10%. Hover either slot to reveal both. Try 0% to hide the slots until
  combat and 100% to keep them visible. **Gear Rack → Trinket Mode** has
  the same slider. Check that Arrange and Bind Mode still reveal both slots.
- On each action bar, use **Outside combat opacity** for hiding and dimming.
  Check the bar after changing the trinket setting. They work independently.
- In **Resources → Combo points**, set **Combo point style** to **Number in
  a circle**. Build points, spend them and change targets. The numeral
  disappears at zero. Dot style and spacing preferences are preserved.
- Left-click the bag trash button and open **My marks**. Review saved items
  even after they leave your bags. **Remove** clears one item type and
  **Clear all marks** asks for confirmation. Neither action sells or destroys
  items. Automatic gray-item rules still apply. At a merchant the saved list
  opens directly.
- Check the rounded borders on settings, floating editors, loot rolls and
  the combat meter. Try high contrast, switch between help and spell
  tooltips and check the visibility of selected and hidden layout guides.
- Switch **Character → Stats** between one, two and three columns. Check
  the section borders and change the filter. In a profession, compare the
  materials and value panel with the item preview, unlearned list and trainer.
- In **Market**, compare the buy and post confirmations. Post part of a stack
  and check that the same item stays selected, the quantity fits the remaining
  stock and the deposit updates. Each new post needs its own confirmation.
  Posting the last stack should clear the selection.
- Hold **Alt** on a partial bag stack, a reagent and a Market listing. Compare
  **Each**, the hovered quantity and **Full**. A full stack needs only two rows.
  **Sell** is the vendor payout, **AH** is the cached estimate and **Buyout**
  is the listing price. **At rate** projects that offer to a full stack.
- In **Gear Rack**, try a set containing unbound gear with **Equip** and then
  with the set hotkey. Decline first and check that the swap stops. Only
  accept if you want the item permanently bound to that character.
- Save one ring and put two identical rings in the bag. Check **Sets**,
  the gold badge, the tooltip and searches for `#set` and `#spare`. A second
  set can share one ring. A set with both ring slots filled needs two.
- In **Market → Sell**, hover the selected icon, item name and availability
  line. Check that the tooltip shows the selected variant and that **Alt**
  includes the price for the stack you are posting.
- Right-clicking the map passes through to the game's minimap controls.
  The Storm UI button still has its own Arrange Frames shortcut.

The 9.9.2 baseline build passed 110 Lua 5.1 regression cases. The package
validator checked 76 Lua files and 50 addon manifests across 265 files.
These checks do not exercise the live client.

## 9.9.1 · Release guide

Open `/sui` with your usual profile. This release combines the changes since 9.0. Gear comparison, party quest sharing, progress tracks and spell tints on resource values are opt-in.

### Where to start

1. In **Gear Rack → Item comparison → Comparison options**, enable comparisons, select your worn gear or a saved set and pick a role. **Any role** shows differences without awarding an upgrade mark. Check the small green plus on bag items, dungeon drops and quest rewards. The tooltip explains tradeoffs. Automatic sale and swap decisions are independent.
2. Open **Preparation** on a dungeon map. Each member of a five-player party can enable **Party sharing** and open the same dungeon. **Party quests** shows shared active and ready quests and objective progress. Missing reports remain unknown. Check that leaving, closing the panel or disabling sharing clears the information. Sharing pauses in combat and raids.
3. In the combat meter, open **Encounter review → Summary** and select a previous pull. Compare the duration, healing, deaths and observed events with its detailed views.
4. In settings, try **Favorites**, **Recent** or `/sui recent`. Right-click a search result to save it. Use Tab and Shift+Tab to select, Enter to open and Back to return to the same place. Recent destinations last for the current session.
5. In **Resources → Readouts**, turn on **Show meter values** and **Apply spell tints to meter values**. With a buff or debuff color rule configured in Spell Tracking, compare the bar and its number as the effect appears and expires. Check that your custom text color returns. Check curved bars and segments at both ends, especially in the reversed layout.
6. For XP, start with **Experience → Display → Progress → Bar line**. See the [StormBar guide](stormbar.md#progress-displays) for rested XP, watched reputation and other displays.
7. In **Resources**, edit an energy or mana readout. Change **Icon size** and **Vertical gap**. Try **Ticker style → Outer ring**, then return to the default **Fill from bottom**. Check that attached and standalone icons match the preview. Under **Combo points**, increase **Extra point spacing** on a curved meter and switch orientation.
8. Move a Glass bar to each edge and check that the darker side stays against the edge. Visit a mailbox, then hover over **Mail** before and after closing it. Check read status, attachments, money and COD.
9. Loot two adjacent items in **One Bag** or separate bags. Each new stack gets a slow glint inside its own border. Hover one to dismiss its highlight. **Reduced motion** keeps both highlights still.
10. Open a profession and look for a count such as **[3]** to the left of a recipe. Its color shows recipe difficulty. The count shows how many times you can craft it with the materials in your bags. Recipes you cannot make have no count. Try sorting by cost and using the last of a reagent. Hover the recipe for estimates or hold Shift for the price breakdown.
11. At the auction house, choose **Scan market** with the full scope to include materials. In **Shopping**, check that your target accounts for bags, known mail and confirmed purchases still in transit. Visit a mailbox to update known attachments.
12. In the buy list, Ctrl-click individual stacks or Shift-click a range. Review the total and click once per stack. Each confirmed purchase removes its row and advances to the next checked offer. **Stop buying** keeps the remaining selection. A changed offer stops the batch.
13. Choose **Buy missing mats** on a recipe. Open **Market → Shopping → Saved lists** and select the recipe by name. Change the requested craft count and repeat. The same list updates, including quantities already in bags and known mail. Personal searches stay in the list.
14. With One Bag enabled, open the bank. Check that the bank has a single grid and its own bag icons. Drag the bank window, close it and reopen it. Switch categories from either window and right-click a bank bag to see available replacements. Click **Buy slot** and cancel the confirmation to test it without spending gold.

| Stage | Scope | Playtest focus |
|---|---|---|
| 9.6 | Compare gear against a selected set or equipped items. Explain tradeoffs before suggesting an upgrade. | Check paired slots and a two-handed weapon, inspect a quest reward and a dungeon drop, then switch sets. Gear advice must never trigger selling or equipping. |
| 9.7 | Extend dungeon preparation with optional party progress and review the selected encounter. | Test peers with sharing off, an incomplete roster, leaving the group, and an older pull with missing observations. |
| 9.8 | Simplify settings navigation with Favorites, Recent, keyboard selection and a return to the previous search. | Navigate a long list at large text sizes, open a result, then go back. |
| 9.9 | Bound UI work to visible rows and active displays. Measure changes against the prior build. | Compare the same scenes and check invisible frames, stale highlights, idle work and reloads. |
| 9.9.1 | StormBar progress displays for XP, watched reputation, bag capacity, durability and quest completion. | Try a widget line, a translucent fill and a bar-wide track on all four edges. Test rested XP, capped levels, faction changes and missing data. |

### 9.9.1 · StormBar display choices

Keep the existing icon and text formats. Progress is a separate optional layer. A thin line leaves artwork and text visible. A soft fill makes the value readable at a glance. Use either on just the widget or across its bar. Each bar has room for one full-length track. Additional progress displays stay local to their widgets. XP gains use a distinct color for rested potential and stop at the level boundary. At level cap the watched faction can take over. No background polling is needed.

Future candidates include a Hearthstone cooldown that disappears when ready, a profession skill meter with a visible rank cap and a short history of latency or frame rate on hover. Keep quantities without a useful limit, such as wallet balance, as numbers.

### Performance checks

The Epoch Reborn build passed 108 Lua 5.1 regression cases. The package validator checked 76 Lua files and 50 addon manifests across 265 files. Visual alignment, live party communication and frame times still need in-game checks.

In local Lua replays, the final optimization pass cut median time for 12,000 healing forecast frames from 420 to 292 ms at a simulated 120 Hz and from 502 to 348 ms at 60 Hz. StormBar's money updates took 115 ms, down from 138 ms. In a 268-slot bag, 500 filtered searches took 687 ms, down from 905 ms. Repacking matches still costs more than the 9.0 behavior of dimming unmatched slots. These timings measure simulated workloads and cannot predict in-game FPS.

In a simulated group of 40 with one active healing timer, 200 ticks used 25 full group passes, down from 200. The active timer still updated on all 200 ticks. In a separate replay with 80 allocated nameplates, 40 visible, matching used two unit-name reads and two health reads, down from 80 and 82. These are call counts for fixed inputs. Compare frame times in a real raid before drawing conclusions about FPS.

In the cold item test, 30 arriving items needed 30 bag-link reads and one shared refresh. Unaffected slots were left alone. In a simulated five-player party, 15 seconds of identical reports caused zero list refreshes. A progress change refreshed the list once.

## 9.5.0 · Local playtest

The [9.5 playtest guide](9.5-plan.md) covers smoother resource bars, shared
cast styling, standalone readouts, target combo points, quieter quest alerts
and bag shortcuts. It includes the measured results and in-game checks.

## 9.4.0 · Local playtest

The [9.4 review guide](9.4-review.md) covers the combined 9.1–9.4 build,
the settings that stay off by default, and the remaining in-game checks.
The [original plan](9.x-plan.md) records the 9.0 baseline, tradeoffs and research.

## 8.4.0 · Combined update

The 8.1–8.4 work ships together. The [review guide](8.4-review.md)
includes scope, tradeoffs and live checks for each stage.

| Stage | Main changes |
| --- | --- |
| 8.1 | Idle roster work, bounded profiling, quest hand-ins, settings access and combined storage searches |
| 8.2 | Auction sampling, shopping targets, offer checks and crafting estimates |
| 8.3 | Incoming damage analysis, encounter events, observed defensives, ready checks and markers |
| 8.4 | Portrait fallback, live previews, text fitting, shared controls and motion preferences |

## 8.0.0 · Previous baseline

Version 8.0.0 combines the milestones below for Project Epoch Reborn, WoW 3.3.5a. The [combined review checklist](overhaul-review.md) tracks in-game checks. Additional clients remain experimental.

| Release | First implementation | Remaining work and release gate |
| --- | --- | --- |
| 7.2 · Everyday usability | Protect occupied bindings, show named setup changes, apply Gear Rack choices, offer four raid preview sizes, nudge frames, identify vendor recipes | Shipped with shared field styling, profile recovery, focus, a frame picker and center guides. Collect in-game feedback on narrow layouts and large raids. |
| 7.3 · Settings and readability | Make search easier for common tasks and give players a shortcut back to frequent settings | Consolidate typography, contrast and motion preferences. Add a compact view without hiding custom values. Check every style at small and large UI scales. |
| 7.4 · Layouts | Focus one frame while arranging | Add alignment and safe attachment, visibility rules and notification deduplication. Test cancellation, combat transitions and parent cycles. |
| 7.5 · Sharing | Transfer a bounded set of visual settings with a preview and undo | Expand to module and full layout exports after malformed data, cross-resolution and privacy tests. Never execute pasted code or include bindings, automation, equipment or personal history by default. |
| 7.6 · Professions and inventory | Reuse recipe knowledge in bags and at vendors | Extend to auctions and banks. Show per-character counts and last-seen timestamps. Unknown inventory must never count as zero. |
| 7.7 · Healing and encounters | Distinguish direct healing and healing over time in previews | Add bounded encounter history, interrupt tracking and death recap, then evaluate click casting. Verify actual raid events, resets and memory use. |
| 8.0 · Compatibility | Detect client capabilities and test fallbacks on a single feature | Move one API family at a time behind adapters. Test each client and data pack separately. Keep other clients experimental until tested in game. |

## In-game review

These checks cover the original 7.2 baseline and complement the combined review above.

| Release | What to check in game |
| --- | --- |
| 7.2 | In Bind Mode, try an occupied key. Moving away should cancel the pending replacement. Enter confirms, or Space if binding Enter. Hover a setup section to see the affected modules. Deselect Inventory and confirm Gear Rack stays unchanged. |
| 7.3 | Search for `aggro`, `oom`, `dots` or `ah`. Right-click a result, reload, search for `favorites`, then right-click to remove it. Favorites are account-wide. |
| 7.4 | In Arrange, select a supported frame such as the Blizzard player frame, focus it, and use arrows or Shift+arrows. Check that typing in a field and leaving Arrange restore normal controls. Check action bars, XP, party and raid frames, and combat text. Alt-click should isolate the selection and Show all should restore the other frames. |
| 7.5 | In Spell Tracking → Combat timers, copy a layout, change the width, paste the original code and review the three modes. Apply and reopen to undo. Test at another resolution. Hidden flags and school colors stay local. Undo lasts for the session and preserves later edits. |
| 7.6 | With the recipe catalogue enabled, open Vendor recipes, search by profession, check My professions, and compare the vendor and bag tooltips for learned, owned, missing, low-skill and unknown recipes. |
| 7.7 | Switch raid previews between 10, 20, 25 and 40 members. In healing previews, compare direct heals with the inset HoT fill using the same color. Confirm the saved group layout stays unchanged. |
| 8.0 | Verify timer names and icons on Epoch. The alternate spell lookup is fixture-tested only. No additional server or client is supported yet. |

## Verification for each release

1. Run the targeted Lua 5.1 fixtures, the complete regression suite and the portable package validator. Compare the staged runtime with the last accepted build.
2. Check a new profile and a customized profile. Exercise apply, cancel and undo. Preserve saved choices and keep gameplay automation opt-in.
3. Test the primary interaction in game, including combat entry, missing data, short and long labels, and a UI reload. Compare idle and combat frame time and memory against the previous build.
4. Update the overview and release notes. Build the public baseline from a clean source archive, verify its data packs and exclude personal files. Keep the private client snapshot separate.
