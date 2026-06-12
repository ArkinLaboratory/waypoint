# Waypoint

**A tiny, beautiful macOS board that always knows where you are.**

When you're running many work streams in parallel — designing one project,
coding a second, waiting on tests for a third — the expensive question is
*"wait, what stage was that one in?"* Waypoint keeps the answer one glance (or
one keystroke) away: rows are work streams, columns are stages, exactly one
stage pressed per row.

![Stone Garden board](screenshots/board-garden.png)

It docks as a slim strip of stage-colored dots on the right edge of your screen
— visible on every Space, above full-screen apps — and expands into the full
board with **⌥⌘M** or a click. Change a stage, and it melts away again.

## Features

- **Mini strip ↔ board** — stage-manager-style edge dock; summon and dismiss in
  under a second, never steals focus from your work.
- **Multiple boards** — Coding, Writing, Lab… each with its own streams,
  stages, history, and skin. Switch with ⌘1–9, Tab, or a click.
- **Time-aware** — every row shows how long it's been in its stage; forgotten
  streams turn red and pulse.
- **Full telemetry** — every stage change is recorded; the History window shows
  per-stream ribbon timelines plus per-stage totals, averages, and backtracks.
- **Five skins** — Stone Garden (stepping stones in grass), Aurora Glass,
  Tactile Paper, Terminal Noir, Studio Neon ([previews](screenshots/)).
- **Satisfying feedback** — synthesized clicks (stone clack / thock / crunch /
  snap) that rise in pitch as a stream advances, plus trackpad haptics.
- **Keyboard-first** — drive everything without touching the mouse.
- **Private by construction** — one local JSON file, no network, no telemetry
  leaves your machine. Native Swift, no dependencies, ~3 MB.

| | |
|---|---|
| ![Tactile Paper](screenshots/board-writing-paper.png) | ![Terminal Noir](screenshots/board-noir.png) |

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/ArkinLaboratory/waypoint/main/install.sh | bash
```

or from a clone:

```sh
git clone https://github.com/ArkinLaboratory/waypoint.git
cd waypoint && ./install.sh
```

Builds from source on your machine (needs macOS 14+ and the Xcode command line
tools — the installer offers them if missing), installs
`/Applications/Waypoint.app`, and launches it.

## Documentation

- **[User Guide](docs/USER_GUIDE.md)** — install, boards, keyboard reference,
  history, skins, troubleshooting.
- **[Design & Architecture](docs/ARCHITECTURE.md)** — for developers: component
  map, data model & migration, the panel/focus architecture, theming, the
  sound synthesizer, build & release.
- **[Product spec](docs/SPEC.md)** — the original design specification.

## Development

```sh
swift build && .build/debug/Waypoint          # run a debug build
.build/debug/Waypoint --snapshot /tmp/shots   # render every skin to PNGs
./build.sh                                    # assemble build/Waypoint.app
```

---

Built in the [Arkin Laboratory](https://github.com/ArkinLaboratory). Issues and
ideas welcome. [MIT licensed](LICENSE).
