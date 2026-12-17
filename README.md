<div align="center">
  <img src="Resources/Logo.svg" alt="Deskdots icon" width="128" height="128">
  <h1>Deskdots</h1>
  <p>macOS app that shows iPhone-style page dots under the notch when you switch desktops.</p>
</div>

- The current dot changes as the desktop slides. Click a dot to go to its desktop.
- On a display without a notch, the dots show under the menu bar.
- `⌃⌥←` and `⌃⌥→` move the focused window to the previous or next desktop. `⌃⌥1` to `⌃⌥9` move it to desktop N. You can change `⌃⌥` in the settings, or turn the shortcuts off.
- The Mac beeps when Deskdots cannot move the window, for example a full-screen window, or when desktop N is on another display.
- Right-click the dots for the settings. When the dots are hidden or off, open Deskdots again from Spotlight or Finder.
- The dots and the settings follow the appearance and the Liquid Glass setting of macOS. In the settings, you can select Light or Dark, or your own Liquid Glass value.
- The app opens at login. You can turn this off in the settings.

## Install

You need macOS 27 or later.

1. Download `Deskdots.zip` from the [latest release](https://github.com/guello/deskdots/releases/latest) and open it.
2. Move Deskdots to the Applications folder and open it. macOS blocks it, because Apple has not notarized the app.
3. Click Open Anyway in System Settings > Privacy & Security.

To build the app yourself, you need the Xcode Command Line Tools:

```sh
git clone https://github.com/guello/deskdots.git
cd deskdots
Scripts/build.sh --install
```

Then turn on Deskdots in System Settings > Privacy & Security > Accessibility. Without this access, the dots still show when the desktop slides, but you cannot click a dot or move a window.

For `⌃⌥1` to `⌃⌥9`, turn on the "Switch to Desktop N" shortcuts in System Settings > Keyboard > Keyboard Shortcuts > Mission Control.

To keep Accessibility access after a rebuild, create a self-signed code signing certificate with the name "Deskdots Local Signing" in your login keychain.

## Privacy

- Deskdots uses Accessibility access to see the desktop shortcuts and trackpad swipes, to switch desktops, and to move the focused window.
- It reads key presses only while the modifier keys of a desktop shortcut are down. It stores no keys.
- It has no network code and collects no data.

## Private macOS functions

macOS has no public way to read the list of desktops or to show dots above a moving desktop. Deskdots uses private functions for this, so a macOS update can break it. System Integrity Protection can stay on.

## Uninstall

1. Turn off "Open at login" in the settings, then quit Deskdots.
2. Delete Deskdots from the Applications folder.
3. Remove Deskdots from System Settings > Privacy & Security > Accessibility.
4. Run `defaults delete dev.guello.deskdots` to delete the settings.

## License

[MIT](LICENSE)
