# Slot

[中文](README.md) | **English**

[![Latest release](https://img.shields.io/github/v/release/xiray/slot)](https://github.com/xiray/slot/releases/latest)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
[![License](https://img.shields.io/github/license/xiray/slot)](LICENSE)

Slot is a small macOS menu bar utility: press a global shortcut to open a floating panel, pick a slot with the mouse or keyboard, and the saved text is inserted into the app you were using. It supports per-app presets, a searchable icon library, custom captions on icons, and folders (nested up to two levels) that expand on hover or when reached with the arrow keys.

> Current version: **v1.7.5**. See [GitHub Releases](https://github.com/xiray/slot/releases) for downloads and full release notes.

![Slot demo: app-specific presets, a folder template, and dynamic placeholders resolved at insert time](usage.gif)

*Demo: switching apps loads the matching preset; folders expand into templates, and dynamic placeholders resolve at insert time.*

## Contents

- [What's fixed in v1.7.5](#whats-fixed-in-v175)
- [What's fixed in v1.7.4](#whats-fixed-in-v174)
- [What's new in v1.7.3](#whats-new-in-v173)
- [What's fixed in v1.7.2](#whats-fixed-in-v172)
- [What's new in v1.7.1](#whats-new-in-v171)
- [What's new in v1.7.0](#whats-new-in-v170)
- [What's new in v1.6.0](#whats-new-in-v160)
- [What's new in v1.5.0](#whats-new-in-v150)
- [What's new in v1.4.5](#whats-new-in-v145)
- [What's new in v1.4.4](#whats-new-in-v144)
- [What's new in v1.4.3](#whats-new-in-v143)
- [What's new in v1.4.2](#whats-new-in-v142)
- [What's new in v1.4.1](#whats-new-in-v141)
- [What's new in v1.4.0](#whats-new-in-v140)
- [What's new in v1.3.0](#whats-new-in-v130)
- [Features](#features)
- [Installation](#installation)
- [Usage](#usage)
- [FAQ](#faq)
- [Data and privacy](#data-and-privacy)
- [Build from source](#build-from-source)
- [Releasing](#releasing)
- [Project structure](#project-structure)

## What's fixed in v1.7.5

- **Global shortcuts after sleep / wake**: macOS can silently disable event taps after display sleep, wake, or a timeout. Slot now checks every second whether its taps are still enabled and re-enables them automatically, so no app restart is needed
- **Stuck modifier-only shortcuts**: if the key-up is missed while listening is paused (for example during lock or sleep), `⌃⇧` can stay latched as “pressed” and stop triggering. Slot now clears that state once the modifiers are actually released
- **Slot insert shortcuts and key actions benefit too**: they share the same event-tap recovery logic

## What's fixed in v1.7.4

- **Shortcut labels for shifted symbols**: when recording a symbol key with Shift, the label now shows the unshifted physical key instead of the shifted character — `⌘⇧/` no longer appears as `⌘⇧?` — while the same physical key and modifiers are still sent
- **Existing settings are corrected automatically**: previously stored shortcuts whose label was the shifted character are re-derived from the physical key code using the current keyboard layout when settings load, so there is no need to re-record them
- **Both key actions and insert shortcuts benefit**: key action steps, slot insert shortcuts, the panel shortcut, and the save-selected-text shortcut all use the corrected labels

## What's new in v1.7.3

- **Key action slots**: every non-folder slot can now be either **Insert Text** or **Key Action**; a key action sends a sequence of keys to the current app instead of inserting text
- **Single steps and multi-step sequences**: record a single chord (such as `⌘/` to toggle comments or `⇧⌥F` to format the document) and add further steps for chord commands such as `⌘K` → `⌘C`, up to 8 steps
- **Several triggers**: choosing a key action slot in the panel, picking it from search, or pressing its **Insert Shortcut** sends the sequence to the current app; no panel stays open and the clipboard is untouched
- **Safe dispatch**: keys posted by Slot are tagged and ignored by Slot's own event taps, so they can never re-trigger a global shortcut; Accessibility permission is required

## What's fixed in v1.7.2

- **Slots without inserted text no longer swallow their shortcut**: if a slot only has an icon / caption and a shortcut but no **Text to insert**, pressing the shortcut no longer shows “This slot has no text yet”; instead the key is passed through unchanged to the current app (so, for example, VS Code handles `⌘/` itself). Once the slot has text to insert, Slot performs the direct insert
- **Editor hint**: such slots show an orange note in the **Insert Shortcut** area explaining that the shortcut is currently passed through

## What's new in v1.7.1

- **Independent appearance and slot count per preset**: in **Appearance & Layout**, choose Global Defaults or any preset in the new **Apply To** picker to set the rectangle / circle layout, grid size, slot colors, panel size, and folder card size separately
- **Override only what you change**: only the fields you edit become overrides, while everything else keeps following the global defaults. An “N custom overrides” badge is shown, and **Follow Global Defaults** clears them all
- **Instant switching**: pressing `Tab` / `⇧Tab` in the panel switches to that preset's slot count, colors, and size immediately, keeping the panel centered
- **Backward compatible**: settings files without preset appearance fields keep using the global appearance for every preset

## What's new in v1.7.0

- **Per-slot insert shortcuts**: every regular slot (including folder children) can record its own global shortcut, for example `⌘⇧[`. Pressing it inserts the slot's text straight into the current app without opening the panel
- **Direct insert keeps every dynamic capability**: dynamic placeholders, the `{|}` cursor marker, the after-insert key, the `{calc}` expression prompt, and clipboard protection all behave the same as inserting from the panel
- **Conflict checks**: recording rejects shortcuts that clash with the panel shortcut, the save-selected-text shortcut, or another slot; folders themselves cannot have insert shortcuts

## What's new in v1.6.0

- **Multiple presets per app**: add several dedicated presets for the same app and rename them; press `Tab` / `⇧Tab` in the panel to cycle through that app's presets and the global preset
- **Pinyin search and recent-slot management**: search supports Chinese pinyin full spelling and initials (`sf` finds 「身份」, `dz` finds 「地址」); recently used slots can be pinned and removed
- **Edit slots from the panel**: highlight a slot and press `⌘E`, or right-click it and choose **Edit This Slot…**, to open Settings directly on that preset, slot, and folder level

## What's new in v1.5.0

- **Cursor position and after-insert action**: put `{|}` in slot text to choose where the caret lands after insertion; every regular slot can optionally press `Tab`, `Return`, or `↓` automatically, making sequential form filling much faster
- **More dynamic placeholders**: `{clipboard}` (read-only clipboard text), date/time offsets such as `{date+7d:yyyy-MM-dd}` and `{time+30m:HH:mm}`, `{uuid}`, and `{random:A|B|C}`
- **Panel search and recents**: with the panel open, press `/` or start typing a letter to search root slots and nested children of the current preset; an empty query shows recently used slots, with `↑`/`↓` to select, `Return` to insert, and `Esc` to go back
- **One-key save of selected text / clipboard as a slot**: record a second global shortcut in **Shortcut** to save the text selected in the current app (or clipboard text as a fallback) into the first free slot of the matched preset without modifying the clipboard; the menu bar also offers **Save Clipboard Text as Slot**

## What's new in v1.4.5

- **Calculator asks for the expression at insertion time**: choose **Dynamic → Calculator → Enter an expression each time** to insert `{calc}`. In the panel, select that slot and an expression field opens with a live result; press `Return` to insert, or `Esc` to go back to the panel. The same slot can be reused again and again
- **Mix with text and dates**: `{calc}` can sit anywhere in slot text, for example `Budget {calc} ({date:MMM d})`; the result is inserted together with the surrounding content
- **Fixed expressions are still supported**: the previous `{calc:expression}` syntax keeps working, and **Dynamic → Calculator → Fixed Expression…** inserts a fixed expression that is recalculated on every insert

## What's new in v1.4.4

- **Dynamic content**: slot text can embed `{date:…}`, `{time:…}`, `{datetime:…}`, and `{calc:…}` placeholders that are recalculated at insertion time
- **Formats for every occasion**: the preset editor's new **Dynamic** menu offers ready-made date, time, and date-time formats with live examples, plus any custom ICU date pattern; the same date can look different in different slots
- **Calculator**: supports `+ - * / ^`, parentheses, decimals, and `%`, as well as `×`, `÷`, and full-width parentheses; decimal-accurate results keep up to 10 decimal places
- **Live preview and safe fallback**: an insert preview appears below the editor; unknown or invalid placeholders are inserted as written, and `\{date}` escapes a literal placeholder

## What's new in v1.4.3

- **More reliable auto-paste**: after the panel closes, Slot waits until the target app is actually frontmost before sending the paste instead of using a fixed delay. If the target does not respond or the clipboard is changed by something else while waiting, Slot reports it and inserts nothing
- **Undo / redo in the preset editor**: `⌘Z` / `⇧⌘Z` and editor toolbar buttons, with up to 50 steps. Covers drag reordering and cross-level moves / swaps, compacting, making or removing folders, changing folder capacity or columns, deleting presets, and clearing text; text fields keep their own undo history
- **Deletions are recoverable**: removing a folder or reducing capacity can now be undone with `⌘Z`, and the confirmation messages say so

## What's new in v1.4.2

- **Folders nested up to two levels**: children of a top-level folder can become folders, while children of a level-2 folder cannot; imported nesting deeper than two levels is flattened automatically
- **Level-2 folder cards**: a third card opens beside the subfolder, preferring a position that avoids the parent card and root panel and stays inside the visible screen
- **Nested editing and dragging**: edit level-2 folders and their children in Settings, with cross-level reordering, moving in/out, and swapping; drop a top-level folder onto another top-level folder with a free child position to nest it
- **Layered navigation**: the mouse and arrow keys can enter a level-2 folder, and `Esc` steps back one layer at a time; panel and Settings strings are available in Chinese and English

## What's new in v1.4.1

- **Softer panel motion**: opening and closing are slower and scale much less (open goes from 0.965 to 1 instead of 0.86 to 1; close goes from 1 to 0.975 instead of 1 to 0.90). A soft ease-out/ease-in curve drives scale and fade together, so the panel no longer pops in or vanishes abruptly.

## What's new in v1.4.0

- **Per-folder capacity and layout**: in **Presets & Slots**, each folder can set **capacity 1–16** and **columns 1–4** independently, with `2×2`, `3×3`, and `4×4` preset buttons. Rows are calculated automatically. Reducing capacity shows a confirmation before configured children beyond the new limit are deleted.
- **Unused placeholders are hidden automatically**: in the panel, a folder shows only configured children, wrapped and compacted according to its column count. Empty placeholders are not shown. A folder with no configured children does not expand; clicking it shows a hint.
- **Drag to organize** in the **Presets & Slots** preview:
  - drag top-level slots to reorder them;
  - drag folder children to reorder them;
  - drop a normal slot onto a folder to place it in the folder's first free position;
  - drop a normal slot onto a folder child to swap the two;
  - drag a folder child to the root: an empty root slot receives it, an occupied normal root slot swaps with it, and another folder receives it in its first free position;
  - folders could not be nested at the time (v1.4.2 adds nesting up to two levels).
- **Compact once**: **Compact** in the preset editor header moves configured slots and children to the front in their existing order and puts unused placeholders at the end.
- **Backward compatible with v1.3.0 settings**: folders without capacity/column fields default to capacity 16 and 4 columns; unused placeholders in them are hidden in the panel.

## What's new in v1.3.0

- **Folders open beside the folder itself**: the folder card no longer always appears at the far right of the whole panel. A folder on the left opens to the left, one on the right opens to the right, a top-row folder opens upward, and a bottom-row folder opens downward. The root panel stays at the same screen position and the card is kept inside the visible screen area.
- **Adjustable folder card size**: **Appearance & Layout** now has an independent **Folder card size** slider (60%–150%, default 100%). It changes only the expanded card, not the root panel or the number of children (capacity and columns became independently configurable in v1.4.0). Older settings without this field inherit the old main-panel size on first load.
- **Easier pointer travel**: the card sits next to the folder, so the pointer can move directly from the folder into a child slot. Keyboard navigation, layered `Esc` back-out, and click-outside dismissal are unchanged.

## Fixed in v1.2.1

- **Folder no longer disappears after opening**: moving the pointer from a folder toward its children on the right passes over other top-level slots. Those slots no longer collapse an expanded folder, so you can hover and click its children normally. Arrow-key navigation still collapses the folder when focus leaves it.

## What's new in v1.2.0

- **More icon candidates**: 377 built-in SF Symbols and 371 Emoji, grouped by purpose and searchable by name or Chinese/English keywords. You can still enter any SF Symbol name manually.
- **Icon captions**: every slot (including folders) can show a custom caption of up to 12 characters on the icon so it is easy to recognize. Captions are display-only and are never inserted.
- **One-level folders**: turn any top-level slot into a folder, customize its icon and caption, and place up to 16 children inside. Hovering over a folder, or moving the root highlight onto it with the arrow keys, expands it immediately. Press `→` / `Space` / `Return` to enter and `Esc` to step back. Children cannot be folders.
- **Settings and documentation**: the preset editor now handles captions, folders, and folder children; both READMEs now cover the new features, keyboard reference, data format, tests, and release steps.
- **Backward compatibility**: older `settings.json` files and backups import without changes; missing fields fall back to defaults.

## Features

- **Two layouts**
  - Rectangle: a 1×1 to 4×4 grid of circular buttons
  - Circle: a center slot plus 0–9 surrounding dots (8 dots plus the center by default)
- **Global shortcut**: `⌃⇧` (Control + Shift) by default; record a new one in Settings. Modifier-only shortcuts need at least two modifiers; shortcuts with a regular key need at least one of `⌘`, `⌃`, or `⌥`.
- **Transparent panel**: the root panel has no background plate or container; the dots float directly over the current desktop or app. An expanded folder uses its own card, placed on the folder's side of the panel
- **Icon library**: 377 SF Symbols and 371 Emoji with grouped browsing, Chinese/English keyword search, and manual entry
- **Icon captions**: up to 12 characters shown under an icon; they are not inserted
- **Folders nested up to two levels**: top-level slots and children of top-level folders can become folders; children of a level-2 folder cannot. Each folder has its own capacity (1–16) and column count (1–4), hides unused placeholders, and compacts configured children. Each card opens beside its parent folder; a second-level card avoids its parent card and stays on screen. The card size is independently adjustable
- **Drag to organize**: reorder top-level slots, folder children, and grandchildren; drag slots across levels or out of folders; and compact unused placeholders with one click
- **Undo / redo**: the preset editor supports `⌘Z` / `⇧⌘Z` (also available as toolbar buttons) for structural edits such as drag moves and swaps, compacting, making or removing folders, changing folder capacity, and deleting presets, with up to 50 steps. Text fields keep their own undo history
- **Ways to choose a slot**
  - Hover to highlight, click to insert
  - Hover over a folder, or move the root highlight onto it with the arrow keys, to expand it immediately
  - Press `→` / `Space` / `Return` to enter the first child, use the arrow keys to move between children, and `Space` / `Return` to insert
  - `Esc` steps back: deepest child → subfolder → folder → hide panel
  - Number keys insert top-level slots directly (when there are 10 slots or fewer; 3×3 follows the numeric keypad layout). If the root highlight is on a folder, its number key expands the folder and enters its first child
  - Clicking outside the panel also dismisses it
- **App presets**: Slot automatically matches a preset to the app you are using, falling back to the global preset. New app presets are copied from the current global preset, including captions and folders; an app can have several presets, and `Tab` / `⇧Tab` cycles through the app's presets and the global preset in the panel. App preset names can be edited at the top of the preset editor
- **Multi-line text**: slot text can contain line breaks; press `Return` while editing, or click **Insert Line Break** to add one at the cursor. Dynamic placeholders are resolved when the slot is inserted
- **Dynamic content**: slot text can embed `{date:…}`, `{time:…}`, `{datetime:…}`, and `{calc}` placeholders that are recalculated at insertion time. Date/time formats are set per placeholder; a slot containing `{calc}` opens an expression field after you press Return, and `{calc:expression}` is also supported as a fixed expression
- **Cursor position and after-insert action**: put `{|}` in the text to choose where the caret lands after insertion; each slot can optionally press `Tab`, `Return`, or `↓` automatically, which makes filling forms in sequence much faster
- **More placeholders**: `{clipboard}`, date/time offsets such as `{date+7d:yyyy-MM-dd}` and `{time+30m:HH:mm}`, `{uuid}`, and `{random:A|B|C}`
- **Panel search and recents**: while the panel is open, press `/` or simply start typing a letter to search the current preset (including children of folders and subfolders), with Chinese pinyin full-spelling and initials support (for example `sf` finds 「身份」). With an empty query the search box shows recently used slots, which can be pinned or removed; `↑` / `↓` selects, `Return` inserts, and `Esc` goes back
- **Edit a slot from the panel**: highlight a slot and press `⌘E`, or right-click it and choose **Edit This Slot…**, to open Settings directly on that preset, slot, and folder level
- **One-key save of selected text**: record a second global shortcut in **Shortcut** to save the text selected in the current app (or clipboard text as a fallback) into the first free slot of the matched preset without modifying the clipboard. The menu bar also offers **Save Clipboard Text as Slot**
- **Clipboard protection**: after an automatic paste, the previous clipboard is restored by default so the inserted text is not left behind; can be turned off in **Permissions & Help → Clipboard**
- **Reliable auto-paste**: after the panel closes, Slot waits until the target app is actually frontmost before sending the paste instead of using a fixed delay. If the target does not respond or the clipboard is changed by something else while waiting, Slot reports it and inserts nothing
- **Per-slot insert shortcuts**: record a dedicated global shortcut (such as `⌘⇧[`) for any regular slot in the preset editor; pressing it inserts that slot's text into the current app without opening the panel first
- **Key action slots**: a slot can switch between **Insert Text** and **Key Action**; key actions send a single chord or a multi-step sequence (such as `⌘/`, `⇧⌥F`, or `⌘K` → `⌘C`) to the current app, which makes them a good fit for editor commands such as VS Code's
- **Per-preset slot count, colors, and size**: in **Appearance & Layout**, use the **Apply To** picker to target Global Defaults or any preset and configure its layout, slot count, colors, and panel size; unchanged items keep following the global defaults
- **Launch at Login**: enable it in **Permissions & Help** to start Slot in the background when you log in to macOS. This is system login-item state and is not included in settings backups
- **Settings export / import**: export the language, layout, colors, shortcut, all presets (including captions and folders), and clipboard setting to a JSON file, or restore from one
- **English and Chinese UI**: switch at any time from Onboarding or Settings; changes take effect immediately
- **Smooth animations**: the panel scales and fades in and out, and the selected/hovered slot is highlighted
- **Settings**
  - **Appearance & Layout**: rectangle / circle layout, grid size, outer dot count, panel size (60%–150%, default 100%), folder card size (60%–150%, default 100%), colors
  - **Presets & Slots**: the global preset plus per-app presets, with an icon, an icon caption, and text for each slot; turn a slot into a folder, set its capacity (1–16) and columns (1–4), and edit its children
  - **Shortcut**: record and reset the global shortcut, plus an optional shortcut for saving selected text
  - **Permissions & Help**: Accessibility permission, interface language, clipboard protection, Launch at Login, settings import / export, and shortcut help
- **Onboarding**: a paged walkthrough on first launch that can be skipped, and reopened later from the menu bar menu
- **Menu bar menu**: Open Panel, Accessibility warning (when not granted), Settings, Onboarding, Export Settings, Import Settings, Quit

## Installation

### Requirements

- macOS 13 or later
- Accessibility permission is used to listen for the global shortcut and perform automatic pasting

### Install with Homebrew

Slot is also available through its Homebrew tap ([xiray/homebrew-tap](https://github.com/xiray/homebrew-tap)):

```bash
brew install --cask xiray/tap/slot
```

If Homebrew reports that the tap is untrusted (`Refusing to load cask ... from untrusted tap`), run `brew trust xiray/tap` and try again.

- Upgrade: `brew upgrade --cask slot`
- Uninstall: `brew uninstall --cask slot`; add `--zap` to also remove settings, preferences, and caches

### Download

Download the latest version from [GitHub Releases](https://github.com/xiray/slot/releases/latest):

- `Slot-<version>.dmg`: open it and drag `Slot.app` into the Applications folder
- `Slot-<version>.zip`: unzip it and move `Slot.app` into the Applications folder

You can also use the build in the current checkout, `build/Slot.app`:

```bash
cp -R build/Slot.app /Applications/
open /Applications/Slot.app
```

Slot is a menu bar app and does not appear in the Dock. After launching, look for the 3×3 grid icon in the menu bar at the top of the screen.

> Slot is signed with a local self-signed certificate and is not notarized by Apple. If macOS blocks the first launch, right-click `Slot.app` in Finder and choose **Open**, or allow it in **System Settings → Privacy & Security**.

### Grant Accessibility permission

On first use, follow the onboarding steps to enable **Slot** in **System Settings → Privacy & Security → Accessibility**:

- To listen for the global shortcut (default `⌃⇧`)
- To send `⌘V` after you pick a slot

Permission takes effect immediately; no restart is needed. Without it, you can still open the panel from the menu bar, but text cannot be inserted automatically.

Clipboard protection defaults to leaving no text behind: without Accessibility permission, picking a slot does not touch the clipboard. For manual pasting, turn off **Restore the clipboard after pasting** in **Permissions & Help → Clipboard**; picking a slot will then copy its text to the clipboard.

## Usage

1. In any app with a text field, press `⌃⇧` to open the panel (the shortcut can be changed in Settings).
2. Choose a slot by clicking it, using the arrow keys with `Space` / `Return`, or pressing a number key.
3. Slot inserts that slot's text into the app you were using. Press `Esc` or click outside the panel to dismiss it.
4. The active preset follows the current app, falling back to the global preset when no app-specific preset matches.

Click the grid icon in the menu bar to open the panel, open Settings, view Onboarding, export or import settings, or quit.

### Icon candidates and search

When editing any slot in **Presets & Slots** (including folders and folder children):

- Click **SF Symbols** or **Emoji** to switch libraries. This version includes 377 and 371 candidates respectively.
- Type an icon name or a Chinese/English keyword in the search box to filter, for example `folder`, `mail`, `咖啡`, or `表情`.
- Click a candidate to apply it immediately, or enter any SF Symbol name or Emoji directly in the field above.
- Folders, regular slots, and folder children share the same picker, so folder icons are fully customizable.

### Icon captions

An icon caption is a short label shown inside a dot when an icon alone is hard to recognize:

- Edit it under **Icon caption** in Settings; the limit is 12 characters.
- It appears below the icon and scales down or truncates when too long.
- It affects the panel display only and is not inserted into the target app.
- Folders and folder children also support captions; a folder's caption is also shown as the title of its expanded card.

### Folders

Select any top-level slot in **Presets & Slots** and click **Make Folder**. Its icon, caption, and inserted text are preserved, but a folder does not insert text directly. Clicking **Remove Folder…** deletes all children after a confirmation; the deletion can still be undone with `⌘Z`.

Rules:

- Folders can be nested up to **two levels**: a top-level folder is level 1, and its children can become level-2 folders. Children of a level-2 folder have no **Make Folder** action.
- Each folder defaults to 16 children and can independently set **capacity 1–16** and **columns 1–4**; unused children are hidden automatically.
- **Imported settings deeper than two levels**: extra folder flags beyond level 2 are removed, keeping that slot's icon, caption, and text.
- Children support the same icon, caption, inserted text, and multi-line editing as regular slots.
- Changing the layout does not delete folder contents; folders hidden by a smaller layout remain in the saved settings.

Controls:

| Action | Mouse | Keyboard |
| --- | --- | --- |
| Expand a folder | Hover over the folder | Move the root highlight onto it with the arrow keys |
| Focus a child | Hover over the child | Press `→`, `Space`, or `Return` while the folder is focused to enter its first child; use arrows to move |
| Insert a child's text | Click the child | Press `Space` or `Return` while a child is highlighted |
| Return to the folder | Move the pointer back to the folder | Press `Esc` in a child, or `←` from the first column |
| Collapse the folder | Click outside | Press `Esc` while the folder itself is focused |
| Hide the panel | Click outside | Press `Esc` when no folder is expanded |

The expanded folder appears right beside the folder on its side of the panel: left-column folders open to the left, right-column folders to the right, top-row folders upward, and bottom-row folders downward. A centered folder prefers opening downward and tries the other directions if there is no room. A level-2 folder opens another card beside its folder, preferring a position that avoids both the parent card and the root panel and stays inside the visible screen; only in extreme cases does it overlay them. The root panel stays at the same screen position. Passing over other slots on the way to a child or the second-level card does not collapse an open folder; hovering a different folder switches to it, while clicking outside or stepping back with `Esc` collapses the layers one at a time.

### Folder capacity and layout

Select a folder in **Presets & Slots** and use **Folder layout** on the right to configure each folder independently:

- **Presets**: `2×2` (capacity 4, 2 columns), `3×3` (capacity 9, 3 columns), and `4×4` (capacity 16, 4 columns).
- **Capacity**: a 1–16 stepper; **Columns**: a 1–4 stepper. Rows are calculated as `ceil(capacity ÷ columns)`.
- **Reducing capacity**: if configured children exist beyond the new limit, a confirmation appears. Confirming deletes those children, which can be restored with `⌘Z`. Removing only empty placeholders does not prompt.
- **Hiding placeholders**: a child counts as unused only when its caption and inserted text are both empty and its icon is empty or a placeholder (`square.dashed` / `circle.fill`). Unused children are not shown in the panel; configured children wrap into the current column count and are compacted. For example, 3 configured children with 2 columns render as two rows (2 + 1) without leaving a gap.
- **All empty**: an empty folder does not expand in the panel; clicking or confirming it shows **This folder has no configured items yet**.
- **Settings preview**: the left side shows the full editable grid for the capacity and columns, including placeholders; the panel preview shows only configured children.

### Drag to organize

Use the mouse in the preset editor previews:

- **Root order**: drag one top-level slot onto another to reorder. Dropping onto a normal slot moves it; dropping onto a folder moves it into that folder.
- **Child order**: drag a child onto another child in the folder preview to reorder.
- **Root slot into a folder**: dropping onto a top-level folder uses its first free child position; dropping a normal slot onto a particular normal child swaps with that child. A full target folder is rejected.
- **Folder nesting**: dropping one top-level folder onto another top-level folder with a free child position places it inside as a level-2 folder.
- **Cross-level moves and swaps**: a folder child can be dragged onto a root slot, a child of another folder, or a level-2 folder: it moves out, swaps, or enters that folder's first free position respectively. Folder nesting is limited to two levels, and a folder cannot be dropped into its own descendant.
- **Compact**: the **Compact** button in the editor header groups configured slots or children of the current container at the front in their existing order and moves placeholders to the end without changing any content.

### Undo and redo

- Undo covers edits that change the preset structure: drag reordering, cross-level moves and swaps, compacting, making or removing folders, changing folder capacity or columns, deleting a preset, and the **Clear Text** button. The most recent 50 steps are kept.
- Use the **Undo** / **Redo** buttons in the editor header, press `⌘Z` / `⇧⌘Z` on the **Presets & Slots** page, or use **Edit → Undo / Redo** in the menu bar.
- Text fields (the multi-line editor and the icon caption field) keep their own undo history: with focus in a text field, `⌘Z` undoes typing first and only falls through to structural undo when there is nothing left to undo in the text.
- Making a new edit after undoing discards the old redo branch, matching the usual editor behavior.

### Folder card size

Drag **Appearance & Layout → Folder card size** to set the folder card between 60% and 150% of its default size (default 100%):

- It is independent of **Panel size**; changing the root panel size no longer changes the folder card.
- Only the cell sizes, spacing, padding, and header type of the expanded card change. Folder capacity, columns, and configured children do not change, and the root panel stays the same size.
- If an older settings file has no `folderScale`, the card inherits the previous main-panel size on first load. Resetting to 100% or adjusting the slider makes it independent from then on.
- The card picks a direction that fits near the folder and is always kept inside the visible screen.

### Shortcut and controls reference

| Key | Action |
| --- | --- |
| `⌃⇧` (default, configurable) | Open or close the panel |
| `←` `↑` `↓` `→` | Move the highlight spatially; move between children in an expanded folder |
| `→` | Enter and highlight the first child when the root focus is on an expanded folder |
| `Space` / `Return` | Regular root slot: insert; root folder: enter; child: insert |
| `Esc` | Return from child to folder; collapse an expanded folder; otherwise hide the panel |
| Number keys `0`–`9` | Insert a top-level regular slot when there are 10 slots or fewer; a top-level folder expands and enters |
| Letter keys / `/` | Open panel search (a letter prefills the search field); in search, `↑`/`↓` select, `Return` inserts, `Esc` goes back to the panel |
| `Tab` / `⇧Tab` | Switch to the next / previous preset for the current app (including the global preset) |
| `⌘E` | Open Settings on the currently highlighted slot |
| Slot insert shortcut (configurable) | Insert that slot's text directly without opening the panel; record it in the preset editor |

Number keys are not available on folder children; use the arrow keys. For a 3×3 rectangle, number keys follow the numeric keypad: `7 8 9 / 4 5 6 / 1 2 3`.

### Multi-line text

Edit slot text in **Presets & Slots**:

- The text box supports multiple lines; press `Return` to add a line break.
- You can also place the cursor where you want it and click **Insert Line Break**.
- The character and line counts are shown below the editor.
- When you pick the slot, the text—including line breaks—is inserted as-is, with dynamic placeholders resolved at that moment.

### Cursor position and after-insert action

- Put `{|}` in slot text to mark where the caret should land after insertion. For example, `【{|}】` leaves the caret between the brackets so you can keep typing. **Dynamic → Cursor position ({|})** inserts the marker at the caret.
- To insert a literal `{|}`, write `\{|}`.
- Every non-folder slot has an **After insert** option below the editor: `None`, `Tab`, `Return`, or `↓`. After the text is inserted, Slot presses that key in the target app automatically; “Name + Tab”, “Phone + Tab”, “Address + Return” is a quick way to fill forms in sequence.
- Caret movement and the follow-up key are only sent when the automatic paste actually happens; nothing extra is sent without Accessibility permission, when the text is only copied, or when **After insert** is `None`.
- These settings are stored per slot and travel with presets in export / import. Older settings files without the field default to `None`.

### Dynamic content (date, time, calculator)

Slot text can contain placeholders that are resolved **at insertion time**. Each placeholder carries its own format, so the same date can look different from one slot to another.

Click **Dynamic** above **Text to insert** to add one:

- **Date / Time / Date & Time**: the menu shows examples rendered with the current date; choose a format to insert it, or **Custom Format…** to enter any ICU date pattern
- **Calculator**: choose **Enter an expression each time** to insert `{calc}`. In the panel, select that slot and press Return; an expression field opens, and pressing Return again inserts the result while Esc goes back to the panel. **Fixed Expression…** inserts `{calc:expression}`, which recalculates the same expression on every insert

| Placeholder | Meaning | Example result (2026-12-18 21:05) |
| --- | --- | --- |
| `{date}` | Date, default `yyyy-MM-dd` | `2026-12-18` |
| `{date:yyyy年M月d日}` | Date in a specific format | `2026年12月18日` |
| `{time}` | Time, default `HH:mm` | `21:05` |
| `{time:HH:mm:ss}` | Time in a specific format | `21:05:30` |
| `{datetime}` | Date and time, default `yyyy-MM-dd HH:mm` | `2026-12-18 21:05` |
| `{datetime:yyyy年M月d日 HH:mm}` | Date and time in a specific format | `2026年12月18日 21:05` |
| `{calc}` | Enter an expression at insertion time | Press Return in the panel, then enter `(1200 + 300) * 0.8` → `1200` |
| `{calc:(1200 + 300) * 0.8}` | Fixed expression | `1200` |
| `{clipboard}` | Clipboard text at insertion time (read-only; the clipboard is not modified) | Clipboard `Order-#42` → `Order-#42` |
| `{date+7d:yyyy-MM-dd}` | Date offset: `+/-`, a positive number, and a unit | 7 days later → `2026-12-25` |
| `{time+30m:HH:mm}` | Time offset | 30 minutes later → `21:35` |
| `{uuid}` | A new lowercase UUID | `a1b2c3d4-…` |
| `{random:A|B|C}` | Pick one `\|`-separated option at random | `B` (may differ each time) |

Notes:

- Date formats use ICU / `DateFormatter` patterns: `yyyy` year, `MM` month, `dd` day, `HH` hour (24-hour), `hh` hour (12-hour), `mm` minute, `ss` second, `EEEE` weekday, `a` AM/PM. Mind the case difference between `MM` (month) and `mm` (minute), and between `HH` and `hh`.
- The calculator supports `+ - * / ^`, parentheses, decimals, and `%` (percent: `200 * 10%` = `20`); `×`, `÷`, and full-width parentheses are also accepted. Results keep up to 10 decimal places, and exponents must be integers between -64 and 64.
- Offset units: `d` days, `w` weeks, `mo` months, `y` years, `h` hours, `m` minutes, `s` seconds. `date` accepts `d/w/mo/y`, `time` accepts `h/m/s`, and `datetime` accepts all of them; an unsupported unit leaves the placeholder untouched (for example `{date+2h}`). The amount must be a positive integer up to 100000.
- `{clipboard}` reads the clipboard text at the moment of insertion; if the clipboard has no text (or no text is passed in), it stays as `{clipboard}`. It never writes to the clipboard, so clipboard protection still applies.
- `{random:…}` picks again on every insertion, and `{uuid}` generates a fresh value each time. The preview only shows one example.
- `{calc}` can be mixed with plain text and date placeholders, for example `Budget {calc} ({date:MMM d})`: enter an expression first, then the result and date are inserted together. Every use asks for a new expression, so the same calculator slot can be reused again and again.
- The editor shows the raw placeholder; the **Insert preview** below it shows the result for the current time (`{calc}` is filled in at insertion time). Insertion into another app recalculates, so what is saved is the template, not a snapshot of one result.
- Unknown or invalid placeholders (such as `{calc:1/0}` or `{unknown}`) are inserted as written. To write a literal `{date}`, escape it as `\{date}`.
- Editing placeholders inside the text field uses the field's own text undo (`⌘Z` undoes typing first, then structural slot edits).

### Panel search and recents

- With the panel open, press `/` to open the search box, or just start typing any letter to open it prefilled with that letter. Search covers every insertable slot of the current preset, including children of folders and second-level folders.
- Matching ignores case, width, and diacritics and looks at icon captions, raw inserted text, and folder names. Chinese pinyin full spelling and initials also work: both `shenfen` and `sf` find 「身份」, and `dz` finds 「地址」. Matches at the start of the title or caption come first, up to 8 results.
- `↑` / `↓` select a result, `Return` inserts it, and `Esc` closes search and goes back to the panel. Hovering moves the selection and clicking inserts directly. Chinese IME composition is supported: while text is marked, arrows and Return go to the input method first.
- With an empty query the box shows **Recently Used**: slots used in the current preset, newest first (up to 6 shown, up to 48 stored); stale paths are skipped automatically. Recents are tracked per preset and saved with the settings.
- Each **Recently Used** row has pin and × buttons on the right: click the pin to keep a slot at the top (click again to unpin), or × to remove it from recents. Pinned slots always come first and stay pinned when reused.
- Picking a dynamic or `{calc}` slot from search follows exactly the same insertion flow as choosing it in the panel.

### Multiple presets and switching in the panel

- An app can have several dedicated presets: open **Presets & Slots**, click **Add App Preset…**, and choose the same app again. The new preset copies the current global preset and is named “App Name 2”, “App Name 3”, and so on; click the name at the top of the preset editor to rename it.
- With the panel open, press `Tab` to switch to the next preset for the current app and `⇧Tab` to go back. The cycle is the app's dedicated presets in list order followed by the global preset; when the app has no dedicated preset only the global preset exists and `Tab` does nothing.
- Switching restores the default highlight and briefly shows the active preset's name; search, recents, and edit actions all target the preset currently shown.

### Independent appearance and slot count per preset

- Open **Appearance & Layout** and use the **Apply To** picker at the top to select **Global Defaults** or any preset (global or app-specific).
- The layout (rectangle / circle), grid size / outer dot count, slot background / icon / highlight colors, panel size, and folder card size below all apply to the selected target. Changing any item for a preset makes only that item an override for the preset, and the “N custom overrides” badge appears; every untouched item keeps following the global defaults.
- A preset's **Colors** area offers **Follow Global Colors**, and the panel / folder size sliders offer **Follow Global Setting**, to clear that group of overrides. **Follow Global Defaults** at the top clears all appearance overrides for the preset without touching its slots.
- With **Global Defaults** selected, buttons read **Reset Colors** and **Reset to Default (100%)**, restoring the initial global values that apply to all presets without an override for that item.
- Pressing `Tab` / `⇧Tab` in the panel immediately applies that preset's slot count, colors, and size; when the slot count or panel size differs the panel recenters and then takes the new size.
- Appearance overrides live inside each preset and travel with settings export / import; older settings files without the field keep every preset on the global appearance.

### Editing a slot from the panel

- Highlight a slot in the panel and press `⌘E`, or right-click any slot and choose **Edit This Slot…**. The panel closes and Settings opens on **Presets & Slots** with the matching preset, root slot, and folder level selected (including second-level folder children).
- If the settings window is already open it jumps straight to that slot without discarding what you were editing; if the target slot no longer exists, Settings only opens the Presets & Slots page and changes nothing.

### Insert shortcuts (direct insert)

- Select any regular slot or folder child in **Presets & Slots** (folders themselves are not supported). At the bottom of the editor on the right there is an **Insert Shortcut** section: click **Record Shortcut** and press a combination such as `⌘⇧[` or `⌥⌘1`. Press `Esc` to cancel recording, or **Clear** to remove the existing shortcut.
- Recording requires a regular key together with `⌘`, `⌃`, or `⌥` (function keys may be used alone). It is rejected when it equals the open-panel shortcut, the save-selected-text shortcut, or another slot's insert shortcut. Slot's global shortcuts pause while recording so the combination can be captured cleanly.
- Pressing the shortcut in any app does not open the panel; it inserts that slot's text straight into the current app. It shares the normal insertion flow: waiting for the target app to become frontmost, clipboard protection, date/calculator placeholders, the `{calc}` expression prompt, `{|}` cursor placement, the after-insert `Tab` / `Return` / `↓` key, and recording in **Recently Used**.
- What gets inserted is the slot's **Text to insert**, not its icon caption. If a slot only has an icon / caption and a shortcut but no **Text to insert**, pressing the shortcut does not trigger a Slot insert and shows no toast: the key passes straight through to the current app (for example VS Code's own `⌘/` keeps working). Add text to the slot and the shortcut inserts it directly; the **Insert Shortcut** area in the editor shows an orange note for this case.
- Insert shortcuts need Accessibility permission; if the target slot was deleted or its text is empty, pressing the shortcut changes nothing in the current app.

### Key actions (send keys to the current app)

A key action slot does not insert text; it presses a sequence of keys for you, such as `⌘/` to toggle comments, `⇧⌥F` to format the document, or a multi-step chord command like `⌘K` → `⌘C`.

Setting one up:

- Select any regular slot or folder child in **Presets & Slots** (folders themselves are not supported) and choose **Key Action** under **Slot Type** at the top of the editor. The **Text to insert** area becomes **Key Sequence**.
- Click **Add Step** and press a shortcut to record one step; repeat **Add Step** for further steps, up to 8. **Delete** next to a step removes it; press `Esc` while recording to cancel.
- Shifted symbol keys are labelled by their physical key: recording `⌘⇧/` shows `⌘⇧/` instead of `⌘⇧?`; the same physical key is sent, so editors such as VS Code recognize `⌘⇧/` correctly.
- The icon and caption are still editable and identify the action in the panel. The **Insert Shortcut** below binds a trigger shortcut to this action; it is independent from the keys the action sends. For example, you can use `⌥⌘1` to trigger the `⌘/` “toggle comment” action.
- Switching back to **Insert Text** keeps the previous text; recorded action steps are also kept when toggling, so you can switch back and forth freely.

How it runs:

- Clicking, pressing `Space` / `Return`, using a number key, or picking the slot from search closes the panel, waits for the target app to become frontmost, and then sends the key steps in order.
- Pressing the slot's **Insert Shortcut** sends the steps straight to the current app without opening the panel.
- Sending a key sequence never touches the clipboard. Steps are spaced slightly (about 20 ms key-down and 60 ms between steps) so editors reliably recognize chord commands.
- Keys posted by Slot carry an internal tag, so Slot's own global shortcuts ignore them and no dispatch loop can form.
- Accessibility permission is required; selecting a key action with no steps yet shows “This slot has no key steps yet”.

### One-key save of selected text / clipboard

- The **Save Selected Text** card in **Shortcut** records a second global shortcut (optional; unset by default). It must differ from the open-panel shortcut.
- When pressed, Slot reads the selected text of the current app through Accessibility; if there is none, it uses clipboard text instead. The clipboard is never modified.
- Where it goes: the app's own preset if one exists, otherwise the global preset. It prefers the first free visible regular slot of the current layout; when all visible slots are used it takes the first unused root slot in the preset (the toast notes that it is hidden by the current layout); if all 16 root slots are in use it reports that there is no free slot.
- The new slot gets the icon `text.bubble.fill` and a caption made from the first 12 characters of the first line. Saving can be undone with `⌘Z` and is written to settings immediately.
- Without a shortcut, click the menu bar icon and choose **Save Clipboard Text as Slot**; it saves the clipboard text into the matched preset of the last external app.
- Reading the selection needs Accessibility permission; the clipboard is still only read, never written, by this feature.

### Clipboard protection

On by default. Slot briefly borrows the system clipboard for the automatic paste, then restores the previous clipboard content so the inserted text is not left behind. If you copy something new during the paste, Slot will not overwrite it.

When turned off, the slot text stays on the clipboard for manual pasting (which also works without Accessibility permission).

### Settings export / import

- Choose **Export Settings…** in **Permissions & Help → Settings Backup** or the menu bar menu to create a JSON file.
- Choose **Import Settings…** and confirm to replace the current layout, colors, language, shortcut, all presets (including captions, folders, and children), and clipboard setting with the backup.
- If the file is not a valid Slot settings file, Slot shows an error and leaves the current settings unchanged.
- Import fills in missing fields, pads every preset to 16 top-level slots and each folder to its configured capacity, and flattens folder nesting deeper than two levels.
- **Launch at Login** is system login-item state and is not included in the exported JSON.

### Launch at Login

Enable it in **Permissions & Help**. Keep `Slot.app` in the Applications folder; if you move the app, turn the option on again. If macOS requires approval, the settings page shows an **Open Login Items Settings** button.

## FAQ

**The shortcut does nothing?**
Make sure Slot is enabled in **System Settings → Privacy & Security → Accessibility**, then click **Check Again** in **Permissions & Help**. Some shortcuts reserved by macOS cannot be used by Slot; try another combination.

**Picking a slot doesn't insert any text?**
Check whether Accessibility permission has been granted. Without it, the clipboard is left untouched by default. To paste manually, turn off **Restore the clipboard after pasting**. If you picked an empty folder child, Slot shows **This slot has no text yet**.

**Why doesn't my folder expand?**
Make sure the slot really is a folder: its dot has a small chevron badge at the upper-right and a thin inner outline. Hover over it, or move the root highlight onto it with the arrow keys. Folder children cannot be folders themselves.

**How do the arrow keys work inside a folder?**
With the root folder focused, press `→`, `Space`, or `Return` to enter the first visible child. Use the arrow keys to move within the current rows and columns, and `Space` / `Return` to insert. `Esc`, or `←` from the first column, returns to the folder; another `Esc` collapses it. Once placeholders are hidden, focus moves only between configured children.

**I configured a child, why isn't it shown in the panel?**
A child is shown only if it has at least one configured value (an icon caption, inserted text, or an icon that is not a placeholder). Check the editable grid on the left in **Presets & Slots** and fill the empty slot; alternatively, the folder capacity may have been reduced and the child beyond the limit deleted after confirmation.

**How do I reorder slots or move them into and out of folders?**
Drag configured slots directly in the preset editor preview. Dropping onto a folder puts the slot in its first free position; dropping onto a specific child swaps places. Drag a child onto an empty root slot to move it out, or onto another folder to move it in. **Compact** in the header groups configured slots at the front and moves placeholders to the end. If a drag goes wrong, press `⌘Z` to undo and `⇧⌘Z` to redo.

**The folder disappears when I move the pointer toward its children?**
Update to v1.2.1 or later. Earlier versions collapsed the folder while the pointer crossed other top-level slots; hover paths no longer close an expanded folder.

**The library has 377 icons — why doesn't the panel get bigger?**
The candidate library lives in Settings. The panel is still sized by the selected layout and slot count, which you can change under **Appearance & Layout**.

**Can I keep my old settings?**
Yes. Older files have no `label` or `folderItems` fields; they load with empty captions and regular slots. Exporting and re-importing preserves captions and folders.

**Text still shows up on my clipboard?**
By default the previous clipboard is restored after the automatic paste, but the clipboard is briefly replaced by the inserted text (usually for less than a second). If the text stays there, make sure **Restore the clipboard after pasting** is on in **Permissions & Help → Clipboard**. Anything you copy during the paste is never overwritten.

**Do I need to grant permission again after an update?**
Keep the app at a stable path (for example `/Applications/Slot.app`) and keep the same signing identity. Moving the app or changing its signature may require granting Accessibility permission again.

**Launch at Login doesn't work?**
Make sure Slot is in the Applications folder and allowed in **System Settings → General → Login Items**. If you moved the app, turn the option off and on again in Settings.

**How do I move my settings to another Mac?**
Export the settings JSON on the old Mac and import it on the new one. Captions and folders move with it.

**How do I uninstall Slot?**
Quit Slot from the menu bar. If you installed it with Homebrew, run `brew uninstall --cask slot` (adding `--zap` also removes settings, preferences, and caches); otherwise delete `/Applications/Slot.app`. To remove all data as well, delete `~/Library/Application Support/Slot/` and run:

```bash
defaults delete com.ray.slot
```

If Launch at Login is enabled, turn it off in Settings first.

## Data and privacy

Slot runs entirely on your Mac. It does not use the network or upload anything. The icon library ships with the app and searches are local. Settings are stored locally:

```text
~/Library/Application Support/Slot/settings.json
```

First-run state is stored in the user defaults domain `com.ray.slot`. Exported settings files contain the same data as the in-app settings; store them accordingly.

### Settings file structure

The settings file is JSON with backward-compatible fields. Here is a preset fragment containing a caption and a folder (other slots omitted):

```json
{
  "shape": "rectangle",
  "rectSize": 3,
  "language": "english",
  "presets": [
    {
      "id": "B5B7D2A0-9C36-4DB1-8EA0-DA5A2A91C8C2",
      "name": "Global Preset",
      "slots": [
        {
          "icon": "heart.fill",
          "text": "Thanks",
          "label": "Thanks"
        },
        {
          "icon": "folder.fill",
          "text": "",
          "label": "Work",
          "folderCapacity": 9,
          "folderColumns": 3,
          "folderItems": [
            {
              "icon": "envelope.fill",
              "text": "My email is test@example.com",
              "label": "Email"
            }
          ]
        }
      ]
    }
  ]
}
```

- `slots` holds the top-level slots; each preset is saved with at least 16 entries.
- `label` is the icon caption, up to 12 characters; a missing value behaves like an empty string.
- A non-`null` `folderItems` array marks a folder. `folderCapacity` is its capacity (1–16, default 16) and `folderColumns` its column count (1–4, default 4). After normalization, `folderItems` has exactly the configured capacity. A preset allows at most two folder levels: children of a top-level folder may have their own `folderItems`, while children of a level-2 folder never contain folder fields.
- Only configured children are shown: a placeholder with empty caption and text plus a `square.dashed` or `circle.fill` icon is hidden. If `folderCapacity` is smaller than the stored configured children, normalization trims the excess; the settings editor confirms before doing so.
- Unknown fields from newer versions are ignored by older readers; missing new fields use defaults.
- A full export also includes `circleCount`, `slotColor`, `highlightColor`, `textColor`, `panelScale`, `folderScale`, `shortcut`, and `restoreClipboard`. `folderScale` is the independent folder-card scale (0.6–1.5, default 1.0); when missing in older files it defaults to `panelScale`.

### Development-only settings override

Release builds do not read any special environment variables. Debug builds (`swift build` or `./scripts/build_app.sh debug`) honor `SLOT_SETTINGS_PATH=/path/to/settings.json` to redirect the settings file to a temporary location so tests never overwrite everyday settings.

## Build from source

Requires macOS 13 or later and the Xcode command line tools (Swift toolchain).

```bash
./scripts/build_app.sh release
```

The build output is `build/Slot.app`. The project uses the local self-signed certificate under `.signing/` to keep a consistent signature (that directory is in `.gitignore` and is not committed); without it, the script falls back to ad-hoc signing. Put the app at a stable path (for example `/Applications/Slot.app`) before granting Accessibility permission, so rebuilding over it later does not require granting permission again.

Run the automated tests:

```bash
swift test
```

They cover old-settings compatibility, caption/folder encoding and decoding, two-level folder preservation and cleanup beyond two levels, folder capacity/columns and configured-child detection, compact wrapping after placeholders are hidden, empty folders, root/child/grandchild drag reordering and cross-level swaps, second-level card anchoring, compacting, preset undo/redo and undo of adding/deleting presets, date/time formats and offsets, the calculator, the cursor marker, clipboard/random/UUID placeholders, coding compatibility of the after-insert action, key action coding / matching and search, recents, quick capture, pinning/removing recents, pinyin full-spelling/initials search, multiple presets per app and their cycle order, slot insert shortcut coding and match priority, preset appearance overrides / fallback for untouched fields / range clamping, search entry flattening and matching, folder-size independence, all four anchored expansion directions and screen bounds, root/card positions inside the expanded window, and the validity and uniqueness of the built-in SF Symbol library.

## Releasing

Make sure the working tree is clean, and update `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`:

```bash
swift test
./scripts/build_app.sh release
ditto -c -k --keepParent build/Slot.app build/Slot-<version>.zip
hdiutil create -volname "Slot" -srcfolder build/Slot.app -ov -format UDZO build/Slot-<version>.dmg
git add .
git commit -m "Release v<version>"
git tag v<version>
git push origin main --tags
gh release create v<version> build/Slot-<version>.zip build/Slot-<version>.dmg --title "Slot v<version>" --notes-file <release-notes-file>
```

Release notes should list the new features, compatibility notes (macOS 13+, local self-signed/not notarized), and a `Full Changelog` link.

After publishing, update the Homebrew tap: set `version` to the new release in `Casks/slot.rb` of [xiray/homebrew-tap](https://github.com/xiray/homebrew-tap), update `sha256` with the output of `shasum -a 256 build/Slot-<version>.zip`, then commit and push.

## Project structure

```text
Sources/Slot/
  main.swift                  App entry point
  AppDelegate.swift           Menu bar, windows, main menu, lifecycle
  AppModel.swift              Settings model, persistence, preset matching, permission state
  Models.swift                Layout/color/shortcut/preset models and layout geometry
  IconLibrary.swift           Grouped SF Symbols / Emoji candidates and search filtering
  IconPickerView.swift        Searchable icon picker
  FolderChildrenPreview.swift Folder capacity/column preview in Settings
  PresetDragDrop.swift        Drag tokens and reorder/move/compact helpers for the preset editor
  Localization.swift          English and Chinese strings
  LaunchAtLogin.swift         Launch at Login (SMAppService)
  SettingsTransfer.swift      Export / import panels
  HotKeyManager.swift         Global shortcut event tap
  PanelController.swift       Panel presentation, animation, keyboard/mouse handling, folder window expansion
  PanelView.swift             SwiftUI root panel and expanded folder UI
  SettingsView.swift          Settings tabs and preset editor
  SlotTextEditor.swift        Multi-line editor for slot text
  OnboardingView.swift        Onboarding walkthrough
  AppPickerView.swift         App picker
  PasteService.swift          Clipboard handling and automatic pasting
  Helpers.swift               Icons, key caps, toast, and other shared views
Tests/SlotTests/
  SlotModelTests.swift        Data compatibility, icon library, and folder geometry tests
Resources/Info.plist          App configuration
scripts/build_app.sh          Builds the .app bundle
scripts/make_icon.swift       Generates the app icon
README.md / README.en.md      Chinese and English READMEs
```

## License

[MIT](LICENSE) © 2026 xiray
