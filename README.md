# Vesper

Vesper is a PS3-style app launcher for macOS. It runs on every display, adds a controller icon to the menu bar, and leaves your system wallpaper, login items, and lock screen untouched.

Choose **Quit Vesper** from the controller menu or the Settings category to reveal your desktop. Quit before moving or deleting the app.

## Build and run

On macOS 14 or later with Xcode Command Line Tools installed, run

```sh
git clone https://github.com/bjornarvikhagen/vesper.git
cd vesper
./build.sh
open Vesper.app
```

## Controls

- Click a category, then click an app to open it. Each category remembers your last selection until you quit or your display setup changes.
- Press **Control + Option + Space** (or choose **Show Vesper** from the menu bar) to bring the launcher to the front on whichever display your cursor is on.
- Use **← →** to switch categories, **↑ ↓** to move through items, and **Return** or **Space** to launch. Scrolling works too.
- Press **Esc** to send the launcher back to the desktop, or **Command + Q** to quit when focused.

Because the menu sits on the desktop, it blocks desktop icons underneath its clickable area. Quit Vesper if you need to reach them. Background waves pause when covered by windows and respect macOS Reduce Motion.

## Customization

Open **Vesper Settings…** from the menu bar, the Settings category, or with **Command + ,** while focused.

- In **Menu**, add, remove, reorder, or move shortcuts between categories, pick a starting category, or uncheck a category to hide it without losing its items.
- In **Appearance**, preview changes as you pick a wallpaper (or reset to the default), switch between Fill and Fit, adjust dimming, and hide or pause the waves.
- **Menu zoom** scales icons, labels, and spacing from 40% to 125% independently of display resolution. **Fit** (the default) sizes each display to its longest visible category, down to 40%.

Settings and a local copy of your wallpaper are saved in `~/Library/Application Support/Vesper/Settings.plist`, so moving or deleting the original image won't break anything.

## Live desktop

**Settings → Live** lets you switch each feature on or off.

- Pick which of the clock, date, battery and temperature appear at the top right. Macs without a battery omit that indicator.
- Open **Today** and select a row for weather, today's schedule, the next meeting or sunrise and sunset. Use the arrows to page through meetings and **Esc** to go back. Hide meeting titles to show “Busy” instead.
- Tint the waves according to the sun's position, show rain or snow and add an aurora at night when the forecast is strong. The aurora is an estimate based on latitude and predicted geomagnetic activity.
- **Ambient mode** fades out the menu and playback controls after 60 seconds by default. Set a delay between 15 seconds and 5 minutes. Moving the mouse or pressing a key brings the menu back.
- **Now Playing** shows the track, artwork when available and transport controls for an open Spotify or Music app. Allow Automation when macOS asks. You can change access in System Settings → Privacy & Security → Automation.

Weather uses wttr.in for city search or IP-based location, MET Norway for local forecasts and NOAA for the aurora forecast. Spotify artwork comes from Spotify's image service. For meetings, supply a private HTTPS calendar subscription URL in Live settings or use the existing feed if detected. The URL is sensitive. Vesper stores a custom link in the local settings file and caches weather and calendar data in `~/Library/Application Support/Vesper/Cache`. Turning off meetings stops calendar refreshes. Cached data can appear while offline.

## Development

Vesper is written in Swift with AppKit and a local WebKit view. Building requires macOS 14+ and Xcode Command Line Tools.

- [`Sources/Catalog.swift`](Sources/Catalog.swift) contains the default categories and shortcuts.
- [`Sources/Settings.swift`](Sources/Settings.swift) contains the settings window.
- [`Sources/Preferences.swift`](Sources/Preferences.swift) contains the preferences and wallpaper storage.
- [`Menu/`](Menu/) contains the launcher UI and styling.

To rebuild, quit Vesper, run `./build.sh`, and reopen the app. You can optionally regenerate the app icon with `swift Tests/MakeIcon.swift`.

To render previews and test navigation without launching any apps, run the following from a logged-in macOS terminal.

```sh
./Vesper.app/Contents/MacOS/Vesper --check /tmp/VesperPreviews
```
