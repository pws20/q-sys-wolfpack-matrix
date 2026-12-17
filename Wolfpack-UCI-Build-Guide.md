# Wolfpack Matrix — Q-SYS Plugin Guide

For HDTV Supply Wolfpack modular matrix switchers, any size from 1x1 to
36x36 (9x9, 16x16, 18x18, 36x36 chassis, and partly populated chassis
like 8 in x 16 out). Companion files: `Wolfpack-Matrix.lua` (the Q-SYS
plugin, v1.3.1) and `Wolfpack-Preview.html` (a clickable simulator —
open it in a browser to see and poke at the pages before installing).

## What this is

Q-SYS can't take a `.qsys` design file from outside Designer, so the
control logic ships as a **plugin** — a single Lua file. Drop it in, drag
it into a design, set the matrix size, and its control panel
(Switch / Presets / Setup / Names / View) mirrors the matrix touch
screen, including its scene save/recall. Then
build a UCI from its controls using the layout below.

The plugin talks to the matrix over **TCP port 5000** with the ASCII
commands from the Wolfpack control doc. Every command ends with `.` and
the matrix answers `OK` or `ERR`. UDP (port 4000) is also supported by
the matrix but the plugin uses TCP so every tap is confirmed.

## 1. Install the plugin and set the size

1. Install `Wolfpack-Matrix.qplug` — double-click it, or copy it into
   `Documents > QSC > Q-SYS Designer > Plugins`. (The `.qplug` is the
   same Lua source as `Wolfpack-Matrix.lua`, just with the extension
   Designer expects; keep only one of them in the Plugins folder.)
2. Restart Q-SYS Designer.
3. It appears in the Schematic Library under **Wolfpack** as
   **Wolfpack Modular Matrix**. Drag it into your design.
4. **Set the size before building a UCI:** select the component and, in
   Designer's **Properties** pane, set **Inputs** and **Outputs**
   (1–36 each, default 18x18). A 9x9 then gets only `Input 1`–`Input 9`
   and `Output 1`–`Output 9` — no dead buttons. The component name
   updates to match, e.g. "Wolfpack Modular Matrix 9x9".
   Also set **Presets** (0–40, default 24) to the number of scenes
   your chassis holds — counts vary by model (9, 24, 36, and 40 all
   exist). Set it to **0** to remove the Presets page entirely.
   - Size is a design-time property, not a Setup-page setting, because
     the controls are built when the component is created. Changing the
     size later removes controls a UCI may already be wired to, so set
     it first.
5. It has no audio pins — it's control only. It just needs to be in the
   design and the Core running.

