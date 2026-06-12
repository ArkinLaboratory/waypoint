# Waypoint — Design & Architecture

Audience: developers maintaining or extending Waypoint. For what the app does
and why, read [SPEC.md](SPEC.md) (product spec) and the
[User Guide](USER_GUIDE.md) first.

---

## 1. Goals that shaped the design

1. **Instant summon/dismiss without stealing focus.** The board must appear
   over any app (including full-screen Spaces), accept clicks and keyboard, and
   vanish on a click elsewhere — while the user's frontmost app keeps focus
   unless they interact.
2. **Tiny footprint.** No dock icon, no menu-bar item, single small binary, no
   runtime dependencies, negligible idle CPU.
3. **Tactile feedback.** Sub-frame click response: animation + haptic +
   synthesized sound that never drops under rapid clicking.
4. **Durable telemetry.** Every stage change is an event; history must survive
   crashes and schema evolution.

These led to: **native SwiftUI views hosted inside hand-managed AppKit
`NSPanel`s**, a Swift Package (no Xcode project), JSON persistence with
tolerant decoding, and an in-process sound synthesizer.

## 2. Component map

```
Sources/Waypoint/
├── main.swift            Entry point; --snapshot dev mode; NSApplication bootstrap
├── AppDelegate.swift     Window/panel orchestration, event monitors, keyboard router
├── Hotkey.swift          Global ⌥⌘M via Carbon RegisterEventHotKey
├── Models.swift          Stage / Stream / StageEvent / Board / BoardDoc (+migration)
├── Store.swift           @MainActor ObservableObject: all mutations, persistence,
│                         derived state (staleness, colors), board switching
├── Theme.swift           ThemeID + Theme: palettes, fonts, metrics, signature sound
├── ThemeBackground.swift Per-skin board backdrops (procedural Canvas drawing)
├── Shapes.swift          SeededRNG (SplitMix64) + BlobShape (Catmull-Rom pebble)
├── StageButton.swift     Per-skin cell rendering + RowTrack (recessed channel)
├── BoardView.swift       The expanded panel: chips, header, rows, footer, overlays
├── MiniStripView.swift   The docked edge strip (all boards, sectioned)
├── HistoryView.swift     Ribbon timelines + stats (per board)
├── SettingsView.swift    In-board overlay: skin, sounds, thresholds, login item
├── SoundEngine.swift     Synth (4 voices) + pooled AVAudioEngine playback
├── Feedback.swift        Click/tick: haptics + sound resolution (skin vs override)
└── Snapshot.swift        --snapshot: offscreen PNG renders for visual verification
```

No third-party dependencies. Frameworks: SwiftUI, AppKit, Combine, Carbon
(hotkey), AVFoundation (sound), ServiceManagement (login item).

## 3. Data model & persistence

```
BoardDoc                      (one JSON file)
├── boards: [Board]
│     ├── name, themeID       (per-board skin)
│     ├── stages:  [Stage]    (ordered columns; UUID identity)
│     ├── streams: [Stream]   (rows: name, note, stageID?, enteredAt)
│     └── events:  [StageEvent](streamID, stageID, start, end?)  ← telemetry
├── activeBoardID
└── globals: staleHours, soundOn/hapticsOn, soundChoice ("skin"|SoundID),
             soundVolume, stripYFraction
```

- **Persistence:** `~/Library/Application Support/Waypoint/board.json`,
  debounced 0.4 s after any change (`Store.scheduleSave`), atomic writes,
  plus an immediate save at launch and on quit.
- **Telemetry invariant:** each stream with a non-nil stage has exactly one
  *open* event (`end == nil`). `setStage` closes the open event and opens a new
  one. `Store.init` repairs missing open events (crash recovery).
- **Migration:** `BoardDoc.init(from:)` decodes every field with
  `decodeIfPresent` + defaults, so adding fields never breaks old files. The
  pre-multiboard schema (top-level stages/streams/events/themeID) is detected
  and folded into a single board named "Main". Never remove the legacy
  CodingKeys.
- The elapsed-time display derives from `stream.enteredAt`; history derives
  only from `events`. They're deliberately redundant so a corrupted event log
  can't break the live board.

## 4. Window architecture (the heart of the app)

Two always-alive `NSPanel`s, built in `AppDelegate`:

| | strip panel | board panel |
|---|---|---|
| class | `PassivePanel` (`canBecomeKey = false`) | `KeyablePanel` (`canBecomeKey = true`) |
| style | `.borderless, .nonactivatingPanel` | same |
| level | `.floating` | `.floating` |
| collectionBehavior | `.canJoinAllSpaces, .fullScreenAuxiliary` | same |

Key decisions:

- **`.nonactivatingPanel`** is what lets the board take *key* status (for
  arrow-key navigation and inline TextFields) **without activating the app** —
  the user's frontmost app keeps focus. This is the trick the whole UX hangs on.
- The app is `LSUIElement` + `.accessory` activation policy: no Dock icon, no
  main menu. Quit paths are explicit (strip context menu, ⌘Q monitor, Settings
  button).
- **Dismissal** is triple-covered: `windowDidResignKey` (something else became
  key), a **global** mouse-down monitor (clicks in other apps never reach our
  responder chain), and Esc via the local key monitor.
- **Sizing:** SwiftUI content uses `.fixedSize()`; AppKit reads
  `hostingView.fittingSize` and re-frames panels. A Combine subscription on
  `store.objectWillChange` (debounced 80 ms) re-lays-out both panels whenever
  the model changes shape (rows/columns/boards/theme). Don't fight SwiftUI for
  window sizing — this one-way flow (SwiftUI measures → AppKit frames) avoids
  the resize feedback loops that plague hosting-view setups.
