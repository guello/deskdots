# Desktops

A macOS menu-less agent app that shows iPhone-style page dots under the notch when you switch desktops, and moves the focused window to another desktop with a shortcut.

## Features

- Page dots directly under the notch, one dot per space, on the display that switched. The dots appear when a switch starts, stay for 2 seconds after the last switch, and each switch resets the timer.
- Each dot is a semi-transparent white disc on a light dark base with a hairline edge, so it stays legible on light and dark content and takes a tint from it.
- The dots come down from under the notch, center first, and go back up into it when they hide.
- The dots do not move. The current dot crossfades in place while the desktop slides, and the crossfade follows the fingers during a trackpad swipe.
- The dots zoom when the pointer is on them, and a click on a dot switches to that desktop.
- Settings > Dot style > Tune opens a window with sliders for the size, position, look, and motion of the dots. The dots stay visible while it is open. The app keeps the changed values in `UserDefaults` after it quits, Reset returns to the built-in values, and Copy Values copies the current values as Swift code for `PageDotsStyle.swift`.
- `⌃⌥←` and `⌃⌥→` move the focused window to the previous or next desktop. `⌃⌥1` to `⌃⌥9` move it to desktop N.
- Open at login through `SMAppService`.

## Requirements

- macOS 26 or later.
- Xcode Command Line Tools. Xcode is not necessary.

## Build and install

```sh
scripts/build.sh --install
```

The script builds `.build/Desktops.app`, signs it, copies it to `~/Applications`, and opens it. Open the app again from Spotlight or Finder to show its settings.

## Icon

`scripts/icon/render.swift` draws the icon with Core Graphics. `scripts/icon/build.sh` renders it and writes `Resources/AppIcon.icns`. Run it after a change to the renderer.

## Permissions

Moving windows and starting the dots with the slide need Accessibility access: System Settings > Privacy & Security > Accessibility. Without it, the dots show only at the end of each slide.

The build script signs with the "Desktops Local Signing" certificate from the login keychain when it exists, so Accessibility access stays valid after a rebuild. Without the certificate, it signs ad hoc, and each rebuild resets Accessibility access. The first signed build asks for keychain access: choose Always Allow.

Numbered desktops need their "Switch to Desktop N" shortcut turned on in System Settings > Keyboard > Keyboard Shortcuts > Mission Control. The app reads the configured Mission Control shortcuts each time it moves a window.

## How it works

- `Sources/SkyLight` declares the private SkyLight calls: one reads the Space layout, and others put the overlay panel in its own space layer. They act only on the app's own windows, so System Integrity Protection can stay on.
- `Spaces.swift` and `DesktopStore.swift` read the layout and detect which display changed.
- `SwitchMonitor.swift` watches key presses for the Mission Control shortcuts and horizontal Dock swipe gestures, so the dots start with the slide. The system posts its space-change notification only at the end of the slide, so Mission Control clicks still show the dots late.
- The sign of the Dock swipe progress differs between macOS versions and the natural scrolling setting. `AppDelegate.swift` learns it from each swipe that changes the desktop and stores it in `UserDefaults`.
- During a desktop slide, the window server shows no new window content until the slide ends, but it still applies window position and transparency changes. So each dot is two small windows from `DotWindow.swift`: a base dot and a highlight. `DesktopHUD.swift` animates only window positions and transparency, with the springs in `Spring.swift` on a 120 Hz timer. The windows live in a separate SkyLight space layer, so they stay still while the desktops slide.
- `PageDotsStyle.swift` holds the default values of all dot settings. `DotsTuningView.swift` is the tuning window.
- `WindowMover.swift` registers the Carbon hotkeys. To move a window, it holds the title bar with synthetic mouse events and sends the Mission Control shortcut, so the system does the move.
- `SettingsView.swift` is the settings window. The SDK `@State` macro needs Xcode, so view state lives in `DesktopStore`.
