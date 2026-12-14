-- ============================================================================
-- Wolfpack Modular Matrix — Q-SYS Plugin (Lua)  v1.3.1
-- Controls an HDTV Supply Wolfpack modular matrix switcher over TCP
-- port 5000, using the ASCII commands from the Wolfpack TCP/UDP control
-- document:
--   YAll.  All1.  YXZ.  YXZ&Q&W.  SaveY.  RecallY.  BeepON.  BeepOFF.  Y?.
-- Every command ends with "." and the matrix replies OK or ERR.
--
-- Matrix size is set in Designer, not on the Setup page: select the
-- component and set the Inputs / Outputs properties (1-36 each, default
-- 18 x 18) BEFORE building a UCI. A 9x9 chassis gets Input 1-9 and
-- Output 1-9 only; partly populated chassis (e.g. 8 in x 16 out) work
-- too. Changing the size later removes controls a UCI may already use.
-- The Presets property (0-40, default 24) sets how many matrix scenes
-- the Presets page exposes; 0 removes presets entirely. Scene counts
-- vary by chassis, so match it to the hardware.
-- Input/output names are editable on the Names page; blank = "Input N"
-- / "Output N".
-- Lit-button colors are picked with the swatches on the Setup page
-- (or typed as hex like #00AEEF) — All Blue matches the old look.
--
-- Install: copy this file into
--   Documents > QSC > Q-SYS Designer > Plugins
-- then restart Q-SYS Designer. It appears in the Schematic Library under
-- "Wolfpack". Drag it into a design, set Inputs/Outputs in Properties,
-- set the matrix IP on the Setup page, press Connect. Build a UCI from
-- its controls with the companion guide.
-- ============================================================================

-- ================= Shared helpers =================
local PLUGIN_VERSION = "1.3.1"
local MAX_IO = 36
local MAX_PRESETS = 40

local function clampCount(v)
  v = math.floor(tonumber(v) or 18)
  if v < 1 then return 1 end
  if v > MAX_IO then return MAX_IO end
  return v
end

local function clampPresets(v)
  v = math.floor(tonumber(v) or 24)
  if v < 0 then return 0 end
  if v > MAX_PRESETS then return MAX_PRESETS end
  return v
end

-- Design-time functions receive props; the runtime reads Properties.
-- Both are tables of { Value = n } keyed by property name.
local function countsFrom(props)
  local nIn, nOut, nPresets = 18, 18, 24
  if props then
    if props["Inputs"] then nIn = clampCount(props["Inputs"].Value) end
    if props["Outputs"] then nOut = clampCount(props["Outputs"].Value) end
    if props["Presets"] then nPresets = clampPresets(props["Presets"].Value) end
  end
  return nIn, nOut, nPresets
end

-- Default lit/unlit colors (Setup page can override at runtime).
local DEFAULT_INPUT_COLOR = "#00AEEF"   -- cyan
local DEFAULT_OUTPUT_COLOR = "#00B050"  -- green
local DEFAULT_OFF_COLOR = "#6E6E6E"     -- grey

local DEFAULT_IP = "192.168.0.80"  -- factory LAN1 (LAN2: 192.168.1.80); existing designs keep their saved IP
local DEFAULT_PORT = 5000           -- TCP control port (UDP is 4000)

local COLOR_ON  = { 0, 174, 239 }    -- selected/active input cyan, matches the touch screen
local COLOR_ROUTE = { 0, 176, 80 }   -- routed output green, matches the touch screen
local COLOR_OFF = { 110, 110, 110 }  -- unselected/unrouted grey
local COLOR_TEXT = { 30, 30, 30 }
local COLOR_BOX = { 225, 228, 235 }

-- ================= PluginInfo =================
PluginInfo = {
  Name = "Wolfpack~Wolfpack Modular Matrix",
  Version = PLUGIN_VERSION,
  Id = "e453da65-7e25-4a19-ab97-e6d2170032f5",
  Description = "HDTV Supply Wolfpack modular matrix switcher control over TCP (port 5000). Set Inputs/Outputs/Presets in Properties (default 18x18, 24 presets).",
  ShowDebug = false
}

function GetColor(props)
  return { 0, 174, 239 }
end

function GetPrettyName(props)
  local nIn, nOut = countsFrom(props)
  return "Wolfpack Modular Matrix " .. nIn .. "x" .. nOut
end

-- Matrix size lives here, in Designer's Properties pane, because the
-- control set is built at design time. Connection settings stay runtime
-- controls (IP Address / Port on the Setup page).
function GetProperties()
  return {
    { Name = "Inputs",  Type = "integer", Min = 1, Max = MAX_IO, Value = 18 },
    { Name = "Outputs", Type = "integer", Min = 1, Max = MAX_IO, Value = 18 },
    { Name = "Presets", Type = "integer", Min = 0, Max = MAX_PRESETS, Value = 24 },
  }
end

-- Color swatches on the Setup page (name, hex, RGB for layout).
local COLOR_SWATCHES = {
  { "Blue",   "#0066CC", { 0, 102, 204 } },
  { "Cyan",   "#00AEEF", { 0, 174, 239 } },
  { "Green",  "#00B050", { 0, 176, 80 } },
  { "Orange", "#ED7D31", { 237, 125, 49 } },
  { "Red",    "#C00000", { 192, 0, 0 } },
  { "Purple", "#7030A0", { 112, 48, 160 } },
}

-- ================= Controls =================
function GetControls(props)
  local nIn, nOut, nPresets = countsFrom(props)
  local ctrls = {}
  local function add(c) table.insert(ctrls, c) end

  for i = 1, nIn do
    add({ Name = "Input " .. i, ControlType = "Button", ButtonType = "Toggle",
          UserPin = true, PinStyle = "Input" })
  end
  for o = 1, nOut do
    add({ Name = "Output " .. o, ControlType = "Button", ButtonType = "Toggle",
          UserPin = true, PinStyle = "Input" })
  end

  -- Editable names (Names page). Blank falls back to "Input N"/"Output N".
  for i = 1, nIn do
    add({ Name = "Input Name " .. i, ControlType = "Text",
          UserPin = true, PinStyle = "Input" })
  end
  for o = 1, nOut do
    add({ Name = "Output Name " .. o, ControlType = "Text",
          UserPin = true, PinStyle = "Input" })
  end

  add({ Name = "Route to All", ControlType = "Button", ButtonType = "Trigger",
        UserPin = true, PinStyle = "Input" })
  add({ Name = "One to One", ControlType = "Button", ButtonType = "Trigger",
        UserPin = true, PinStyle = "Input" })
  add({ Name = "Clear Selection", ControlType = "Button", ButtonType = "Trigger",
        UserPin = true, PinStyle = "Input" })
  add({ Name = "Refresh Status", ControlType = "Button", ButtonType = "Trigger",
        UserPin = true, PinStyle = "Input" })

  add({ Name = "Selected Input", ControlType = "Text", UserPin = true, PinStyle = "Output" })
  add({ Name = "Route Status", ControlType = "Text", UserPin = true, PinStyle = "Output" })
  add({ Name = "Routing", ControlType = "Text", UserPin = true, PinStyle = "Output" })

  add({ Name = "Beep", ControlType = "Button", ButtonType = "Toggle",
        UserPin = true, PinStyle = "Input" })

  -- Matrix scenes (Presets page). Tap recalls; Save Mode + tap twice saves.
  if nPresets > 0 then
    for p = 1, nPresets do
      add({ Name = "Preset " .. p, ControlType = "Button", ButtonType = "Toggle",
            UserPin = true, PinStyle = "Input" })
    end
    add({ Name = "Preset Save Mode", ControlType = "Button", ButtonType = "Toggle",
          UserPin = true, PinStyle = "Input" })
    add({ Name = "Preset Status", ControlType = "Text", UserPin = true, PinStyle = "Output" })
  end

  -- Lit/unlit button colors (Setup page): swatch buttons pick, the
  -- text fields hold hex "#RRGGBB" or a color name for custom colors.
  add({ Name = "Input Color", ControlType = "Text", UserPin = true, PinStyle = "Input" })
  add({ Name = "Output Color", ControlType = "Text", UserPin = true, PinStyle = "Input" })
  add({ Name = "Off Color", ControlType = "Text", UserPin = true, PinStyle = "Input" })
  add({ Name = "Colors All Blue", ControlType = "Button", ButtonType = "Trigger",
        UserPin = true, PinStyle = "Input" })
  add({ Name = "Colors Cyan Green", ControlType = "Button", ButtonType = "Trigger",
        UserPin = true, PinStyle = "Input" })
  for _, kind in ipairs({ "Input", "Output" }) do
    for _, sw in ipairs(COLOR_SWATCHES) do
      add({ Name = kind .. " Color " .. sw[1], ControlType = "Button",
            ButtonType = "Trigger", UserPin = true, PinStyle = "Input" })
    end
  end

  add({ Name = "IP Address", ControlType = "Text", UserPin = true, PinStyle = "Input" })
  add({ Name = "Port", ControlType = "Text", UserPin = true, PinStyle = "Input" })
  add({ Name = "Connect", ControlType = "Button", ButtonType = "Trigger",
        UserPin = true, PinStyle = "Input" })
  add({ Name = "Connected", ControlType = "Indicator", IndicatorType = "Led",
        UserPin = true, PinStyle = "Output" })
  add({ Name = "Status", ControlType = "Text", UserPin = true, PinStyle = "Output" })
  add({ Name = "Log", ControlType = "Text", UserPin = true, PinStyle = "Output" })
  add({ Name = "Plugin Version", ControlType = "Text", UserPin = true, PinStyle = "Output" })

  return ctrls
end

-- ================= Pages =================
local function pageNames(props)
  local _, _, nPresets = countsFrom(props)
  local pages = { "Switch" }
  if nPresets > 0 then table.insert(pages, "Presets") end
  table.insert(pages, "Setup")
  table.insert(pages, "Names")
  table.insert(pages, "View")
  return pages
end

function GetPages(props)
  local pages = {}
  for _, name in ipairs(pageNames(props)) do
    table.insert(pages, { name = name })
  end
  return pages
end

-- ================= Layout =================
function GetControlLayout(props)
  local nIn, nOut, nPresets = countsFrom(props)
  local layout = {}
  local graphics = {}
  local z = 0
  local function nextZ() z = z + 1; return z end

  -- Button grid inside a 340x380 group box, sized to the count:
  -- up to 18 = 3 columns (18x18 keeps its familiar 3x6), 19-36 = 6
  -- columns. Buttons stretch to fill the box, so a 9x9 gets big
  -- 3x3 buttons instead of a half-empty grid.
  local function grid(count)
    local cols = (count <= 18) and 3 or 6
    local rows = math.ceil(count / cols)
    local gap = 6
    local w = math.floor((324 - gap * (cols - 1)) / cols)
    local h = math.min(112, math.floor((348 - gap * (rows - 1)) / rows))
    local font = (w >= 100) and 13 or ((w >= 70) and 11 or 10)
    return cols, w, h, gap, font
  end

  -- Header and status bar appear on every page.
  table.insert(graphics, {
    Type = "Label",
    Text = "Wolfpack Modular Matrix  —  " .. nIn .. " x " .. nOut ..
           "  ·  v" .. PLUGIN_VERSION,
    Position = { 16, 10 }, Size = { 700, 26 }, FontSize = 17,
    Color = COLOR_TEXT, ZOrder = nextZ()
  })
  layout["Status"] = {
    PrettyName = "Status", Style = "Text", Position = { 16, 466 },
    Size = { 760, 24 }, FontSize = 12, IsReadOnly = true, ZOrder = nextZ()
  }
  layout["Connected"] = {
    PrettyName = "Connected", Style = "Led", Position = { 790, 466 },
    Size = { 24, 24 }, Color = COLOR_ROUTE, ZOrder = nextZ()
  }
  table.insert(graphics, {
    Type = "Label", Text = "Connected", Position = { 820, 468 },
    Size = { 90, 20 }, FontSize = 12, Color = COLOR_TEXT, ZOrder = nextZ()
  })

  local page = pageNames(props)[props["page_index"].Value]

  if page == "Switch" then
    -- ---- Switch page: input grid | status | output grid (as on the touch screen)
    table.insert(graphics, {
      Type = "GroupBox", Text = "Inputs", Position = { 8, 44 },
      Size = { 340, 380 }, Fill = COLOR_BOX, StrokeWidth = 1,
      CornerRadius = 6, ZOrder = nextZ()
    })
    table.insert(graphics, {
      Type = "GroupBox", Text = "Outputs", Position = { 652, 44 },
      Size = { 340, 380 }, Fill = COLOR_BOX, StrokeWidth = 1,
      CornerRadius = 6, ZOrder = nextZ()
    })

    local inCols, inW, inH, inGap, inFont = grid(nIn)
    for i = 1, nIn do
      local col = (i - 1) % inCols
      local row = math.floor((i - 1) / inCols)
      layout["Input " .. i] = {
        PrettyName = "Input " .. i, Style = "Button", ButtonStyle = "Toggle",
        Legend = "Input " .. i,
        Position = { 16 + col * (inW + inGap), 68 + row * (inH + inGap) },
        Size = { inW, inH },
        Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = inFont,
        WordWrap = true, ZOrder = nextZ()
      }
    end
    local outCols, outW, outH, outGap, outFont = grid(nOut)
    for o = 1, nOut do
      local col = (o - 1) % outCols
      local row = math.floor((o - 1) / outCols)
      layout["Output " .. o] = {
        PrettyName = "Output " .. o, Style = "Button", ButtonStyle = "Toggle",
        Legend = "Output " .. o,
        Position = { 660 + col * (outW + outGap), 68 + row * (outH + outGap) },
        Size = { outW, outH },
        Color = COLOR_ROUTE, OffColor = COLOR_OFF, FontSize = outFont,
        WordWrap = true, ZOrder = nextZ()
      }
    end

    layout["Selected Input"] = {
      PrettyName = "Selected Input", Style = "Text",
      Position = { 356, 68 }, Size = { 288, 28 }, FontSize = 12,
      IsReadOnly = true, ZOrder = nextZ()
    }
    layout["Route Status"] = {
      PrettyName = "Route Status", Style = "Text", HTextAlign = "Left",
      Position = { 356, 104 }, Size = { 288, 148 },
      FontSize = (nIn <= 18) and 11 or 9,
      IsReadOnly = true, WordWrap = true, ZOrder = nextZ()
    }
    layout["Route to All"] = {
      PrettyName = "Route to All", Style = "Button", ButtonStyle = "Trigger",
      Legend = "Route to All", Position = { 356, 264 }, Size = { 140, 44 },
      Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 13, ZOrder = nextZ()
    }
    layout["One to One"] = {
      PrettyName = "One to One", Style = "Button", ButtonStyle = "Trigger",
      Legend = "1 : 1", Position = { 504, 264 }, Size = { 140, 44 },
      Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 13, ZOrder = nextZ()
    }
    layout["Clear Selection"] = {
      PrettyName = "Clear Selection", Style = "Button", ButtonStyle = "Trigger",
      Legend = "Clear", Position = { 356, 316 }, Size = { 140, 44 },
      Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 13, ZOrder = nextZ()
    }
    layout["Refresh Status"] = {
      PrettyName = "Refresh Status", Style = "Button", ButtonStyle = "Trigger",
      Legend = "Refresh", Position = { 504, 316 }, Size = { 140, 44 },
      Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 13, ZOrder = nextZ()
    }

  elseif page == "Presets" then
    -- ---- Presets page: matrix scenes. Tap recalls; Save Mode arms
    -- saving, and overwriting takes a second tap on the same preset.
    table.insert(graphics, {
      Type = "Label",
      Text = "Tap a preset to recall it. To save: turn on Save Mode, tap a preset, tap it again to overwrite.",
      Position = { 16, 44 }, Size = { 950, 22 }, FontSize = 12,
      Color = COLOR_TEXT, ZOrder = nextZ()
    })
    local cols = (nPresets <= 9) and 3 or ((nPresets <= 16) and 4 or 8)
    local rows = math.ceil(nPresets / cols)
    local gap = 8
    local w = math.floor((968 - gap * (cols - 1)) / cols)
    local h = math.min(84, math.floor((300 - gap * (rows - 1)) / rows))
    for p = 1, nPresets do
      local col = (p - 1) % cols
      local row = math.floor((p - 1) / cols)
      layout["Preset " .. p] = {
        PrettyName = "Preset " .. p, Style = "Button", ButtonStyle = "Toggle",
        Legend = "Preset " .. p,
        Position = { 16 + col * (w + gap), 72 + row * (h + gap) },
        Size = { w, h },
        Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 14,
        WordWrap = true, ZOrder = nextZ()
      }
    end
    layout["Preset Save Mode"] = {
      PrettyName = "Preset Save Mode", Style = "Button", ButtonStyle = "Toggle",
      Legend = "Save Mode", Position = { 16, 388 }, Size = { 180, 48 },
      Color = { 192, 0, 0 }, OffColor = COLOR_OFF, FontSize = 14,
      ZOrder = nextZ()
    }
    layout["Preset Status"] = {
      PrettyName = "Preset Status", Style = "Text",
      Position = { 212, 388 }, Size = { 772, 48 }, FontSize = 13,
      IsReadOnly = true, WordWrap = true, ZOrder = nextZ()
    }

  elseif page == "Setup" then
    -- ---- Setup page: connection, names from the matrix, button
    -- colors with swatches, and the log.
    table.insert(graphics, {
      Type = "GroupBox", Text = "Connection", Position = { 16, 48 },
      Size = { 470, 132 }, Fill = COLOR_BOX, StrokeWidth = 1,
      CornerRadius = 6, ZOrder = nextZ()
    })
    table.insert(graphics, {
      Type = "GroupBox", Text = "Log", Position = { 502, 48 },
      Size = { 480, 400 }, Fill = COLOR_BOX, StrokeWidth = 1,
      CornerRadius = 6, ZOrder = nextZ()
    })

    layout["IP Address"] = {
      PrettyName = "IP Address", Style = "Text",
      Position = { 24, 74 }, Size = { 220, 28 }, FontSize = 13, ZOrder = nextZ()
    }
    layout["Port"] = {
      PrettyName = "Port", Style = "Text",
      Position = { 256, 74 }, Size = { 100, 28 }, FontSize = 13, ZOrder = nextZ()
    }
    layout["Plugin Version"] = {
      PrettyName = "Plugin Version", Style = "Text",
      Position = { 24, 152 }, Size = { 440, 22 }, FontSize = 11,
      IsReadOnly = true, ZOrder = nextZ()
    }
    layout["Connect"] = {
      PrettyName = "Connect", Style = "Button", ButtonStyle = "Trigger",
      Legend = "Connect", Position = { 24, 108 }, Size = { 140, 40 },
      Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 14, ZOrder = nextZ()
    }
    layout["Beep"] = {
      PrettyName = "Beep", Style = "Button", ButtonStyle = "Toggle",
      Legend = "Beep", Position = { 172, 108 }, Size = { 298, 40 },
      Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 14, ZOrder = nextZ()
    }
    layout["Log"] = {
      PrettyName = "Log", Style = "Text", HTextAlign = "Left",
      Position = { 510, 66 }, Size = { 464, 370 }, FontSize = 10,
      IsReadOnly = true, WordWrap = true, ZOrder = nextZ()
    }

    -- Button colors: tap a swatch, or type a custom hex/name below.
    table.insert(graphics, {
      Type = "GroupBox", Text = "Button Colors — tap a swatch",
      Position = { 16, 204 }, Size = { 470, 154 }, Fill = COLOR_BOX,
      StrokeWidth = 1, CornerRadius = 6, ZOrder = nextZ()
    })
    layout["Colors All Blue"] = {
      PrettyName = "Colors All Blue", Style = "Button", ButtonStyle = "Trigger",
      Legend = "All Blue", Position = { 24, 228 }, Size = { 140, 34 },
      Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 13, ZOrder = nextZ()
    }
    layout["Colors Cyan Green"] = {
      PrettyName = "Colors Cyan Green", Style = "Button", ButtonStyle = "Trigger",
      Legend = "Cyan + Green", Position = { 172, 228 }, Size = { 150, 34 },
      Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 13, ZOrder = nextZ()
    }
    local swatchRows = {
      { "Input", "Lit input", 270 },
      { "Output", "Lit output", 304 },
    }
    for _, row in ipairs(swatchRows) do
      table.insert(graphics, {
        Type = "Label", Text = row[2],
        Position = { 24, row[3] + 5 }, Size = { 76, 22 }, FontSize = 12,
        Color = COLOR_TEXT, ZOrder = nextZ()
      })
      for idx, sw in ipairs(COLOR_SWATCHES) do
        layout[row[1] .. " Color " .. sw[1]] = {
          PrettyName = row[1] .. " Color " .. sw[1], Style = "Button",
          ButtonStyle = "Trigger", Legend = sw[1],
          Position = { 102 + (idx - 1) * 62, row[3] }, Size = { 58, 30 },
          Color = sw[3], OffColor = sw[3], FontSize = 10, ZOrder = nextZ()
        }
      end
    end
    -- Custom hex/name fields stay available under the swatches' box
    -- edge: three compact fields with tiny labels.
    local hexFields = {
      { "Input Color", "In", 24 }, { "Output Color", "Out", 176 },
      { "Off Color", "Off", 328 },
    }
    for _, f in ipairs(hexFields) do
      table.insert(graphics, {
        Type = "Label", Text = f[2],
        Position = { f[3], 340 }, Size = { 30, 18 }, FontSize = 10,
        Color = COLOR_TEXT, ZOrder = nextZ()
      })
      layout[f[1]] = {
        PrettyName = f[1], Style = "Text",
        Position = { f[3] + 32, 338 }, Size = { 104, 20 }, FontSize = 11,
        ZOrder = nextZ()
      }
    end

  elseif page == "Names" then
    -- ---- Names page: editable input/output names, blank = generic.
    -- Two columns per side so 36 names fit: inputs left half, outputs
    -- right half, each split top-to-bottom across its two columns.
    table.insert(graphics, {
      Type = "Label",
      Text = "Type a name for each input/output. Leave blank for \"Input N\" / \"Output N\".",
      Position = { 16, 44 }, Size = { 900, 22 }, FontSize = 12,
      Color = COLOR_TEXT, ZOrder = nextZ()
    })
    local function nameFields(kind, count, x0)
      local rowsPerCol = math.ceil(count / 2)
      local rowH = math.min(52, math.floor(360 / rowsPerCol))
      local font = (rowH >= 30) and 12 or 10
      for n = 1, count do
        local col = math.floor((n - 1) / rowsPerCol)
        local row = (n - 1) % rowsPerCol
        local x = x0 + col * 244
        local y = 72 + row * rowH
        table.insert(graphics, {
          Type = "Label", Text = kind .. " " .. n,
          Position = { x, y + 2 }, Size = { 64, 20 }, FontSize = font,
          Color = COLOR_TEXT, ZOrder = nextZ()
        })
        layout[kind .. " Name " .. n] = {
          PrettyName = kind .. " Name " .. n, Style = "Text",
          Position = { x + 68, y }, Size = { 168, math.min(36, math.max(18, rowH - 6)) },
          FontSize = font, ZOrder = nextZ()
        }
      end
    end
    nameFields("Input", nIn, 16)
    nameFields("Output", nOut, 508)

  elseif page == "View" then
    -- ---- View page: full routing table
    table.insert(graphics, {
      Type = "GroupBox", Text = "Current Routing — output ← input",
      Position = { 16, 48 }, Size = { 968, 360 }, Fill = COLOR_BOX,
      StrokeWidth = 1, CornerRadius = 6, ZOrder = nextZ()
    })
    layout["Routing"] = {
      PrettyName = "Routing", Style = "Text", HTextAlign = "Left",
      Position = { 24, 66 }, Size = { 952, 330 },
      FontSize = (nOut <= 18) and 13 or ((nOut <= 24) and 11 or 9),
      IsReadOnly = true, WordWrap = true, ZOrder = nextZ()
    }
    layout["Refresh Status"] = {
      PrettyName = "Refresh Status", Style = "Button", ButtonStyle = "Trigger",
      Legend = "Refresh", Position = { 860, 416 }, Size = { 124, 36 },
      Color = COLOR_ON, OffColor = COLOR_OFF, FontSize = 13, ZOrder = nextZ()
    }
  end

  return layout, graphics
end

-- ================= Runtime =================
-- Q-SYS exposes the runtime control table as "Controls" (capital C).
-- Lua is case-sensitive: guarding on lowercase "controls" prevents the
-- entire runtime block from executing.
if Controls then

  local N_IN, N_OUT, N_PRESETS = countsFrom(Properties)

  -- Button color setting: hex "#RGB"/"#RRGGBB" or a Q-SYS/CSS color
  -- name, from the Setup page. Anything else falls back to the default
  -- so a typo can't leave buttons colorless.
  local function colorSetting(controlName, default)
    local ctrl = Controls[controlName]
    local value = ctrl and (ctrl.String or ""):match("^%s*(.-)%s*$") or ""
    if value:match("^#%x%x%x$") or value:match("^#%x%x%x%x%x%x$")
       or value:match("^[A-Za-z]+$") then
      return value
    end
    return default
  end

  -- Display name for an input/output: the Names-page text if set,
  -- otherwise the generic "Input N" / "Output N".
  local function inputLabel(i)
    local ctrl = Controls["Input Name " .. i]
    local name = ctrl and (ctrl.String or ""):match("^%s*(.-)%s*$") or ""
    if name ~= "" then return name end
    return "Input " .. i
  end
  local function outputLabel(o)
    local ctrl = Controls["Output Name " .. o]
    local name = ctrl and (ctrl.String or ""):match("^%s*(.-)%s*$") or ""
    if name ~= "" then return name end
    return "Output " .. o
  end

  local sock = TcpSocket.New()
  sock.ReconnectTimeout = 0 -- this plugin handles retries itself below
  local selectedInput = 0
  local activePreset = 0   -- last recalled/saved preset, 0 = none/manual
  local saveMode = false
  local armedPreset = 0    -- preset awaiting overwrite-confirm tap
  local routes = {}
  for o = 1, N_OUT do routes[o] = 0 end
  local rxBuf = ""
  local logLines = {}
  local outQueue = {}
  local updating = false
  local retryPending = false
  local pollQueue = {}
  local pendingQuery = 0
  local pollWaiting = false
  local pollReplies = 0
  local pollParsed = 0

  local pollTimer = Timer.New()
  local refreshTimer = Timer.New()
  local rxIdleTimer = Timer.New()

  -- Keep explicit global references to the long-lived socket/timers so
  -- Q-SYS cannot garbage-collect them while the design is running.
  WolfpackSocket = sock
  WolfpackPollTimer = pollTimer
  WolfpackRefreshTimer = refreshTimer
  WolfpackRxIdleTimer = rxIdleTimer

  local function logMsg(txt)
    print(txt)
    table.insert(logLines, 1, txt)
    while #logLines > 30 do table.remove(logLines) end
    local lines = {}
    for i = #logLines, 1, -1 do table.insert(lines, logLines[i]) end
    Controls["Log"].String = table.concat(lines, "\n")
  end

  local function setStatus(txt)
    Controls["Status"].String = txt
  end

  -- Make raw socket bytes visible in the Log, including CR/LF and any
  -- non-printable bytes, so an undocumented reply format can be identified.
  local function escapeRaw(txt)
    return (txt:gsub(".", function(ch)
      local b = string.byte(ch)
      if ch == "\r" then return "\\r" end
      if ch == "\n" then return "\\n" end
      if ch == "\t" then return "\\t" end
      if b < 32 or b > 126 then return string.format("\\x%02X", b) end
      return ch
    end))
  end

  -- Refresh every readout that shows routing: the compact list on the
  -- Switch page, the full table on the View page, the lit input/output
  -- buttons, and the selection text. With no input selected, every active
  -- input and routed output lights. With an input selected, only that
  -- input and the outputs it feeds light, like the matrix touch screen.
  local function updateRouteDisplay()
    local byInput = {}
    for o = 1, N_OUT do
      local inp = routes[o]
      if inp > 0 then
        byInput[inp] = byInput[inp] or {}
        table.insert(byInput[inp], outputLabel(o))
      end
    end
    local compact = {}
    for i = 1, N_IN do
      if byInput[i] then
        table.insert(compact, inputLabel(i) .. " (" .. i .. ") → " .. table.concat(byInput[i], ", "))
      end
    end
    if #compact == 0 then
      Controls["Route Status"].String = "No routes"
    else
      Controls["Route Status"].String = table.concat(compact, "\n")
    end

    local full = {}
    for o = 1, N_OUT do
      local inp = routes[o]
      if inp > 0 then
        table.insert(full, outputLabel(o) .. " (" .. o .. ")  ←  " .. inputLabel(inp) .. " (" .. inp .. ")")
      else
        table.insert(full, outputLabel(o) .. " (" .. o .. ")  ←  —")
      end
    end
    Controls["Routing"].String = table.concat(full, "\n")

    -- Lit colors come from the Setup-page settings. Setting .Color
    -- metadata each refresh overrides the UCI editor's button colors,
    -- so plugin panel and UCI always match the setting.
    local inColor = colorSetting("Input Color", DEFAULT_INPUT_COLOR)
    local outColor = colorSetting("Output Color", DEFAULT_OUTPUT_COLOR)
    local offColor = colorSetting("Off Color", DEFAULT_OFF_COLOR)

    updating = true
    for i = 1, N_IN do
      local lit
      if selectedInput > 0 then
        lit = (i == selectedInput)
      else
        lit = (byInput[i] ~= nil)
      end
      Controls["Input " .. i].Legend = inputLabel(i)
      Controls["Input " .. i].Boolean = lit
      Controls["Input " .. i].Color = lit and inColor or offColor
    end
    for o = 1, N_OUT do
      local lit
      if selectedInput > 0 then
        lit = (routes[o] == selectedInput)
      else
        lit = (routes[o] > 0)
      end
      Controls["Output " .. o].Legend = outputLabel(o)
      Controls["Output " .. o].Boolean = lit
      Controls["Output " .. o].Color = lit and outColor or offColor
    end
    for p = 1, N_PRESETS do
      local lit = (p == activePreset) or (p == armedPreset)
      Controls["Preset " .. p].Legend = "Preset " .. p
      Controls["Preset " .. p].Boolean = lit
      Controls["Preset " .. p].Color = lit and inColor or offColor
    end
    if N_PRESETS > 0 then
      Controls["Preset Save Mode"].Boolean = saveMode
      Controls["Preset Save Mode"].Color = saveMode and "#C00000" or offColor
    end
    updating = false

    if selectedInput > 0 then
      Controls["Selected Input"].String = "Selected: " .. inputLabel(selectedInput) .. " (" .. selectedInput .. ")"
    else
      Controls["Selected Input"].String = "Tap an input, then tap outputs to route it."
    end
  end

  local function selectInput(n)
    selectedInput = n
    updateRouteDisplay()
  end

  local function connect()
    local ip = (Controls["IP Address"].String or ""):match("^%s*(.-)%s*$")
    if ip == "" then ip = DEFAULT_IP end
    Controls["IP Address"].String = ip

    local portText = (Controls["Port"].String or ""):match("^%s*(.-)%s*$")
    local port = tonumber(portText) or DEFAULT_PORT
    Controls["Port"].String = tostring(port)
    if sock.IsConnected then sock:Disconnect() end
    setStatus("Connecting to " .. ip .. ":" .. port .. " ...")
    logMsg("Connecting to " .. ip .. ":" .. port)
    sock:Connect(ip, port)
  end

  -- Send a command (already ends with "."). If the socket is down the
  -- command is queued and flushed on connect, so a tap is never lost.
  local function sendCmd(cmd, quiet)
    if sock.IsConnected then
      sock:Write(cmd)
      if not quiet then logMsg("TX: " .. cmd) end
      return true
    else
      table.insert(outQueue, cmd)
      logMsg("TX queued (not connected): " .. cmd)
      connect()
      return false
    end
  end

  -- Poll every input's routing (Y?.) strictly one at a time. Wait for a
  -- reply (or an 800 ms timeout) before sending the next query so replies
  -- cannot be overrun or pushed out of the Log by later TX lines.
  local sendNextPoll
  local function finishPollWait()
    if not pollWaiting then return end
    pollTimer:Stop()
    pollWaiting = false
    pendingQuery = 0
    Timer.CallAfter(function() sendNextPoll() end, 0.1)
  end

  sendNextPoll = function()
    if not sock.IsConnected or pollWaiting then return end
    local n = table.remove(pollQueue, 1)
    if not n then
      if pollReplies == 0 then
        setStatus("Connected — no reply to routing queries (see Log)")
        logMsg("Routing poll complete: no replies received")
      elseif pollParsed == 0 then
        setStatus("Connected — routing reply not recognised (see Log)")
        logMsg("Routing poll complete: " .. pollReplies ..
               " repl" .. (pollReplies == 1 and "y" or "ies") .. ", none parsed")
      else
        setStatus("Connected — routing updated")
        logMsg("Routing poll complete: " .. pollParsed .. " input(s) parsed")
      end
      return
    end
    pendingQuery = n
    pollWaiting = true
    sendCmd(n .. "?.", true)
    pollTimer:Start(0.8)
  end

  local function refreshRoutes()
    if not sock.IsConnected then return end
    if pollWaiting or #pollQueue > 0 then return end
    pollQueue = {}
    pollReplies = 0
    pollParsed = 0
    for i = 1, N_IN do table.insert(pollQueue, i) end
    logMsg("Polling routing: 1?. to " .. N_IN .. "?.")
    sendNextPoll()
  end

  pollTimer.EventHandler = function()
    pollTimer:Stop()
    if pollWaiting then
      logMsg("No reply to " .. pendingQuery .. "?.")
      finishPollWait()
    end
  end

  local function scheduleRetry()
    if retryPending then return end
    retryPending = true
    Timer.CallAfter(function()
      retryPending = false
      if not sock.IsConnected then connect() end
    end, 5)
  end

  local function handleAck(kind)
    if pollWaiting then pollReplies = pollReplies + 1 end
    if kind == "OK" then
      setStatus("Last reply: OK")
    else
      setStatus("Last reply: ERR — command rejected")
    end
  end

  -- Parse a "Y?." status reply. HDTV Supply does not publish the reply
  -- format, so accept the plausible shapes:
  --   "3->1,2,3" / "3->1 3->2" / "3X1&2&3." / "3:1,2,3"
  --   "Input 3 outputs 1,2,3" / a bare output list answering pendingQuery
  -- Raw bytes are logged before parsing, so anything still unrecognised
  -- remains visible verbatim in the Log. Returns true if routes changed.
  local function applyInputRoutes(n, outs)
    for o = 1, N_OUT do if routes[o] == n then routes[o] = 0 end end
    for _, o in ipairs(outs) do routes[o] = n end
    updateRouteDisplay()
  end

  local function extractOutputs(rest)
    local outs, seen = {}, {}
    for num in rest:gmatch("(%d+)") do
      local o = tonumber(num)
      if o and o >= 1 and o <= N_OUT and not seen[o] then
        seen[o] = true
        table.insert(outs, o)
      end
    end
    return outs
  end

  local function parseRouteLine(line)
    local text = line:match("^%s*(.-)%s*$") or ""

    -- One or more explicit input->output pairs.
    local byInput, foundPair = {}, false
    for inp, out in text:gmatch("(%d+)%s*%->%s*(%d+)") do
      local n, o = tonumber(inp), tonumber(out)
      if n and o and n >= 1 and n <= N_IN and o >= 1 and o <= N_OUT then
        byInput[n] = byInput[n] or {}
        table.insert(byInput[n], o)
        foundPair = true
      end
    end
    if foundPair then
      for n, outs in pairs(byInput) do applyInputRoutes(n, outs) end
      return true
    end

    local inp, rest = text:match("^(%d+)%s*[Xx]%s*(.*)$")
    if not inp then inp, rest = text:match("^(%d+)%s*[:=]%s*(.+)$") end
    if not inp then inp, rest = text:match("^[Ii]nput%s*(%d+)%D+(.+)$") end
    if inp then
      local n = tonumber(inp)
      if not n or n < 1 or n > N_IN then return false end
      local lower = rest:lower()
      if lower:find("none", 1, true) or lower:find("no output", 1, true)
         or lower:find("off", 1, true) then
        applyInputRoutes(n, {})
        return true
      end
      local outs = extractOutputs(rest)
      -- "5x." (nothing after the x) is the matrix saying input 5
      -- feeds no outputs — a real answer, not an unparsed reply.
      applyInputRoutes(n, outs)
      return true
    end

    -- A bare output list can only be interpreted against the query that
    -- is currently outstanding (for example "1&2&3&5&6&10.").
    if pendingQuery > 0 and text:match("^[%d%s,&%.]+$") then
      local outs = extractOutputs(text)
      if #outs > 0 then
        applyInputRoutes(pendingQuery, outs)
        return true
      end
    end

    return false
  end

  local function handleLine(line)
    if pollWaiting then pollReplies = pollReplies + 1 end
    if parseRouteLine(line) then
      if pollWaiting then pollParsed = pollParsed + 1 end
    else
      logMsg("Unparsed reply: " .. escapeRaw(line))
    end
  end

  -- Drain the socket buffer into rxBuf and pull out complete messages.
  -- The matrix replies "OK"/"ERR" (possibly with CR/LF) and query replies
  -- as lines or route echoes ending in ".". If a reply has no terminator,
  -- the idle timer below flushes it after 350 ms instead of losing it.
  local function processRx()
    while #rxBuf > 0 do
      local a, b = rxBuf:find("^%s*OK")
      if a then
        rxBuf = rxBuf:sub(b + 1)
        handleAck("OK")
      else
        local a2, b2 = rxBuf:find("^%s*ERR")
        if a2 then
          rxBuf = rxBuf:sub(b2 + 1)
          handleAck("ERR")
        else
          local nl = rxBuf:find("[\r\n]")
          if nl then
            local line = rxBuf:sub(1, nl - 1)
            rxBuf = rxBuf:sub(nl + 1)
            if line:match("%S") then handleLine(line) end
          else
            local dot = rxBuf:find(".", 1, true)
            if dot then
              local line = rxBuf:sub(1, dot)
              rxBuf = rxBuf:sub(dot + 1)
              if line:match("%S") then handleLine(line) end
            else
              break -- incomplete message; idle timer will flush it
            end
          end
        end
      end
    end
    if #rxBuf > 0 then
      rxIdleTimer:Start(0.35)
    else
      rxIdleTimer:Stop()
    end
  end

  rxIdleTimer.EventHandler = function()
    rxIdleTimer:Stop()
    if #rxBuf > 0 then
      local line = rxBuf
      rxBuf = ""
      if line:match("%S") then handleLine(line) end
    end
    if pollWaiting then finishPollWait() end
  end

  local function resetPollState()
    pollQueue = {}
    pendingQuery = 0
    pollWaiting = false
    pollTimer:Stop()
    rxIdleTimer:Stop()
    rxBuf = ""
  end

  sock.EventHandler = function(s, evt, err)
    if evt == TcpSocket.Events.Connected then
      resetPollState()
      retryPending = false
      Controls["Connected"].Value = 1
      setStatus("Connected")
      logMsg("Connected to matrix")
      for _, cmd in ipairs(outQueue) do
        s:Write(cmd)
        logMsg("TX: " .. cmd)
      end
      outQueue = {}
      refreshRoutes()
    elseif evt == TcpSocket.Events.Reconnect then
      setStatus("Reconnecting ...")
    elseif evt == TcpSocket.Events.Data then
      if s.BufferLength > 0 then
        local data = s:Read(s.BufferLength)
        if data and data ~= "" then
          logMsg("RX raw: " .. escapeRaw(data))
          rxBuf = rxBuf .. data
          processRx()
          if pollWaiting and #rxBuf == 0 then finishPollWait() end
        end
      end
    elseif evt == TcpSocket.Events.Closed then
      resetPollState()
      Controls["Connected"].Value = 0
      setStatus("Disconnected from matrix")
      logMsg("Socket closed")
      scheduleRetry()
    elseif evt == TcpSocket.Events.Error then
      resetPollState()
      Controls["Connected"].Value = 0
      setStatus("Socket error: " .. (err or ""))
      logMsg("Socket error: " .. (err or ""))
      scheduleRetry()
    elseif evt == TcpSocket.Events.Timeout then
      setStatus("Socket timeout")
      logMsg("Socket timeout")
    end
  end

  -- ---- Control handlers ----
  for i = 1, N_IN do
    Controls["Input " .. i].EventHandler = function(ctrl)
      if updating then return end
      -- Active inputs are already lit when nothing is selected, so a tap
      -- cannot be inferred from the toggle's new Boolean value alone.
      if selectedInput == i then
        selectInput(0)
      else
        selectInput(i)
      end
    end
  end

  for o = 1, N_OUT do
    Controls["Output " .. o].EventHandler = function(ctrl)
      if updating then return end
      if selectedInput == 0 then
        updateRouteDisplay() -- restore the lit state the tap flipped
        setStatus("Select an input first, then tap an output.")
        return
      end
      local cmd = string.format("%dX%d.", selectedInput, o)
      if sendCmd(cmd) then
        routes[o] = selectedInput
        activePreset = 0
        updateRouteDisplay()
        setStatus("Sent " .. cmd .. " — awaiting OK")
      else
        updateRouteDisplay()
      end
    end
  end

  Controls["Route to All"].EventHandler = function()
    if selectedInput == 0 then
      setStatus("Select an input first.")
      return
    end
    local cmd = string.format("%dAll.", selectedInput)
    if sendCmd(cmd) then
      for o = 1, N_OUT do routes[o] = selectedInput end
      activePreset = 0
      updateRouteDisplay()
      setStatus("Sent " .. cmd)
    end
  end

  Controls["One to One"].EventHandler = function()
    if sendCmd("All1.") then
      -- Outputs past the input count have no 1:1 source.
      for o = 1, N_OUT do routes[o] = (o <= N_IN) and o or 0 end
      activePreset = 0
      updateRouteDisplay()
      setStatus("Sent All1.")
    end
  end

  -- Renaming on the Names page updates legends/readouts immediately.
  for i = 1, N_IN do
    Controls["Input Name " .. i].EventHandler = function()
      updateRouteDisplay()
    end
  end
  for o = 1, N_OUT do
    Controls["Output Name " .. o].EventHandler = function()
      updateRouteDisplay()
    end
  end

  -- Presets are the matrix's own scenes (SaveY./RecallY.), so they
  -- survive power cycles and work from the touch screen too. Recall is
  -- one tap. Saving is deliberately two taps on the same preset while
  -- Save Mode is on, so a stray tap can't overwrite a scene.
  local function presetStatus(txt)
    if N_PRESETS > 0 then Controls["Preset Status"].String = txt end
    setStatus(txt)
  end

  for p = 1, N_PRESETS do
    Controls["Preset " .. p].EventHandler = function()
      if updating then return end
      if saveMode then
        if armedPreset ~= p then
          armedPreset = p
          presetStatus("Tap " .. ("Preset " .. p) ..
                       " again to overwrite it with the current routing.")
          updateRouteDisplay()
          return
        end
        armedPreset = 0
        saveMode = false
        if sendCmd("Save" .. p .. ".") then
          activePreset = p
          presetStatus("Saved current routing to " .. ("Preset " .. p) .. ".")
        else
          presetStatus("Save" .. p .. ". queued — not connected.")
        end
        updateRouteDisplay()
      else
        if sendCmd("Recall" .. p .. ".") then
          activePreset = p
          presetStatus("Recalled " .. ("Preset " .. p) .. ".")
          -- Re-poll shortly after so the panel shows the recalled
          -- routing, whatever the scene contained.
          Timer.CallAfter(function() refreshRoutes() end, 0.7)
        else
          presetStatus("Recall" .. p .. ". queued — not connected.")
        end
        updateRouteDisplay()
      end
    end
  end

  if N_PRESETS > 0 then
    Controls["Preset Save Mode"].EventHandler = function()
      if updating then return end
      saveMode = not saveMode
      armedPreset = 0
      presetStatus(saveMode
        and "Save Mode ON — tap a preset, then tap it again to overwrite."
        or "Save Mode off — tap a preset to recall it.")
      updateRouteDisplay()
    end
  end

  -- Changing a color on Setup re-lights the panel immediately.
  for _, name in ipairs({ "Input Color", "Output Color", "Off Color" }) do
    Controls[name].EventHandler = function()
      updateRouteDisplay()
    end
  end

  -- Swatch taps set the color fields; All Blue is the old look.
  for _, kind in ipairs({ "Input", "Output" }) do
    for _, sw in ipairs(COLOR_SWATCHES) do
      Controls[kind .. " Color " .. sw[1]].EventHandler = function()
        Controls[kind .. " Color"].String = sw[2]
        updateRouteDisplay()
        setStatus(kind .. " lit color: " .. sw[1] .. " (" .. sw[2] .. ")")
      end
    end
  end
  Controls["Colors All Blue"].EventHandler = function()
    Controls["Input Color"].String = DEFAULT_INPUT_COLOR
    Controls["Output Color"].String = DEFAULT_INPUT_COLOR
    updateRouteDisplay()
    setStatus("Button colors: all blue.")
  end
  Controls["Colors Cyan Green"].EventHandler = function()
    Controls["Input Color"].String = DEFAULT_INPUT_COLOR
    Controls["Output Color"].String = DEFAULT_OUTPUT_COLOR
    updateRouteDisplay()
    setStatus("Button colors: cyan inputs, green outputs.")
  end

  Controls["Clear Selection"].EventHandler = function()
    selectInput(0)
    setStatus("Selection cleared.")
  end

  Controls["Refresh Status"].EventHandler = function()
    refreshRoutes()
    setStatus("Refreshing routing status ...")
  end


  Controls["Beep"].EventHandler = function(ctrl)
    sendCmd(ctrl.Boolean and "BeepON." or "BeepOFF.")
  end

  Controls["Connect"].EventHandler = function()
    connect()
  end

  -- Re-poll routing every 60 seconds so the panel stays true.
  refreshTimer.EventHandler = function()
    if sock.IsConnected then refreshRoutes() end
  end
  refreshTimer:Start(60)

  -- ---- Startup ----
  -- Version/size first, so the Log proves which build is running.
  Controls["Plugin Version"].String =
    "Wolfpack Modular Matrix v" .. PLUGIN_VERSION ..
    " — " .. N_IN .. "x" .. N_OUT ..
    (N_PRESETS > 0 and (", " .. N_PRESETS .. " presets") or ", no presets")
  logMsg("Wolfpack Modular Matrix v" .. PLUGIN_VERSION ..
         " — " .. N_IN .. " inputs x " .. N_OUT .. " outputs, " ..
         N_PRESETS .. " presets")
  if (Controls["IP Address"].String or "") == "" then
    Controls["IP Address"].String = DEFAULT_IP
  end
  if (Controls["Port"].String or "") == "" then
    Controls["Port"].String = tostring(DEFAULT_PORT)
  end
  if (Controls["Input Color"].String or "") == "" then
    Controls["Input Color"].String = DEFAULT_INPUT_COLOR
  end
  if (Controls["Output Color"].String or "") == "" then
    Controls["Output Color"].String = DEFAULT_OUTPUT_COLOR
  end
  if (Controls["Off Color"].String or "") == "" then
    Controls["Off Color"].String = DEFAULT_OFF_COLOR
  end
  if N_PRESETS > 0 then
    Controls["Preset Status"].String =
      "Tap a preset to recall it. Save Mode + two taps saves."
  end
  updateRouteDisplay()
  connect()

end