- **Strip dragging** uses screen-space math (`NSEvent.mouseLocation`) rather
  than SwiftUI's `DragGesture` translation, because the window moves under the
  cursor mid-drag and view-space deltas feed back. Position persists as a
  fraction of screen height.
- **Keyboard routing:** one local `keyDown` monitor in AppDelegate. It only
  acts when the board panel is key; while a TextField is editing
  (`firstResponder is NSTextView`) it passes everything through, with Esc
  handled by `onExitCommand` in the views. Ordering matters: Tab → ⌘-combos →
  plain digits → letters.
- **Global hotkey** uses Carbon `RegisterEventHotKey` — the only API that works
  without Accessibility permission and without a menu bar.

## 5. Theming system

`Theme` is a value struct resolved per render from the **active board's**
`themeID` (skins are per-board). It carries palettes, fonts, cell metrics, the
signature `SoundID`, and derived surfaces (`rowBacking`, `trackFill`,
`trackRim`).

Rendering splits three ways:

- `ThemeBackground` — full backdrops, drawn procedurally in `Canvas` (grass
  blades, paper speckle, scanlines, grid) with deterministic `SeededRNG` so
  nothing shimmers between renders. The aurora skin animates via
  `TimelineView(.animation)`.
- `StageButton` — a `switch theme.id` over five hand-built looks. The realism
  recipe everywhere: contact shadow under raised elements, inner shadow on
  pressed ones (stroke → blur → offset → mask), specular highlight, texture
  speckle clipped to the shape, and a vivid glow reserved for the active state.
  Stone shapes come from `BlobShape` (closed Catmull-Rom through 8 jittered
  points, seeded by stream×stage so each stone is stable forever).
- `RowTrack` — the recessed channel behind each row's buttons; same
  inner-shadow technique, plus seeded dirt/pebbles in Garden.

**Adding a skin:** add a `ThemeID` case, a `Theme.theme(for:)` entry, a
backdrop in `ThemeBackground`, a branch in `StageButton`, and (optionally) a
strip background case in `MiniStripView`. Everything else follows.

## 6. Sound engine

`NSSound(named:)` shares one instance per name and silently refuses to
retrigger while playing — the original "unreliable clicks" bug. The
replacement:

- **Synthesis (`Synth`)**: four voices built from two primitives — decaying
  sine partials (`addMode`) and filtered noise bursts (`addNoise`, with a
  brightness knob blending one-pole-lowpassed vs differentiated noise).
  Percussive voices (crunch, snap) are deliberately noise-dominated; tonal
  partials get very short time constants so nothing rings like a bell. Every
  render randomizes pitch ±7 %, decay ±15 %, level — organic, never robotic.
- **Playback**: 5 chains of `AVAudioPlayerNode → AVAudioUnitVarispeed → mixer`,
  round-robin, `.interrupts` scheduling — rapid clicks always play.
- **Column pitch**: `Feedback.click(stageIndex:)` maps stage index → +2
  semitones each via varispeed `rate = 2^(semi/12)`, so progress rises in pitch
  (this also naturally shortens later clicks, which reads as "lighter").
- Sound resolution: `doc.soundChoice == "skin"` → active theme's
  `signatureSound`, else the explicit `SoundID`. Volume = mixer outputVolume.

## 7. History & stats

`Board.clippedEvents(streamID:from:to:)` returns events clipped to the visible
range; ribbons draw them as proportional rects in a `Canvas`; the open event
extends to *now*. Stats aggregate per stage (total/visits/avg) plus transitions
and backtracks (a transition to a lower stage index). The History window is a
normal activating `NSWindow` — deliberate, since reviewing is a focused
activity.

## 8. Snapshot mode (how we verify visuals headlessly)

`Waypoint --snapshot <dir>` renders the board (every skin), strip, history, and
ribbons to PNGs via `ImageRenderer` using seeded demo data, with persistence
disabled. This is the dev loop for visual changes — no screen recording
permission needed.

Known `ImageRenderer` blind spots (expected blanks, fine in the live app):
`ScrollView` children, `Picker`/`Menu` (render as ⃠), `.ultraThinMaterial`
(approximated). Render such content directly (see the ribbons snapshot) when
you need to verify it.

## 9. Build, install, release

- `swift build` — SPM, tools 5.10, platform macOS 14, Swift-5 language mode
  (`main.swift` wraps bootstrap in `MainActor.assumeIsolated`).
- `./build.sh` — release build, assembles `build/Waypoint.app` (writes
  Info.plist with `LSUIElement`, bundle id `lab.arkin.waypoint`), ad-hoc
  codesigns.
- `./install.sh` — user-facing: checks for the Swift toolchain (offers
  `xcode-select --install`), clones if run via `curl | bash`, builds, replaces
  `/Applications/Waypoint.app`, registers with LaunchServices, launches.
- Building on the user's machine sidesteps Gatekeeper (no Developer ID /
  notarization yet). **Future:** notarized releases on GitHub Releases would
  drop the toolchain requirement; `Sparkle` or a simple version check could add
  updates.

## 10. Extension points / future work

- Configurable hotkey (currently hard-coded ⌥⌘M in `Hotkey.swift`).
- Multi-display awareness (strip pins to `NSScreen.main` only).
- Export history (CSV/JSON) from the History window.
- Per-stream stage targets ("Test should take <1 day") feeding the stale logic.
- Notarized binary releases + auto-update.
- The `events` log is append-mostly and could grow unboundedly after years of
  use; a compaction pass (e.g. drop sub-minute events older than N months)
  would be cheap insurance.
