# Storm UI 8.0 review

Run this checklist on Epoch Reborn after typing `/reload`. No profile reset is needed. Use a temporary profile for import and reset tests.

## 7.3 Settings and readability

- [ ] In General → Readability, change text size, panel scale and font. Check the longest labels, search results, sliders and dropdowns at both ends of the scale. A gameplay font change needs a full client restart.
- [ ] Toggle higher contrast and compact view. Check a customized value, switch modules, search for it and reopen settings. The value should stay unchanged.
- [ ] Enable reduced motion. Check preview effects, combat text, portrait transitions, overlapping control effects, nearby sightings, action cooldowns and quest banners. Notifications should still appear and expire. Turn it off and check the effects return.

## 7.4 Arrange and notifications

- [ ] Open the categorized backpack where it overlaps action bars. Alt-click to focus it. Switch frames with the picker, nudge with arrows and Shift+arrows, then leave focus with Escape or Show all. Check that hidden guides regain their original appearance and mouse behavior.
- [ ] Select a movable frame and open Layout options. Align an edge to the screen, then center it against another frame. Cancel and verify the original position. Repeat and lock the layout.
- [ ] On supported Blizzard frames, attach one frame to another, move the parent and reload. Check spacing, detachment and rejection of a circular chain. Existing native child relationships should survive.
- [ ] Try the available visibility conditions with target changes, group changes and combat. Protected frames have fewer options. Enter combat during Arrange and check that no blocked-action error appears.
- [ ] Check simultaneous cooldown completions, boss emotes and progress banners. Identical duplicate notifications should collapse. Separate spells, loot, heals, damage and power gains should remain distinct.

## 7.5 Layout sharing

- [ ] Open General → Share layout or `/suilayout`. Generate a module code and a full layout code. Paste each, preview the changes and apply to a temporary profile. Check another resolution and the older combat timer codes.
- [ ] Change a value after importing, then undo. The later edit should survive. Preview again and change profiles or enter combat before applying. The stale or unsafe import should be refused.
- [ ] Try incomplete text, duplicates and unknown settings. Nothing should change. Codes carry selected visual settings only. Live attachment and visibility rules, bindings, equipment contents, automation and inventory history stay local.

## 7.6 Professions and inventory

- [ ] Inspect recipes in bags, the bank, a vendor and auction results. Compare a learned recipe, an owned copy, a low-skill recipe and an unavailable bank. Unknown stock should never prove a recipe is missing.
- [ ] Visit the bank, move a stack, close it and relog. Check the dated bag and bank counts on a second character on the same realm. Another realm should show separate records.
- [ ] Disable Inventory history. Counts should disappear and recording should pause. Re-enable it and verify fresh observations.

## 7.7 Encounters and healing

- [ ] In a group, interrupt a cast and inspect the meter’s Interrupts view. Check the ability used and the interrupted spell. Compare the current pull, recent encounters and the session.
- [ ] After a death, open Death recap for that view. Check order, final hit and scrolling. Verify that old pulls rotate out and the selected view remains usable. Reset only on test data.
- [ ] Under group frame bindings, assign a learned spell to middle-click and a modified middle-click. Confirm bare left-click still targets and right-click opens the menu. Clear the binding and test entering combat with the picker open.
- [ ] Check the 10, 20, 25 and 40 player previews and live party frames. Verify direct heals and HoTs remain distinguishable.

## 8.0 Compatibility and performance

- [ ] Open Diagnostics and inspect the client and API rows. Check timer names, icons and inventory counts on Epoch. Test quest and profession lookups with the local data packs enabled.
- [ ] Compare idle, combat and post-combat memory samples. Open and close settings, bags and the meter several times. Check for persistent frame-rate drops or recurring Lua errors.

The compatibility work covers specific API families. Modern and mixed APIs have automated fixture coverage only. The full addon still requires in-game validation on each additional client.
