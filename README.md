# Crosswall

Open **Crosswall.app** to put a PS3-style launcher on your desktop across all displays. It runs directly from this folder, adds a controller icon to the menu bar, and leaves your system wallpaper, login items, and lock screen untouched.

You can quit from the menu bar icon or the Settings category. Make sure to quit before moving or deleting this folder.

## Build and run

On macOS 14 or later with Xcode Command Line Tools installed, run

```sh
git clone https://github.com/bjornarvikhagen/crosswall.git
cd crosswall
./build.sh
open Crosswall.app
```

Crosswall runs independently of Daywall. Quitting reveals your existing desktop.

## Controls

- Click a category, then click an app to open it. Each category remembers your last selection until you quit or your display setup changes.
- Press **Control + Option + Space** (or choose **Show Crosswall** from the menu bar) to bring the launcher to the front on whichever display your cursor is on.
- Use **← →** to switch categories, **↑ ↓** to move through items, and **Return** or **Space** to launch. Scrolling works too.
- Press **Esc** to send the launcher back to the desktop, or **Command + Q** to quit when focused.

Because the menu sits on the desktop, it blocks desktop icons underneath its clickable area. Quit Crosswall if you need to reach them. Background waves pause when covered by windows and respect macOS Reduce Motion.

## Customization

Open **Crosswall Settings…** from the menu bar, the Settings category, or with **Command + ,** while focused.

- In **Menu**, add, remove, reorder, or move shortcuts between categories, pick a starting category, or uncheck a category to hide it without losing its items.
- In **Appearance**, preview changes live: pick a wallpaper (or reset to the default), switch between Fill and Fit, adjust dimming, and hide or pause the waves.
- **Menu zoom** scales icons, labels, and spacing from 40% to 125% independently of display resolution. **Fit** (the default) sizes each display to its longest visible category, down to 40%.

Settings and a local copy of your wallpaper are saved in `~/Library/Application Support/Crosswall/Settings.plist`, so moving or deleting the original image won't break anything.

## Development

Crosswall is written in Swift with AppKit and a local WebKit view. Building requires macOS 14+ and Xcode Command Line Tools.

- `Sources/Catalog.swift`: default categories and shortcuts
- `Sources/Settings.swift`: settings window
- `Sources/Preferences.swift`: preferences and wallpaper storage
- `Menu/`: launcher UI and styling

To rebuild, quit Crosswall, run `./build.sh`, and reopen the app. You can optionally regenerate the app icon with `swift Tests/MakeIcon.swift`.

To render previews and test navigation without launching any apps, run this from a logged-in macOS terminal:

```sh
./Crosswall.app/Contents/MacOS/Crosswall --check /tmp/CrosswallPreviews
```
