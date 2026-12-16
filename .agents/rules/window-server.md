# Window server

Scope: `Sources/SkyLight` and these files of `Sources/Deskdots`:

- Dot windows: `DesktopHUD.swift`, `DotWindow.swift`, `DotLayer.swift`, `GlassLayer.swift`.
- Slides and input: `AppDelegate.swift`, `SlideTracker.swift`, `SwitchMonitor.swift`, `MissionControlShortcut.swift`, `DisplaySpaces.swift`.
- Window moves: `WindowMover.swift`, `MoveKeys.swift`.

These facts come from tests and screen recordings on macOS 27. Apple does not document them.

## Flow

1. `SwitchMonitor` sees a Mission Control shortcut and calls `DesktopHUD.reveal`. This shows the dots and moves nothing.
2. `SlideTracker` measures the direction of the slide and calls `DesktopHUD.follow` with the index of the desktop that comes into view.
3. During a trackpad swipe, `DesktopHUD.track` follows the fingers, and the tracker is ignored until the swipe ends.
4. `activeSpaceDidChange` sets the final desktop. The system posts it only at the end of a slide or of a chain of slides.

## Dot windows

- During a slide, the window server shows no new window content. It applies only window position and transparency changes.
- So each dot is three small windows: inactive, hovered and active. Animate only their position and `alphaValue` while a slide can run.
- The window server puts windows at whole points. The hover zoom therefore moves and scales the layers, not the windows.
- The dots live in their own SkyLight space at absolute level 1. At level 0, a window that moves to another desktop covers them.
- `GlassLayer` uses the private `glassBackground` filter of `NSGlassEffectView`, because the public view has no control of blur and tint.
- `DotLayer` cuts glass, fill, border and rim with one round mask, and draws each of them 1 point past it. A second round edge makes the dots look jagged.
- Give each glass layer its own `groupName`. With a shared name, the dots show gray squares.
- Pin each new overlay window with `DesktopHUD.pin`, or it slides away with the desktop.

## Slide tracker

- Each desktop has eight 1-point windows at the top edge. Their occlusion changes give the slide position in real time.
- Keep these windows at the normal window level. From level 3 up, macOS shows them on all desktops.
- The samples come at uneven times, so never drive an animation with the measured position. Use it only to select the target desktop.
- These windows must keep `.stationary`. Without it, Mission Control shows the app icon.
- Never use `.transient` for them, because they then leave their desktop.
- `SentinelWindow` overrides `constrainFrameRect`, because AppKit moves small windows out of the menu bar strip.
- About 1.4 s after a slide, all windows of a desktop report hidden at once. `position(of:changed:on:)` ignores the empty set on purpose.

## Input

- Read the Mission Control shortcuts from `com.apple.symbolichotkeys` each time. The user can change them or turn them off.
- A synthetic arrow shortcut needs `.maskSecondaryFn`. Without it, the system ignores the key.
- `RegisterEventHotKey` also accepts a combination that macOS uses. `MoveKeys` therefore removes those that `CopySymbolicHotKeys` lists as enabled.
- The sign of the Dock swipe progress depends on the macOS version and the scroll direction. The app learns it in `swipeSign`.
- To reach a distant desktop, post one arrow shortcut, wait for `activeSpaceDidChange`, then post the next. The system ignores some presses of a burst.
- macOS numbers the desktops over all displays. Use `desktopNumber(of:)`, never the index on one display.
- Without Accessibility access, the event taps do not start. The dots then show only when the tracker sees the slide move.

## Window moves

- `WindowMover` holds the title bar with mouse events and posts the Mission Control shortcut, so the system moves the window.
- Before the press, it checks that the target desktop exists and that no mouse button is down.
- It also checks that the grab point hits the focused window. Without this check, the app can drag another window.
- It releases the mouse 50 ms after the space change, after 1 s when no change comes, and when the app quits.
- Keep all three release paths, or the mouse stays down.
