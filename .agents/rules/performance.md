# Performance

Scope: code that runs on events, timers or animation, and each CPU, battery or memory measurement.

## Limits

- The at-rest limit of `AGENTS.md` applies when the dots are hidden, or visible with nothing that moves.
- To show, change and hide the dots one time uses about 20 ms of CPU time on Apple silicon. Find the cause when a change raises it.
- After launch, the memory footprint is about 13 MB. The first settings window adds about 15 MB, because SwiftUI loads once.

## Rules

- Stop the timer of `DesktopHUD` when all springs are settled, also while the dots are visible.
- During a press, follow the glass only until its stretch rests for 0.1 s. A held press with no motion then uses no timer.
- Follow the pointer with the tracking area of the hit panel, never with a timer.
- Keep the pointer check in `scheduleHide`. It hides the dots when the system sends no exit event.
- Read the `NSScreen` values once per `show`. A lookup in each frame was almost half of the timer work.
- Move no window that is fully transparent.
- Open no `CATransaction` in the frame loop. Each one costs a full layer commit, which was most of the work of a frame.
- When the desktops change, make and remove only the tracker windows of the desktops that changed.
- Release a settings window when it closes. Its SwiftUI content uses most of the memory of the app.
- Make both event taps listen-only. An active tap makes each key press wait for this app.
- Keep the fallback to an active tap in `SwitchMonitor.makeTap`. A listen-only tap can fail without Input Monitoring access.
- Keep the key tap off until a modifier of a desktop shortcut is down, so that normal typing never wakes the app.
- Take the modifier state only from `flagsChanged` events. `CGEventSource.flagsState` also holds the modifiers of the shortcuts that the app posts.

## Measure

1. Read the `xctrace` skill. Apple ships it in Xcode, so Git ignores it.
2. Record the app at rest: `xcrun xctrace record --template 'Time Profiler' --attach Deskdots --time-limit 10s --output <temp folder>/rest.trace`.
3. Show it: `xcrun xctrace show <temp folder>/rest.trace --track "Time Profiler" --calltree "Profile"`. At rest, it prints `No Data`.
4. For a switch, record again while the user switches desktops, and compare the call tree with the code before the change.

- Use `--attach`. With developer mode off, `--launch` waits and never records.
- When the skill is missing, run `xcrun mcpbridge run-agent skills export --output-dir <temp folder>` and copy `xctrace` to `.agents/skills/`. This opens Xcode.
- Claude Code finds the skill only through the link `.claude/skills`, which points to `../.agents/skills`. Git ignores the link, so create it in a new clone.
