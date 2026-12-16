# Deskdots

A macOS app that shows iPhone-style page dots under the notch when you switch desktops.

- The current dot changes as the desktop slides. Click a dot to go to its desktop.
- `⌃⌥←` and `⌃⌥→` move the focused window to the previous or next desktop. `⌃⌥1` to `⌃⌥9` move it to desktop N. You can change `⌃⌥` in the settings, or turn the shortcuts off.
- Right-click the dots for the settings.
- The app opens at login. You can turn this off in the settings.

## Install

You need macOS 27 or later and the Xcode Command Line Tools.

```sh
Scripts/build.sh --install
```

Then turn on Deskdots in System Settings > Privacy & Security > Accessibility. For `⌃⌥1` to `⌃⌥9`, also turn on the "Switch to Desktop N" shortcuts in System Settings > Keyboard > Keyboard Shortcuts > Mission Control.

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
