# Waypoint — User Guide

Waypoint is a tiny, always-available macOS board that answers one question at a
glance: **"where am I in each of my parallel work streams?"** Rows are projects,
columns are stages, and exactly one stage is "pressed" per row. It lives at the
edge of your screen, summons instantly, and gets out of the way just as fast.

---

## 1. Installation

**Requirements:** macOS 14 or later, Apple Silicon or Intel, and the Xcode
command line tools (the installer offers them automatically if missing).

### One-line install

```sh
curl -fsSL https://raw.githubusercontent.com/ArkinLaboratory/waypoint/main/install.sh | bash
```

### From a clone

```sh
git clone https://github.com/ArkinLaboratory/waypoint.git
cd waypoint
./install.sh
```

Either way the script builds Waypoint from source, installs
`/Applications/Waypoint.app`, and launches it. Because the app is built on your
own machine, macOS Gatekeeper does not block it.

After the first launch, open **Settings (gear) → Start at login** so Waypoint is
always there.

### Uninstall

```sh
osascript -e 'quit app "Waypoint"'
rm -rf /Applications/Waypoint.app
rm -rf ~/Library/Application\ Support/Waypoint     # your boards & history
```

---

## 2. The two states

### The mini strip

A slim capsule docked to the **right edge of your screen**, visible on every
Space and above full-screen apps. Each dot is one work stream, colored by its
current stage. Multiple boards appear as dot groups separated by small
dividers, with the active board's group subtly highlighted.

- **Click** the strip (or any board's section) to open the board panel.
- **Hover** a dot for details: *board · stream · stage · time in stage*.
- **Drag** the strip up or down the edge; it stays where you put it.
- **Right-click** for the menu: Open Board · History · Settings · Quit.
- A **pulsing dot** means that stream has been sitting in its stage past your
  stale threshold — it's asking "did you forget me?"

### The board

Press **⌥⌘M from anywhere** (or click the strip) and the board appears beside
the strip. Dismiss it with **Esc**, ⌥⌘M again, the `»` button, or just click
anywhere outside it.

Click a cell to move that stream to that stage — you get a springy press, a
haptic tick (Force Touch trackpads), and a satisfying click whose **pitch rises
as you move toward later stages**, so progress is audible.

---

## 3. Boards

Use separate boards for separate kinds of work — Coding, Writing, Lab, Admin.
Each board has its own streams, stages, history, **and its own skin**, so you
always know where you are by look alone.

| Action | How |
|---|---|
| Switch board | Click its tab chip · **⌘1–9** · **Tab** / Shift-Tab · click its strip section |
| Add a board | `+` next to the chips (starts with To Do / Doing / Done) |
| Rename | Double-click the chip |
| Reorder / delete | Right-click the chip |

You can't delete the last remaining board.

## 4. Editing the matrix

| Action | How |
|---|---|
| Add a stream (row) | `+ stream` at the bottom left |
| Add a stage (column) | `+` at the right end of the header |
| Rename anything | Double-click its name |
| Move / delete | Right-click the row label or column header |
| Note on a stream | Right-click → Edit Note (or press `N`) — shown under the name, full text on hover |

## 5. Keyboard reference (while the board is up)

| Keys | Action |
|---|---|
| ↑ / ↓ | Select a row |
| ← / → | Step the selected stream's stage |
| 1–9 | Jump the selected stream to that stage |
| ⌘1–⌘9 | Switch to that board |
| Tab / ⇧Tab | Cycle boards |
| N | Edit the selected stream's note |
| R | Rename the selected stream |
| H | Open History |
| , | Settings |
| Esc | Dismiss the board |
| ⌘Q | Quit Waypoint |

And **⌥⌘M** summons or dismisses the board from anywhere in macOS.

## 6. Time awareness

Every row shows how long it has been in its current stage ("2h 15m"). As it
approaches your **stale threshold** (Settings, default 4 hours) the time turns
amber, then red, and the row and its strip dot pulse gently. That's the whole
point of Waypoint: the streams you've forgotten wave at you.

## 7. History

Press **H** (or the chart button). Every stage change is recorded, per board:

- **Ribbon timelines** — each stream is a horizontal ribbon of colored
  segments; segment width = time spent in that stage. Pick Day / Week / Month /
  All, and filter to one stream with the dropdown.
- **Stats** — per-stage total time, visits, and average per visit, plus
  transition and **backtrack** counts (moves to an earlier stage).

## 8. Skins & sounds

Settings (gear) offers five skins, applied **per board**:

| Skin | Feel |
|---|---|
| **Stone Garden** | Stepping stones set into a grass path; the active stone sits pressed in with a moss ring |
| **Aurora Glass** | Dark frosted glass over drifting aurora; active stage glows |
| **Tactile Paper** | Warm paper and ink-stamp chips that physically press down |
| **Terminal Noir** | Phosphor-on-black, scanlines, hardware indicators |
| **Studio Neon** | Dark arcade, blazing neon pills |

Click sounds are synthesized inside the app — no two clicks identical:

- **Stone clack** · **Thock** · **Crunch** · **Snap**
- Each skin has a signature sound; the **Skin** chip in Settings means "follow
  the skin." Pick a specific sound to override it globally.
- Volume slider with live preview; Sound and Haptics can be toggled off.

## 9. Your data

Everything lives in one local file —
`~/Library/Application Support/Waypoint/board.json` — boards, streams, full
stage-change history, and settings. Nothing ever leaves your machine. Back that
file up (or put it under version control) and you can restore or move your
whole setup.

## 10. Troubleshooting

- **⌥⌘M doesn't work** — another app may own that hotkey. Click the strip
  instead, and tell us so we can make the hotkey configurable.
- **No sound** — check Settings → Sound checkbox and the volume slider; also
  macOS System Settings → Sound → output device.
- **Strip vanished** — it sits at the right edge of your *main* display;
  changing displays moves it. It's also hidden if the app isn't running:
  relaunch from /Applications.
- **"Start at login" missing** — it only appears when running from the
  installed app bundle in /Applications (not from a dev build).