**Updating an existing design:** replace the
`.qplug` file in the Plugins folder, restart Designer, and reopen the
design. Because the plugin version changed, Designer should ask whether
to keep the design copy or use the installed copy — choose **Use
Installed Plugin**. That preserves the component, wiring, UCI mappings,
and your saved IP address. Inputs/Outputs default to 18x18, so an
existing 18x18 design keeps every control it had, and gains the
Presets page (set the Presets property to 0 if you don't want it).
Then save/deploy the design to the Core again, and type your
input/output names once on the **Names** page (section 3).

## 2. Connect it to the matrix

1. Open the plugin and go to the **Setup** page.
2. Set **IP Address** and press **Connect**. A new component defaults to
   the factory LAN1 address `192.168.0.80` (LAN2 is `192.168.1.80`);
   an existing design keeps whatever IP it already had. The Core and
   the matrix must be on the same network (or routable to each other).
   - Port defaults to `5000`.
   - The Setup page also shows the plugin version and size, e.g.
     "Wolfpack Modular Matrix v1.3.1 — 18x18, 24 presets".
3. The **Connected** LED lights and Status reads `Connected`. The plugin
   immediately polls the matrix (`1?.` … up to your input count, one
   query at a time) to learn the current routing, then re-polls every
   60 seconds. The Setup Log shows each raw reply as `RX raw: ...`; if
   the matrix does not answer a query within 800 ms, the Log says
   `No reply to Y?.`.
4. Test: on the **Switch** page tap an input, then tap an output.
   Status should read `Last reply: OK`, the matrix's own touch screen
   should show the route, the input should light cyan, and the output
   should light green (the default colors — section 3).

If Status shows `ERR`, the matrix rejected the command. If it never
connects, check the IP and that TCP 5000 reaches the matrix
(`telnet <ip> 5000` from a PC on the same network).

## 3. Name the inputs/outputs and pick button colors

Open the **Names** page and type a name for each input and output
("Stage", "Lobby", …). Leave a field blank and it shows as
"Input N" / "Output N". Names update the Switch-page buttons, the
route readouts, and the View page immediately, and they are saved in
the design like any other control value.

**Button colors:** on the **Setup** page, under **Button Colors**,
tap a swatch for **Lit input** and **Lit output**, or tap **All Blue**
(outputs light the same blue as inputs) / **Cyan +
Green** (the defaults). Custom colors: type a hex value or color name
in the **In / Out / Off** fields under the swatches (defaults cyan
`#00AEEF`, green `#00B050`, grey `#6E6E6E`); an invalid value falls
back to the default. The plugin sets these colors at runtime,
overriding the UCI editor's button colors, so the plugin panel and
any UCI always match — you don't need to set On/Off colors on UCI
buttons.

## 4. Build the UCI

In Designer: **Inventory > User Control Interfaces > Add UCI**, then add
pages named **Switch**, **Presets**, **Setup**, **View** (skip Presets
if the Presets property is 0). Drag the plugin's controls onto the
pages.

### Page 1 — Switch (the main page)

Layout mirrors the matrix screen: inputs left, outputs right, status in
the middle. Grid shape follows the size: up to 18 = 3 columns (9x9 is a
big-button 3x3, 18x18 is 3x6), 19–36 = 6 columns. The plugin panel
already lays itself out this way; match it on the UCI.

| UCI element | Plugin control | Notes |
|---|---|---|
| Header text | — | Add a text label with your venue/matrix name |
| Input grid | `Input 1` … `Input N` | Toggle buttons; active inputs light in the Lit-input color, tap one to select it |
| Output grid | `Output 1` … `Output N` | Toggle buttons; routed outputs light in the Lit-output color, tap to route the selected input there |
| Selected-input readout | `Selected Input` | Shows e.g. `Selected: Stage (3)` |
| Route list | `Route Status` | Compact list, e.g. `Stage (3) → Lobby, Patio` |
| Route to All | `Route to All` | Sends `YAll.` for the selected input |
| 1 : 1 | `One to One` | Sends `All1.` (1→1, 2→2, …) |
| Clear | `Clear Selection` | Deselects the input |
| Refresh | `Refresh Status` | Re-polls the matrix |
| Status line | `Status` + `Connected` LED | Last reply, connection state |

Button colors come from the Setup-page settings (section 3) and are
applied at runtime, so UCI buttons follow automatically. With no
input selected, every
active input and routed output lights. Tap an input and only that input
plus the outputs it feeds stay lit, like the matrix touch screen. Tap
it again or press **Clear** to return to the all-active view.

### Page 2 — Presets (matrix scenes)

| UCI element | Plugin control | Notes |
|---|---|---|
| Preset grid | `Preset 1` … `Preset N` | Tap to recall; the active preset lights |
| Save Mode | `Preset Save Mode` | Toggle; lights red while on |
| Preset status | `Preset Status` | Prompts/warnings, e.g. overwrite confirm |

Presets are the matrix's own scenes, so they survive power cycles and
are the same scenes the touch screen saves/recalls. Recalling is one
tap. Saving is deliberately two taps: turn on **Save Mode**, tap a
preset (it arms and warns), tap it again to overwrite with the
current routing. After a recall the plugin re-polls the matrix so the
Switch page shows the recalled routing. Changing any route by hand
clears the active-preset light.

### Page 3 — Setup

| UCI element | Plugin control |
|---|---|
| IP Address | `IP Address` (text) |
| Port | `Port` (text, `5000`) |
| Connect | `Connect` |
| Beeper on/off | `Beep` (toggle) |
| Button colors | `Colors All Blue`, `Colors Cyan Green`, `Input Color Blue`…`Output Color Purple` swatches, `Input Color`/`Output Color`/`Off Color` (custom hex) |
| Log | `Log` (read-only, shows last TX/RX lines) |
| Version | `Plugin Version` (read-only) |

Names can stay off the UCI — they only need setting once in Designer —
or drag `Input Name N` / `Output Name N` onto a setup page if operators
should rename things from the panel.

### Page 4 — View

| UCI element | Plugin control |
|---|---|
| Routing table | `Routing` (read-only, one line per output: `Lobby (2) ← Stage (3)`) |
| Refresh | `Refresh Status` |

## 5. Deploy to a touch screen

- **TSC touch screen:** in Designer, assign the UCI to the TSC
  (Properties > UCI), then push the design to the Core.
- **Any tablet/phone/PC:** open Q-SYS UCI Viewer and load the UCI.
- The UCI runs on the Core, so it works from anywhere that can reach
  the Core — no direct path to the matrix needed from the viewer.

## 6. How to use it

- **Route one output:** tap an input, then tap an output. Each tap sends
  one command (`4X10.`) and the matrix answers OK. The selected input
  and every output it feeds light in your chosen colors.
- **Route an input everywhere:** tap the input, then **Route to All**
  (`4All.`).
- **Reset to 1:1:** tap **1 : 1** (`All1.`). On a matrix with more
  outputs than inputs, the extra outputs have no 1:1 source and show
  as unrouted.
- **Presets:** on the Presets page, tap a preset to recall it
  (`Recall2.`). To save the current routing over a preset: **Save
  Mode** on, tap the preset, tap it again (`Save2.`).
- **Beeper:** the **Beep** toggle sends `BeepON.` / `BeepOFF.`

## 7. Example name map (18x18)

A worked example of the kind of names you might enter once on the
Names page. Yours will differ; blank entries fall back to
"Input N" / "Output N".

Inputs: 1 Stage · 2 Camera 1 · 3 Camera 2 · 4 Signage · 5 DVD ·
6 Security · 7 Guest · 8 Laptop · 9-18 (blank)

Outputs: 1 Main L · 2 Main R · 3 Lobby · 4 Sign · 5 Chapel ·
6 Office · 7 TV 1 · 8 TV 2 · 9-18 (blank)

Give the matrix a static IP (or a DHCP reservation) on the same
network as your Q-SYS Core, and enter that address on the plugin's
Setup page.

## 8. Command reference (from the Wolfpack doc)

| Command | Does |
|---|---|
| `YXZ.` | Input Y to output Z — e.g. `1X2.` |
| `YXZ&Q&W.` | Input Y to outputs Z, Q, W — e.g. `1X2&3&4.` |
| `YAll.` | Input Y to all outputs |
| `All1.` | One to one (1→1, 2→2, …) |
| `SaveY.` | Save current routing to scene Y — e.g. `Save2.` |
| `RecallY.` | Recall scene Y — e.g. `Recall2.` |
| `BeepON.` / `BeepOFF.` | Buzzer on / off |
| `Y?.` | Ask input Y's routing status |

Scene count varies by chassis (9/24/36/40); the Presets property
(0–40, default 24) controls how many the plugin exposes.

Defaults: TCP 5000, UDP 4000, factory LAN1 `192.168.0.80`, LAN2
`192.168.1.80`. RS-232 (if ever needed): 115200, 8N1.

## 9. Troubleshooting

- **Wrong number of buttons:** Inputs/Outputs in the component's
  Properties pane don't match the chassis. Fix them there — but do it
  before wiring a UCI, since shrinking the size removes controls.
- **Buttons show "Input 1", "Output 1", …:** the Names page fields are
  blank. Type the names once; they save with the design.
- **Button colors ignore the UCI editor:** that's by design — the
  Setup-page color settings override UCI button colors at runtime so
  panel and UCI match. Change the colors on Setup, not in the UCI
  editor.
- **No Presets page:** the Presets property is 0. Set it in the
  component's Properties pane (match your chassis's scene count).
