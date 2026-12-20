# Storm UI release plan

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
