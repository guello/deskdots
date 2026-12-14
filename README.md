# Desktops

A macOS menu-less agent app that shows iPhone-style page dots under the notch when you switch desktops, and moves the focused window to another desktop with a shortcut.

## Features

- Page dots on an interactive Liquid Glass capsule under the notch, one dot per space, on the display that switched. The dots appear when a switch starts, stay for 2 seconds after the last switch, and each switch resets the timer.
- The current-page highlight slides between the dots, and follows the fingers during a trackpad swipe.
- The capsule zooms when the pointer is on it, and a click on a dot switches to that desktop.
- The dot sizes and spacing match the iOS 26 Home Screen page control: 6 pt dots, 14 pt between centers, and a 30 pt capsule.
- `⌃⌥←` and `⌃⌥→` move the focused window to the previous or next desktop. `⌃⌥1` to `⌃⌥9` move it to desktop N.
- Open at login through `SMAppService`.

## Requirements

- macOS 26 or later.
- Xcode Command Line Tools. Xcode is not necessary.

## Build and install

```sh
scripts/build.sh --install
```

The script builds `.build/Desktops.app`, signs it ad hoc, copies it to `~/Applications`, and opens it. Open the app again from Spotlight or Finder to show its settings.

## Permissions

Moving windows and starting the dots with the slide need Accessibility access: System Settings > Privacy & Security > Accessibility. Without it, the dots show only at the end of each slide.

The build script signs with the "Desktops Local Signing" certificate from the login keychain when it exists, so Accessibility access stays valid after a rebuild. Without the certificate, it signs ad hoc, and each rebuild resets Accessibility access. The first signed build asks for keychain access: choose Always Allow.

Numbered desktops need their "Switch to Desktop N" shortcut turned on in System Settings > Keyboard > Keyboard Shortcuts > Mission Control. The app reads the configured Mission Control shortcuts each time it moves a window.

## How it works

- `Sources/SkyLight` declares the private SkyLight calls: one reads the Space layout, and others put the overlay panel in its own space layer. They act only on the app's own windows, so System Integrity Protection can stay on.
- `Spaces.swift` and `DesktopStore.swift` read the layout and detect which display changed.
- `SwitchMonitor.swift` watches key presses for the Mission Control shortcuts and horizontal Dock swipe gestures, so the dots start with the slide. The system posts its space-change notification only at the end of the slide, so Mission Control clicks still show the dots late.
- The sign of the Dock swipe progress differs between macOS versions and the natural scrolling setting. `AppDelegate.swift` learns it from each swipe that changes the desktop and stores it in `UserDefaults`.
- `DesktopHUD.swift` draws the page dots. Its panel lives in a separate SkyLight space layer, so it stays still while the desktops slide.
- `WindowMover.swift` registers the Carbon hotkeys. To move a window, it holds the title bar with synthetic mouse events and sends the Mission Control shortcut, so the system does the move.
- `SettingsView.swift` is the settings window. The SDK `@State` macro needs Xcode, so view state lives in `DesktopStore`.
