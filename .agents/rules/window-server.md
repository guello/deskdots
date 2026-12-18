# Window server

Scope: `Sources/SkyLight` and these files of `Sources/Deskdots`:

- Dot windows: `DesktopHUD.swift`, `OverlayWindow.swift`, `OverlayPanel.swift`, `DotView.swift`, `DotLayer.swift`, `GlassFlex.swift`, `GlassTint.swift`, `PressGlow.swift`.
- Slides and input: `AppDelegate.swift`, `Trip.swift`, `Slide.swift`, `SlideTracker.swift`, `SwitchMonitor.swift`, `MissionControlShortcut.swift`, `DisplaySpaces.swift`.
- Window moves: `WindowMover.swift`, `MoveKeys.swift`.

These facts come from tests and screen recordings on macOS 27. Apple does not document them.

## Flow

1. `SwitchMonitor` sees a Mission Control shortcut or the start of a swipe and calls `DesktopHUD.reveal`. This shows the dots and moves nothing.
2. `SlideTracker` measures the direction of the slide and calls `DesktopHUD.follow` with the index of the desktop that comes into view.
3. While the fingers hold the desktop (`SlideTracker.isHeld`), the current dot changes past the middle of the slide. After that, it goes ahead in the direction of the slide.
4. `activeSpaceDidChange` sets the final desktop, but not while a slide moves.

A click on a dot starts a `Trip`. The first measured slide lights the clicked dot, and the app posts the next arrow until the slide gets there.

## Dot windows

- During a slide, the window server shows no new window content. It applies only window position and transparency changes.
- So the capsule is one small window, and each dot is three: inactive, hovered and active. Animate only their position and transparency while a slide can run.
- Move and fade these windows only through `OverlayFrame`. It sends all changes of a frame in one SkyLight transaction, so that the parts stay together.
- Never read `panel.frame` to place a window. AppKit sometimes takes over the moved position, and the window then climbs with each show. `OverlayWindow` keeps its own rest position.
- Use `panel.alphaValue` when a window appears from transparency 0 or goes back to it. With only a SkyLight change, its content stays blank.
- The window server puts windows at whole points. The hover zoom is therefore a Core Animation spring on the `sublayerTransform` of each window.
- The dots live in their own SkyLight space at absolute level 1. At level 0, a window that moves to another desktop covers them.
- The height and timing of the capsule copy the page dots of the iPhone home screen. They come from a screen recording. The side padding is the tuning of the owner.
- `NSGlassEffectView` has one look for an active window and one for an inactive window. System Settings shows the active look.
- `OverlayPanel` reports a key and main appearance, so that the capsule keeps the active look while another app is active.
- Keep `glassMargin` around the capsule. The shadow and the outer refraction of the glass draw outside its edge.
- macOS saves its Liquid Glass slider as the global default `NSGlassTintAmount`, from 0 to 1. The same key in the defaults of an app wins over it.
- AppKit reads a new value only after the local notification `NSGlassEffectDiffusionDidChangeNotification`. `GlassTint.use` posts it.
- The value applies to all glass of the app, also in the settings window.
- The press and drag effect is `effectIsInteractive` of `NSGlassEffectView`. Its gesture recognizer needs the mouse events in the window of the capsule.
- The hit panel gets the mouse, so `OverlayWindow.send` gives the capsule a copy of each event. The copy stays in the app.
- Always send the mouse up, also when the dots hide or the menu opens during a press. If not, the glass keeps its glow.
- The glass stretches its content holder during a press. `GlassFlex` reads that frame, and the dots follow it.
- `PressGlow` finds the two glow layers by their private names, `FlexInteraction.BigGlow` and `FlexInteraction.LittleGlow`. When macOS renames them, the glow settings have no effect.
- Change the strength and size of a glow only on its superlayer. macOS writes the opacity and the frame of the glow layer itself.
- `GlassFlex` changes the growth with the `sublayerTransform` of the glass layer, which macOS does not use.
- To check the glass, capture the capsule and an `NSGlassEffectView` of the same size on the same pattern, and compare the pixels.
- `DotLayer` cuts fill and border with one round mask, and draws each of them 1 point past it. A second round edge makes the dots look jagged.
- Pin each new overlay window with `DesktopHUD.pin`, or it slides away with the desktop.
- `DesktopHUD.hold` keeps the dots on screen while the settings or the Tune window is open and Deskdots is the active app.
- `DesktopHUD.release` hides the dots at once. When a switch showed them less than the linger time ago, they first stay for the rest of it.

