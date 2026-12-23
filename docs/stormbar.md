# StormBar

StormBar puts frequently checked numbers and common actions at the edge of the screen. Read the basics at a glance, hover for detail, click to open the relevant window. Keep the center clear for the world.

![StormBar showing Feral gear, Dunemaul Compound, gold and free slots](screenshots/stormbar-90.png)

For Epoch Reborn on 3.3.5a. Sizes are UI units before effective scale. Numbers in the examples are illustrative.

## Getting started

1. Reload the UI. Open `/sui bar` and click **Enable StormBar**. Existing profiles keep their settings. Applying Enhanced enables StormBar automatically.
2. Right-click Bags and select Display. Compare the backpack icon plus free count with text only. Right-click the background to add a divider or another widget.
3. In Arrange frames or while customizing the bar, drag empty space or Shift-drag a widget to move the entire bar. Drop on the highlighted edge. Drag a widget normally to move only that widget. Outside Arrange mode, right-click and choose **Move bar to**. Moving to an occupied edge offers a swap.
4. Select an empty edge and click **Add bar**. Compact, Normal and Full use 19, 25 and 38 UI units respectively. Each has one row. Normal and Full have larger icons and a fine border. Horizontal bars show icons, text or both. Side bars show icons and keep the saved text preferences.
5. In **Contents**, use **Add widget** next to an alignment. The picker shows available widgets first and marks current ones. Right-click a widget or the strip and choose **Hide bar**. Use **Show bar** to restore it. **Remove bar** asks before deleting its contents.
6. **Appearance** controls the theme, opacity, end artwork and art intensity across all edges. Try Glass and Carved laurel. Compare the live bars over bright sand and dark terrain. Compact has no border. A readable Zone or Subzone widget replaces the minimap title by default. Turn this off in **General**. Check that hiding the bar restores the title and releases its reserved space.
7. Export the StormBar layout, make a change, preview the import and undo it. Layouts containing StormBar use SUIL2 and require a StormBar-capable build. Existing SUIL1 codes remain readable.

The client needs a restart if it cannot discover the new artwork after a reload. Coordinates are omitted when the selected map does not match the current zone. Collapsed quest groups may limit the visible ready count. The built-in XP pace starts when the widget first reads XP.

## Mail

Hover **Mail** to see up to eight messages grouped by unread and read. Each row shows the sender and subject, with a bag icon for attached items, amounts for money or COD, and a warning when less than a day remains. Hovering leaves messages unread.

Visit a mailbox once per session to load the headers. Away from a mailbox the list shows your last visit. The client can report new mail before it provides the details. A plus on the unread badge means the exact count is still unknown.

## Progress displays

Right-click **Experience** and choose **Icon** to switch between your
character portrait (the default), **XP lettering** and **Sparkle**.
The portrait updates when you change forms. If the portrait is unavailable,
the widget shows XP lettering. Text-only widgets keep the icon hidden.

Right-click **Experience**, choose **Display**, then open **Progress**. If the widget is missing, right-click empty space to add it. Each widget starts with progress **Off** and keeps its current icon and text settings.

| Style | Where it appears |
|---|---|
| Widget line | A thin line on the inner edge of the widget |
| Widget fill | A translucent fill behind the icon and value |
| Bar line | A thin line along the whole edge facing the play area |
| Bar fill | A translucent fill across the full bar, behind all its widgets |

Try **Bar line** on Experience and **Widget fill** on Reputation. Each edge has room for one bar-wide display. Selecting another one converts the previous display to its matching widget style. The same rule applies when dragging a widget onto another bar. Side bars keep their icons and fill from bottom to top.

| Widget | What the display measures |
|---|---|
| Experience | Violet shows the current level. Blue extends to the end of your rested bonus or the level boundary, whichever comes first. At level cap it follows your watched faction if one is selected. |
| Reputation | Progress within the current standing of the faction you watch in the character window. Exalted fills the track. |
| Bags | Space used. The track turns orange at 90% even if the text shows free slots. |
| Durability | The lowest equipped item's remaining durability. It turns orange below 20%. |
| Quests | The share of logged quests ready for turn-in. An incomplete count leaves the track hidden. |

Changing the display preserves the regular mouse actions. Layouts with progress settings need a build that understands the new StormBar format. Older layouts import with progress off.

## Current scope

Glass keeps its darker side against the screen edge and its highlight toward the play area. The carved laurel bevel also faces the play area when you move a bar to another edge.

For an engraved border, choose **Appearance → Theme → World map trim**. Under **End artwork**, try **Carved corners** or **Silver filigree** for ornamental corners, or **Native gryphons** and **Native lions** for upright figures. Horizontal bars own shared corners. Side bars decorate their free ends. All five choices use textures already in the game client.

**General → Hide native backpack button** works with a bag hotkey or a visible Bags widget. Removing the last available shortcut restores the native button.

Each edge can hold one bar with one row. New bars use Compact, four units of widget spacing and the Storm gradient. When upgrading a saved layout, active second rows and stacked bars merge into the first bar on their edge. The first bar supplies the shared appearance. Hidden bars keep their edge until removed. Only Enhanced enables StormBar during setup.

## Visibility and alerts

Use **Hide** to clear the bar in combat, **Dim** to retain it at 20% opacity, or **Stay visible**. Dimming keeps reserved space in place. Hover-only bars appear when you move to their edge.

The Durability widget appears when your lowest equipped item falls below 20%. To show it continuously, open **Contents**, select **Durability**, and clear **Only show below 20%**. The widget stays visible while editing.
