# Slot

[中文](README.md) | **English**

[![Latest release](https://img.shields.io/github/v/release/xiray/slot)](https://github.com/xiray/slot/releases/latest)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
[![License](https://img.shields.io/github/license/xiray/slot)](LICENSE)

Slot is a small macOS menu bar utility: press a global shortcut to open a floating panel, pick a slot with the mouse or keyboard, and the saved text is inserted into the app you were using.

## Features

- **Two layouts**
  - Rectangle: a 1×1 to 4×4 grid of circular buttons
  - Circle: a center slot plus 0–9 surrounding dots (8 dots plus the center by default)
- **Global shortcut**: `⌃⇧` (Control + Shift) by default; record a new one in Settings. Modifier-only shortcuts need at least two modifiers; shortcuts with a regular key need at least one of `⌘`, `⌃`, or `⌥`.
- **Transparent panel**: no background plate or container; the dots float directly over the current desktop or app
- **Ways to choose a slot**
  - Hover to highlight, click to insert
  - Arrow keys move the highlight in the spatial direction
  - Number keys insert directly (when there are 10 slots or fewer; 3×3 follows the numeric keypad layout)
  - `Space` / `Return` insert the highlighted slot; `Esc` hides the panel
  - Clicking outside the panel also dismisses it
- **App presets**: Slot automatically matches a preset to the app you are using, falling back to the global preset
- **Multi-line text**: slot text can contain line breaks and is inserted as-is; press `Return` while editing, or click **Insert Line Break** to add one at the cursor
- **Clipboard protection**: after an automatic paste, the previous clipboard is restored by default so the inserted text is not left behind; can be turned off in **Permissions & Usage → Clipboard**
- **Launch at Login**: enable it in **Permissions & Usage** to start Slot in the background when you log in to macOS
- **Settings export / import**: export the language, layout, colors, shortcut, all presets, and clipboard setting to a JSON file, or restore from one
- **English and Chinese UI**: switch at any time from Onboarding or Settings; changes take effect immediately
- **Smooth animations**: the panel scales and fades in and out, and the selected/hovered slot is highlighted
- **Settings**
  - **Appearance & Layout**: rectangle / circle layout, grid size, outer dot count, panel size (60%–150%, default 100%), colors
  - **Presets & Slots**: the global preset plus per-app presets, with an icon (SF Symbols or Emoji) and text for each slot
  - **Shortcut**: record and reset the global shortcut
  - **Permissions & Usage**: Accessibility permission, interface language, clipboard protection, Launch at Login, settings import / export
- **Onboarding**: a paged walkthrough on first launch that can be skipped, and reopened later from the menu bar menu
- **Menu bar menu**: Open Panel, Accessibility warning (when not granted), Settings, Onboarding, Export Settings, Import Settings, Quit

## Installation

### Requirements

- macOS 13 or later
- Accessibility permission is used to listen for the global shortcut and perform automatic pasting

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

Clipboard protection defaults to leaving no text behind: without Accessibility permission, picking a slot does not touch the clipboard. For manual pasting, turn off **Restore the clipboard after pasting** in **Permissions & Usage → Clipboard**; picking a slot will then copy its text to the clipboard.

## Usage

1. In any app with a text field, press `⌃⇧` to open the panel (the shortcut can be changed in Settings).
2. Choose a slot by clicking it, using the arrow keys with `Space` / `Return`, or pressing a number key.
3. Slot inserts that slot's text into the app you were using. Press `Esc` or click outside the panel to dismiss it.
4. The active preset follows the current app, falling back to the global preset when no app-specific preset matches.

Click the grid icon in the menu bar to open the panel, open Settings, view Onboarding, export or import settings, or quit.

### Multi-line text

Edit slot text in **Presets & Slots**:

- The text box supports multiple lines; press `Return` to add a line break.
- You can also place the cursor where you want it and click **Insert Line Break**.
- The character and line counts are shown below the editor.
- When you pick the slot, the text—including line breaks—is inserted as-is.

### Clipboard protection

On by default. Slot briefly borrows the system clipboard for the automatic paste, then restores the previous clipboard content so the inserted text is not left behind. If you copy something new during the paste, Slot will not overwrite it.

When turned off, the slot text stays on the clipboard for manual pasting (which also works without Accessibility permission).

### Settings export / import

- Choose **Export Settings…** in **Permissions & Usage → Settings Backup** or the menu bar menu to create a JSON file.
- Choose **Import Settings…** and confirm to replace the current layout, colors, language, shortcut, all presets, and clipboard setting with the backup.
- If the file is not a valid Slot settings file, Slot shows an error and leaves the current settings unchanged.
- **Launch at Login** is system login-item state and is not included in the exported JSON.

### Launch at Login

Enable it in **Permissions & Usage**. Keep `Slot.app` in the Applications folder; if you move the app, turn the option on again. If macOS requires approval, the settings page shows an **Open Login Items Settings** button.

## FAQ

**The shortcut does nothing?**
Make sure Slot is enabled in **System Settings → Privacy & Security → Accessibility**, then click **Check Again** in **Permissions & Usage**. Some shortcuts reserved by macOS cannot be used by Slot; try another combination.

**Picking a slot doesn't insert any text?**
Check whether Accessibility permission has been granted. Without it, the clipboard is left untouched by default. To paste manually, turn off **Restore the clipboard after pasting**.

**Text still shows up on my clipboard?**
By default the previous clipboard is restored after the automatic paste, but the clipboard is briefly replaced by the inserted text (usually for less than a second). If the text stays there, make sure **Restore the clipboard after pasting** is on in **Permissions & Usage → Clipboard**. Anything you copy during the paste is never overwritten.

**Do I need to grant permission again after an update?**
Keep the app at a stable path (for example `/Applications/Slot.app`) and keep the same signing identity. Moving the app or changing its signature may require granting Accessibility permission again.

**Launch at Login doesn't work?**
Make sure Slot is in the Applications folder and allowed in **System Settings → General → Login Items**. If you moved the app, turn the option off and on again in Settings.

**How do I move my settings to another Mac?**
Export the settings JSON on the old Mac and import it on the new one.

**How do I uninstall Slot?**
Quit Slot from the menu bar, then delete `/Applications/Slot.app`. To remove all data as well, delete `~/Library/Application Support/Slot/` and run:

```bash
defaults delete com.ray.slot
```

If Launch at Login is enabled, turn it off in Settings first.

## Data and privacy

Slot runs entirely on your Mac. It does not use the network or upload anything. Settings are stored locally:

```text
~/Library/Application Support/Slot/settings.json
```

First-run state is stored in the user defaults domain `com.ray.slot`. Exported settings files contain the same data as the in-app settings; store them accordingly.

## Build from source

Requires macOS 13 or later and the Xcode command line tools (Swift toolchain).

```bash
./scripts/build_app.sh release
```

The build output is `build/Slot.app`. The project uses the local self-signed certificate under `.signing/` to keep a consistent signature (that directory is in `.gitignore` and is not committed); without it, the script falls back to ad-hoc signing. Put the app at a stable path (for example `/Applications/Slot.app`) before granting Accessibility permission, so rebuilding over it later does not require granting permission again.

## Project structure

```text
Sources/Slot/
  main.swift                App entry point
  AppDelegate.swift         Menu bar, windows, main menu, lifecycle
  AppModel.swift            Settings model, persistence, preset matching, permission state
  Models.swift              Layout/color/shortcut/preset models and layout geometry
  Localization.swift        English and Chinese strings
  LaunchAtLogin.swift       Launch at Login (SMAppService)
  SettingsTransfer.swift    Export / import panels
  HotKeyManager.swift       Global shortcut event tap
  PanelController.swift     Panel presentation, animation, keyboard and mouse interaction
  PanelView.swift           SwiftUI panel UI
  SettingsView.swift        Settings window with four tabs
  SlotTextEditor.swift      Multi-line editor for slot text
  OnboardingView.swift      Onboarding walkthrough
  AppPickerView.swift       App picker
  PasteService.swift        Clipboard handling and automatic pasting
  Helpers.swift             Icons, key caps, toast, and other shared views
Resources/Info.plist        App configuration
scripts/build_app.sh        Builds the .app bundle
scripts/make_icon.swift     Generates the app icon
README.md / README.en.md   Chinese and English READMEs
```

## License

[MIT](LICENSE) © 2026 xiray
