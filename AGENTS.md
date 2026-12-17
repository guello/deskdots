# Deskdots

A macOS 27+ agent app in Swift 6 and SwiftPM. It shows page dots under the notch for the current desktop, and moves the focused window to another desktop.

## Commands

| Command                                               | Result                                                                                                    |
| ----------------------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| `pnpm install`                                        | Installs commitlint and turns on the Git hooks in `.githooks/`.                                           |
| `swift build`                                         | Checks that the code compiles. It makes no app bundle.                                                    |
| `swift test`                                          | Runs the tests of the logic that needs no screen. It needs Xcode.                                         |
| `swift format -i -r Package.swift Sources Tests`      | Formats the Swift code with the default rules of the toolchain.                                           |
| `swift format lint -s -r Package.swift Sources Tests` | Checks the format and the style. It must print nothing.                                                   |
| `Scripts/build.sh`                                    | Builds and signs the public version in `.build/Deskdots.app`.                                             |
| `Scripts/build.sh --install`                          | Does the same, then quits the running app, replaces it in `/Applications` and opens it.                   |
| `Scripts/build-icon.sh`                               | Compiles `Resources/AppIcon.icon` into `Assets.car`. Run it only after an icon change.                    |

- Add `--tune` to `Scripts/build.sh` for the Tune window. Use it for each install on the Mac of the owner, never for a release.
- Name each Swift file after its main type, and each test file after the type that it tests.
- After a behavior change, run the format check and the tests, install the app and give the user the hand checks that apply.

## Rule files

Before you start a task, read the file in each row that applies:

| Work                                                            | Read                             |
| --------------------------------------------------------------- | -------------------------------- |
| Dots, slides, shortcuts, swipes, window moves or SkyLight calls | `.agents/rules/window-server.md` |
| Events, timers, animation, or CPU, battery and memory use       | `.agents/rules/performance.md`   |
| A check of a behavior change in the installed app               | `.agents/rules/hand-checks.md`   |

## Constraints

- At rest, the app must use no CPU time. Never add a timer, a poll or a key listener that runs when nothing changes.
- Never move the current dot from a key press, because the system ignores some fast presses. Only a measured slide or a space change moves it.
- Use SkyLight calls only on the windows of this app, so that System Integrity Protection can stay on.
- Add each new SkyLight function to `SkyLightIsAvailable`, so that the app shows a message when macOS removes it.
- Keep the bundle ID `dev.guello.deskdots` and the certificate "Deskdots Local Signing". A change to one of them resets Accessibility access.
- Keep `Scripts/build.sh` free of Xcode-only tools. Only the icon script can need Xcode.
- Do not use the SwiftUI `@State` macro, because it needs Xcode. Put view state in `DesktopStore`.

## Settings and dot style

- `ThemeLook.swift` holds the light and the dark look: one `DotLook` for each dot state.
- The capsule is an `NSGlassEffectView`, so that its glass is the glass of macOS. Give it no color, filter or tuned value of our own, except the `press` settings.
- Keep the default of each `press` setting at 1, which is the press effect of macOS with no change.
- `DotsStyle.swift` holds the settings that both themes share, such as sizes and timing. `DotLook.swift` holds the defaults that all states share.
- A new setting also needs a `Tunable` entry in `Tunable.swift`, or a `LookTunable` entry when each state has its own value.
- `AppearanceSwitcher` selects the theme. It is the only code that sets `NSApp.appearance`.
- The Appearance and Liquid Glass rows copy System Settings, so compare a change to them with that pane.
- `GlassTint` saves the Liquid Glass value under `NSGlassTintAmount`, the key of macOS, in the defaults of this app. With Auto, the key is absent and macOS gives the value.
- The Tune window is an internal tool. Keep its code inside `#if TUNING`, and do not document it as a feature of the public version.
- Saved slider values win over the defaults, so a changed default can show no effect on this Mac.
- Never delete the saved `style` values without a question first: they are the tuning of the user.

## Tests on the live desktop

- Ask before you send synthetic keys or mouse events. They switch the real desktops and can move the windows of the user.
- Measure the motion of the dots on a screen recording. Logs show what the app sent, not what the screen showed.

## Commits

- Use Conventional Commits, such as `feat: keep tuned dot values after relaunch`.
- `commitlint.config.ts` holds the permitted scopes. The header and each body line have at most 72 characters.

## Releases

1. Each push to `main` updates one release pull request with the next version, `CHANGELOG.md` and `Info.plist`. Never edit these by hand.
2. A merge of that pull request starts the build in `release.yml`, which signs the app and publishes the release.

- Only `feat`, `fix`, `perf` and `revert` commits show in the changelog, so write their headers for a user of the app.
- The `release` environment holds `SIGNING_CERTIFICATE` and `SIGNING_CERTIFICATE_PASSWORD`. Use them in no other workflow or job.
- A published release cannot change. To correct one, release a new version.