- **Preset recall lights but routing looks unchanged:** the scene may
  be empty on the matrix, or saved from a different size. Save over
  it once from the plugin (Save Mode + two taps) and recall again;
  check the Log for `ERR`.
- **Status and Log stay blank:** the plugin runtime is not executing.
  Version 1.0.0 had a case-sensitivity bug (`if controls then` instead
  of `if Controls then`), so its socket code never ran in emulation or
  on the Core. Update to the current version. After updating,
  Status/Log should immediately show the version line and
  `Connecting to <ip>:5000`.
- **Never connects:** wrong IP, Core and matrix on different networks
  with no route, or something else already holding TCP 5000. The plugin
  retries every 5 seconds on its own.
- **Commands return ERR:** the matrix rejected the command — usually an
  input/output number outside the populated cards. Check that
  Inputs/Outputs match the cards actually installed, and check the Log.
- **View page shows `—` for everything:** check the Setup **Log** after
  a Refresh. The plugin polls one input at a time, logs every raw reply
  (`RX raw: ...`, with CR/LF shown as `\r` / `\n`), flushes
  unterminated replies after 350 ms, and recognises `3->1,2,3`,
  repeated `3->1 3->2` pairs, `3X1&2&3.`, `3:1,2,3`, and a bare output
  list. If the Log instead shows `No reply to Y?.` for every input, the
  matrix is accepting the TCP connection but not answering the
  documented status query on that socket. Routing you set from the UCI
  still shows correctly, because the plugin tracks what it sent.
- **A tap seems to do nothing:** the command is queued until the socket
  connects, then sent. If the matrix is unreachable it stays queued and
  the Status line says so.

## Files

- `Wolfpack-Matrix.qplug` / `Wolfpack-Matrix.lua` — plugin version
  1.3.1, byte-identical files; install the `.qplug` (Switch / Presets /
  Setup / Names / View). Configurable Inputs/Outputs properties (1–36,
  default 18x18), Presets property (0–40, default 24) exposing the
  matrix's scene save/recall with overwrite protection, editable
  names, Setup-page lit-button color settings, generic defaults.
  Verified: Lua syntax check clean (`luac -p`) and
  `test-wolfpack.lua` passes against a mocked Q-SYS runtime at 9x9,
  16x16, 18x18, 36x36, 8x16, 16x8, and 1x1 (controls, layout
  bounds/overlap, polling, routing/preset commands, colors, naming,
  saved-IP preservation). Verified on a real 18x18 matrix in daily
  production use: routing, polling, preset scene save/recall,
  runtime button colors on a UCI, and the Designer update path.
  Still to verify on real hardware: a 9x9 (or any non-18x18)
  chassis.
- `Wolfpack-Preview.html` — offline clickable simulator of the plugin
  pages (size presets for 9x9–36x36 and 8x16, editable
  size/names/colors, working preset save/recall, fake routing + log).
  Open in any browser; talks to no hardware.
- `Wolfpack-UCI-Build-Guide.md` — this guide.
- `test-wolfpack.lua` — mocked-runtime tests; run
  `lua5.4 test-wolfpack.lua` in this folder.
