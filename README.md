# Wolfpack Modular Matrix — Q-SYS Plugin

A Q-SYS Designer plugin for HDTV Supply **WolfPack modular matrix
switchers**, any size from **1x1 to 36x36** — 9x9, 16x16, 18x18,
36x36, even partly populated chassis like 8-in/16-out. One plugin
file covers every modular chassis up to 36 ports a side.

![Version](https://img.shields.io/badge/version-1.3.1-blue)
![License](https://img.shields.io/badge/license-MIT-green)

## Install

1. Download `Wolfpack-Matrix.qplug` from the [latest release](https://github.com/pws20/q-sys-wolfpack-matrix/releases/latest).
2. Double-click it to install, or copy it into
   `Documents\QSC\Q-SYS Designer\Plugins`.
3. Restart Q-SYS Designer. The plugin appears under **Plugins → Wolfpack**.
4. Drag it into your design, then **click the component once** and set
   **Inputs**, **Outputs** (1–36 each), and **Presets** (0–40 scenes)
   in the Properties pane — before building a UCI. The component
   renames itself to match (e.g. "Wolfpack Modular Matrix 9x9") and
   only builds the controls that size needs.
5. On the plugin's Setup page, enter the matrix IP (factory LAN1 default
   is `192.168.0.80` on many models — check yours — TCP port `5000`) and press Connect.

Full walkthrough, UCI build guide, and command reference:
[`Wolfpack-UCI-Build-Guide.md`](Wolfpack-UCI-Build-Guide.md).

## Features

- **Configurable size** — Inputs/Outputs properties, 1–36 each,
  adaptive button grid (a 9x9 gets big 3x3 buttons; 36x36 gets 6x6).
- **Tap-to-route** — tap an input, tap outputs. Route to All,
  One-to-One, Clear Selection, Refresh.
- **Live routing feedback** — polls the matrix on connect and every
  60 seconds; lit buttons track real routing, including
  changes made from the front panel or web GUI (picked up on the
  next poll, within a minute).
- **Preset scenes** — recall with one tap; save with Save Mode plus a
  two-tap overwrite guard, so a UCI user can't clobber a scene by
  accident. Presets are the matrix's own scenes (SaveY./RecallY.), the same
  scenes the web GUI uses. Set Presets to 0
  to remove the page entirely.
- **Editable names** — type input/output names once on the Names
  page; they drive the button legends and readouts.
- **Button colors** — swatch picker on Setup (including an All Blue
  look) or type any hex/name. Colors are set at runtime, so they carry to
  UCI buttons wired to the same controls.
- **Beeper toggle**, connection status, and a TX/RX log for debugging.

## Preview without hardware

Open `Wolfpack-Preview.html` in any browser — a clickable simulator
of the plugin pages at several sizes (9x9 through 36x36). It talks
to no hardware; it's for seeing the layout and trying the controls
before you install anything.

## Tested

- Routing, polling, preset scene save/recall, and button colors
  verified running an 18x18 modular matrix in daily production
  use; the Designer update path (swap in a new .qplug, Use
  Installed Plugin) verified on that system.
- Mocked-runtime test suite in `test-wolfpack.lua` covers sizes
  9x9 / 16x16 / 18x18 / 36x36 / 8x16 / 16x8 / 1x1, presets, colors,
  and reply parsing: `lua5.4 test-wolfpack.lua`.
- Other chassis sizes are covered by the same code path and tests
  but have not all been run on physical hardware — reports welcome.

## Notes

- The matrix must be reachable from the Q-SYS Core over TCP port
  5000. Give it a static IP or DHCP reservation.
- Scene counts vary by chassis (9 / 24 / 36 / 40 seen in the wild) —
  match the Presets property to your hardware.
- Not affiliated with HDTV Supply or QSC. WolfPack is a trademark of
  HDTV Supply, Inc.; Q-SYS is a trademark of QSC, LLC.

## License

MIT — see [`LICENSE`](LICENSE). Use it, change it, ship it in your
designs; just keep the copyright notice.

Author: Phil Stephens
