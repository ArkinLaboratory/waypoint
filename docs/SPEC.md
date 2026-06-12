# Waypoint — Specification

A tiny, beautiful, always-available macOS board for tracking *where you are* in multiple
parallel development streams.

## Core model
- **Matrix**: rows = work streams (projects), columns = shared stages (e.g. Design → Code → Test → Deploy).
- Exactly **one stage active per row** (radio-button semantics).
- Rows and columns can be **added, deleted, renamed, and reordered** at any time.
- Each row has an optional free-text **note** ("waiting on API review").

## Form factor (native Swift/SwiftUI, no dock icon, no menu bar item)
- **Mini strip**: a slim capsule panel docked to the right screen edge, visible on all
  Spaces, above other windows. One dot per stream, colored by its current stage.
  Draggable vertically along the edge; position persists. Hover a dot for a tooltip
  (stream · stage · elapsed).
- **Board**: click the strip — or press the global hotkey **⌥⌘M** from anywhere — to
  expand the full board in a floating panel anchored beside the strip. It does not
  steal focus from your current app unless you interact with it.
- **Dismiss**: Esc, ⌥⌘M again, the collapse button, or simply clicking anywhere
  outside the board.

## Interaction
- Click a stage cell to move that stream there: springy press animation, haptic tick
  (Force Touch trackpads), and a soft theme-specific click sound. Sounds/haptics can
  be toggled off.
- **Keyboard-only flow**: while the board is up — ↑/↓ select row, ←/→ step the stage,
  1–9 jump to a stage, N edit note, R rename, H history, Esc dismiss, ⌘Q quit.
- Double-click any row or column label to rename. Right-click for
  move / delete / note. “+” affordances add rows and columns.

## Time awareness & telemetry
- Each row shows elapsed time in its current stage ("2h 15m"), tinting from quiet →
  amber → red as it approaches the **stale threshold** (configurable, default 4h).
- Stale streams pulse gently on both the board row and the mini-strip dot.
- Every stage change is recorded as an event (stream, stage, start, end) and persisted.

## History (review mode)
- Opens in its own window (board button or H).
- **Ribbon timeline**: each stream is a horizontal ribbon of colored segments;
  segment width = time spent in that stage. Range: Day / Week / Month / All.
- **Stats strip** below: per-stage total time, visits, average per visit; plus
  transitions and backtracks (moves to an earlier column).

## Skins (live-switchable in Settings)
1. **Stone Garden** — stepping stones in grass: organic stone-blob buttons on a
   procedurally drawn grass field; the active stone sits pressed-in with a mossy ring.
2. **Aurora Glass** — dark frosted glass over drifting aurora gradients; active stage
   glows in its color.
3. **Tactile Paper** — warm paper, ink-stamp buttons with hard offset shadows that
   physically press down. Bauhaus accents.
4. **Terminal Noir** — phosphor-on-black, monospace, scanlines, hardware-toggle cells.
5. **Studio Neon** — dark arcade: neon pills, springy bounce, chromatic glow.

## Persistence & app plumbing
- All state (matrix, events, theme, settings, strip position) in JSON at
  `~/Library/Application Support/Waypoint/board.json`, debounced autosave.
- Settings: theme, stale threshold, sounds, haptics, launch-at-login (when installed
  as a bundle), Quit.
- Ships as a Swift Package; `./build.sh` produces `Waypoint.app` (LSUIElement —
  no dock icon). Right-click the strip for Board / History / Settings / Quit.