## Entry and exit

- The Popover effect copies `NSPopover` of macOS 27. AppKit runs it as an `_NSWindowTransformAnimation` of type 18 to show and type 19 to close.
- It changes only the window alpha. The window transform stays identity, and AppKit adds no layer animation.
- Its springs are 0.32 s with bounce 0.2 to show, and 0.35 s with bounce 0.15 to close. `Spring` uses the stiffness and damping formula of `CASpringAnimation`, so the values need no conversion.
- To read them again, hook `startAnimation` of `_NSWindowTransformAnimation` in a test app and read its `caAnimation`.
- The HUD effect copies the volume HUD of macOS 27. It runs in another process, so its values come from a 120 fps screen recording of six shows.
- The HUD fades in with a spring of 0.65 s and bounce 0.15, and comes down 3.3 points. It fades out with 0.32 s and bounce 0.04, and goes up again.
- Its move settles faster than its fade, and it also scales from 0.955. `DesktopHUD` has one spring for the fade and the drop, and the window server shows no scale during a slide, so the app copies only the fade.

## Slide tracker

- Each desktop and each full-screen space has eight 1-point windows at the top edge. Their occlusion changes give the slide position in real time.
- Never start from the current desktop that macOS reports during a slide. In a chain, macOS still reports the first desktop, up to 1 s after the key press.
- Keep these windows at the normal window level. From level 3 up, macOS shows them on all desktops.
- The samples come at uneven times, so never drive an animation with the measured position. Use it only to select the target desktop.
- These windows must keep `.stationary`. Without it, Mission Control shows the app icon.
- Never use `.transient` for them, because they then leave their desktop.
- `SentinelWindow` overrides `constrainFrameRect`, because AppKit moves small windows out of the menu bar strip.
- About 1.4 s after a slide, all windows of a desktop report hidden at once. `Slide` ignores a change from all to none on purpose.
- From rest, only the desktop that comes into view reports its steps. In a chain, both desktops report.
- A slide that goes back to its start gets no space change. Only the tracker sees the return.

## Input

- Read the Mission Control shortcuts from `com.apple.symbolichotkeys` each time. The user can change them or turn them off.
- A synthetic arrow shortcut needs `.maskSecondaryFn`. Without it, the system ignores the key.
- `RegisterEventHotKey` also accepts a combination that macOS uses. `MoveKeys` therefore removes those that `CopySymbolicHotKeys` lists as enabled.
- The sign of the Dock swipe progress depends on the macOS version and the scroll direction. The app uses only the phase of a swipe.
- To reach a distant desktop, post the next arrow 150 ms after the last one, and only after a slide showed the last one. macOS then makes one continuous slide.
- Do not wait for `activeSpaceDidChange` between two arrows. It comes up to 1 s late, and the trip stops on each desktop.
- `SwitchMonitor` ignores the keys that this app posts. If it did not, the next arrow of a trip would look like a key press of the user and end the trip.
- macOS ignores an arrow toward the end of the list while it still reports that end as the current desktop. Post it after the space change.
- macOS numbers the desktops over all displays. Use `desktopNumber(of:)`, never the index on one display.
- Without Accessibility access, the event taps do not start. The dots then show only when the tracker sees the slide move.

## Window moves

- `WindowMover` holds the title bar with mouse events and posts the Mission Control shortcut, so the system moves the window.
- Before the press, it checks that the target desktop exists and that no mouse button is down.
- It also checks that the grab point hits the focused window. Without this check, the app can drag another window.
- A press while a window is held changes the target. The app keeps the window and posts the next shortcut when the space change comes.
- It releases the mouse 50 ms after the target desktop comes, after 1.5 s when no change comes, and when the app quits.
- Keep all three release paths, or the mouse stays down.
