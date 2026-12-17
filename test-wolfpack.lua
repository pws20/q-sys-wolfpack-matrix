-- Mocked Q-SYS tests for Wolfpack-Matrix.lua (size, colors, presets, v1.3.1).
-- Run: lua5.4 test-wolfpack.lua   (from this folder)
local PLUGIN = "Wolfpack-Matrix.lua"
local failures = 0
local function check(cond, msg)
  if cond then print("ok   - " .. msg)
  else failures = failures + 1; print("FAIL - " .. msg) end
end

local function loadPlugin(nIn, nOut, preset, nPresets, http)
  local env = setmetatable({}, { __index = _G })
  local props = {
    Inputs = { Value = nIn }, Outputs = { Value = nOut },
    Presets = { Value = nPresets or 24 },
    page_index = { Value = 1 },
  }
  env.Properties = props
  -- Design-time pass first (no Controls yet), like Designer.
  assert(loadfile(PLUGIN, "t", env))()
  local ctrls = env.GetControls(props)
  local controls = {}
  for _, c in ipairs(ctrls) do
    controls[c.Name] = { String = "", Boolean = false, Value = 0, Legend = "" }
  end
  if preset then for k, v in pairs(preset) do controls[k].String = v end end
  env.Controls = controls

  local sock = { IsConnected = false, BufferLength = 0, written = {}, connectedTo = nil }
  function sock:Connect(ip, port) self.connectedTo = ip .. ":" .. port end
  function sock:Disconnect() self.IsConnected = false end
  function sock:Write(s) table.insert(self.written, s) end
  function sock:Read(_) local d = self.rx or ""; self.rx = ""; self.BufferLength = 0; return d end
  env.TcpSocket = {
    New = function() return sock end,
    Events = { Connected = "Connected", Reconnect = "Reconnect", Data = "Data",
               Closed = "Closed", Error = "Error", Timeout = "Timeout" },
  }
  local timers = {}
  env.Timer = {
    New = function()
      local t = {}
      function t:Start(_) end
      function t:Stop() end
      return t
    end,
    CallAfter = function(fn, _) table.insert(timers, fn) end,
  }
  -- Mock HttpClient: queued download responses, one upload response.
  local httpLog = { downloads = {}, uploads = {} }
  local dlQueue = {}
  if http and http.downloads then
    for _, r in ipairs(http.downloads) do table.insert(dlQueue, r) end
  end
  env.HttpClient = {
    Download = function(req)
      table.insert(httpLog.downloads, req)
      local r = table.remove(dlQueue, 1) or { code = 0, data = nil }
      req.EventHandler(nil, r.code, r.data, r.err, r.headers)
    end,
    Upload = function(req)
      table.insert(httpLog.uploads, req)
      local r = (http and http.upload) or { code = 200 }
      req.EventHandler(nil, r.code, r.data, r.err, r.headers)
    end,
  }
  -- Runtime pass.
  assert(loadfile(PLUGIN, "t", env))()
  local function runTimers()
    while #timers > 0 do table.remove(timers, 1)() end
  end
  local function feed(data)
    sock.rx = data; sock.BufferLength = #data
    sock.EventHandler(sock, "Data")
    runTimers()
  end
  return env, props, controls, sock, feed, runTimers, httpLog
end

-- ---------- Design time: sizes, controls, layout ----------
for _, size in ipairs({ {9,9}, {16,16}, {18,18}, {36,36}, {8,16}, {16,8}, {1,1} }) do
  local nIn, nOut = size[1], size[2]
  local env = setmetatable({}, { __index = _G })
  assert(loadfile(PLUGIN, "t", env))()
  local props = { Inputs = { Value = nIn }, Outputs = { Value = nOut },
                  Presets = { Value = 24 }, page_index = { Value = 1 } }
  local names = {}
  for _, c in ipairs(env.GetControls(props)) do names[c.Name] = true end
  check(names["Input " .. nIn] and not names["Input " .. (nIn + 1)],
        nIn .. "x" .. nOut .. ": input controls stop at " .. nIn)
  check(names["Output " .. nOut] and not names["Output " .. (nOut + 1)],
        nIn .. "x" .. nOut .. ": output controls stop at " .. nOut)
  check(names["Input Name " .. nIn] and names["Output Name " .. nOut],
        nIn .. "x" .. nOut .. ": name controls present")
  check(names["Preset 24"] and not names["Preset 25"] and names["Preset Save Mode"],
        nIn .. "x" .. nOut .. ": 24 preset controls by default")
  check(names["Input Color"] and names["Output Color"] and names["Off Color"]
        and names["Colors All Blue"] and names["Input Color Blue"]
        and names["Output Color Purple"],
        nIn .. "x" .. nOut .. ": color setting controls present")
  check(env.GetPrettyName(props) == "Wolfpack Modular Matrix " .. nIn .. "x" .. nOut,
        nIn .. "x" .. nOut .. ": pretty name")

  for page = 1, #env.GetPages(props) do
    props.page_index.Value = page
    local layout = env.GetControlLayout(props)
    local inBounds, known = true, true
    for name, item in pairs(layout) do
      if not names[name] then known = false end
      local x, y = item.Position[1], item.Position[2]
      local w, h = item.Size[1], item.Size[2]
      if x < 0 or y < 0 or x + w > 1000 or y + h > 500 then inBounds = false end
    end
    check(known, nIn .. "x" .. nOut .. " page " .. page .. ": layout controls all exist")
    check(inBounds, nIn .. "x" .. nOut .. " page " .. page .. ": layout in bounds")
  end

  -- Switch-page buttons must not overlap.
  props.page_index.Value = 1
  local layout = env.GetControlLayout(props)
  local function overlaps(prefix, count)
    for a = 1, count do for b = a + 1, count do
      local A, B = layout[prefix .. a], layout[prefix .. b]
      if A.Position[1] < B.Position[1] + B.Size[1]
         and B.Position[1] < A.Position[1] + A.Size[1]
         and A.Position[2] < B.Position[2] + B.Size[2]
         and B.Position[2] < A.Position[2] + A.Size[2] then return true end
    end end
    return false
  end
  check(not overlaps("Input ", nIn), nIn .. "x" .. nOut .. ": input buttons do not overlap")
  check(not overlaps("Output ", nOut), nIn .. "x" .. nOut .. ": output buttons do not overlap")
end

-- Property defaults + clamping
do
  local env = setmetatable({}, { __index = _G })
  assert(loadfile(PLUGIN, "t", env))()
  local p = env.GetProperties()
  check(p[1].Name == "Inputs" and p[1].Value == 18 and p[1].Min == 1 and p[1].Max == 36,
        "Inputs property defaults 18, range 1-36")
  check(p[2].Name == "Outputs" and p[2].Value == 18,
        "Outputs property defaults 18")
  check(p[3].Name == "Presets" and p[3].Value == 24 and p[3].Min == 0 and p[3].Max == 40,
        "Presets property defaults 24, range 0-40")
  check(env.PluginInfo.Version == "1.3.1", "version is 1.3.1")
  local props = { Inputs = { Value = 0 }, Outputs = { Value = 99 },
                  page_index = { Value = 1 } }
  check(env.GetPrettyName(props) == "Wolfpack Modular Matrix 1x36",
        "out-of-range sizes clamp to 1x36")
end

-- ---------- Runtime: 9x9, names, saved IP preserved ----------
do
  local _, _, controls, sock, feed = loadPlugin(9, 9, {
    ["IP Address"] = "10.0.0.9",
    ["Input Name 3"] = "Stage", ["Output Name 2"] = "Lobby",
  })
  check(sock.connectedTo == "10.0.0.9:5000", "9x9: saved IP preserved, port defaults 5000")
  check(controls["Plugin Version"].String:find("v1.3.1 — 9x9, 24 presets", 1, true) ~= nil,
        "9x9: version/size readout")
  check(controls["Input 3"].Legend == "Stage", "9x9: input legend uses name field")
  check(controls["Input 4"].Legend == "Input 4", "9x9: blank name falls back to generic")

  sock.IsConnected = true
  sock.EventHandler(sock, "Connected")
  check(sock.written[#sock.written] == "1?.", "9x9: poll starts at 1?.")
  feed("3->2.")
  check(controls["Route Status"].String:find("Stage (3) → Lobby", 1, true) ~= nil,
        "9x9: parsed route shows names")
  check(controls["Routing"].String:find("Lobby (2)  ←  Stage (3)", 1, true) ~= nil,
        "9x9: routing table shows names")

  controls["Input 3"].EventHandler(controls["Input 3"])
  controls["Output 9"].EventHandler(controls["Output 9"])
  check(sock.written[#sock.written] == "3X9.", "9x9: tap route sends 3X9.")
  controls["Route to All"].EventHandler()
  check(sock.written[#sock.written] == "3All.", "9x9: route to all sends 3All.")

  feed("3x.")
  check(controls["Routing"].String:find("Lobby (2)  ←  —", 1, true) ~= nil,
        "9x9: empty reply 3x. clears that input's routes")
  check(controls["Log"].String:find("Unparsed reply: 3x.", 1, true) == nil,
        "9x9: empty reply is parsed, not logged unparsed")
  feed("3->2.")
  controls["Output Name 9"].String = "Patio"
  controls["Output Name 9"].EventHandler()
  check(controls["Output 9"].Legend == "Patio", "9x9: rename updates legend live")

  -- Colors: defaults cyan/green/grey, then all-blue, then a typo.
  check(controls["Input Color"].String == "#00AEEF"
        and controls["Output Color"].String == "#00B050"
        and controls["Off Color"].String == "#6E6E6E",
        "colors: Setup defaults filled at startup")
  check(controls["Input 3"].Color == "#00AEEF", "colors: selected input lit cyan")
  check(controls["Output 2"].Color == "#00B050", "colors: routed output lit green")
  check(controls["Input 4"].Color == "#6E6E6E", "colors: unselected input grey")
  controls["Output Color"].String = "#00AEEF"
  controls["Output Color"].EventHandler()
  check(controls["Output 2"].Color == "#00AEEF", "colors: output set all-blue live")
  controls["Output Color"].String = "not a color!!"
  controls["Output Color"].EventHandler()
  check(controls["Output 2"].Color == "#00B050", "colors: invalid value falls back to default")
  controls["Output Color"].String = "Blue"
  controls["Output Color"].EventHandler()
  check(controls["Output 2"].Color == "Blue", "colors: color name accepted")

  -- Presets: recall, save needs Save Mode + two taps, manual route clears.
  controls["Preset 2"].EventHandler()
  check(sock.written[#sock.written] == "Recall2.", "presets: tap recalls Recall2.")
  check(controls["Preset 2"].Boolean == true, "presets: recalled preset lights")
  local before = #sock.written
  controls["Preset Save Mode"].EventHandler()
  controls["Preset 5"].EventHandler()
  check(#sock.written == before, "presets: first save tap only arms, sends nothing")
  check(controls["Preset Status"].String:find("again to overwrite", 1, true) ~= nil,
        "presets: overwrite warning shown")
  controls["Preset 5"].EventHandler()
  check(sock.written[#sock.written] == "Save5.", "presets: second tap saves Save5.")
  check(controls["Preset Save Mode"].Boolean == false, "presets: save mode exits after save")
  controls["Input 4"].EventHandler(controls["Input 4"])
  controls["Output 1"].EventHandler(controls["Output 1"])
  check(controls["Preset 5"].Boolean == false,
        "presets: manual routing clears active preset light")
end

-- ---------- Runtime: factory IP default + asymmetric 1:1 ----------
do
  local _, _, controls, sock = loadPlugin(8, 16)
  check(sock.connectedTo == "192.168.0.80:5000", "8x16: blank IP defaults to factory LAN1")
  sock.IsConnected = true
  controls["One to One"].EventHandler()
  check(sock.written[#sock.written] == "All1.", "8x16: 1:1 sends All1.")
  check(controls["Routing"].String:find("Output 8 (8)  ←  Input 8 (8)", 1, true) ~= nil,
        "8x16: output 8 routed from input 8")
  check(controls["Routing"].String:find("Output 16 (16)  ←  —", 1, true) ~= nil,
        "8x16: output 16 has no 1:1 source, no crash")
end

-- ---------- Runtime: 36x36 poll range ----------
do
  local _, _, controls, sock, feed = loadPlugin(36, 36)
  sock.IsConnected = true
  sock.EventHandler(sock, "Connected")
  for i = 1, 36 do feed(i .. "->" .. i .. ".") end
  check(controls["Routing"].String:find("Output 36 (36)  ←  Input 36 (36)", 1, true) ~= nil,
        "36x36: polls and parses all 36 inputs")
end

-- ---------- Presets property: 0 removes, 40 fits ----------
do
  local env, props, controls = loadPlugin(18, 18, nil, 0)
  check(controls["Preset 1"] == nil and controls["Preset Save Mode"] == nil,
        "presets=0: no preset controls")
  check(#env.GetPages(props) == 4, "presets=0: no Presets page")
  check(controls["Plugin Version"].String:find("no presets", 1, true) ~= nil,
        "presets=0: version readout says so")
  props.Presets.Value = 99
  local names = {}
  for _, c in ipairs(env.GetControls(props)) do names[c.Name] = true end
  check(names["Preset 40"] and not names["Preset 41"], "presets clamp to 40")
  props.page_index.Value = 2
  local layout, inBounds = env.GetControlLayout(props), true
  for p = 1, 40 do
    local item = layout["Preset " .. p]
    if not item or item.Position[2] + item.Size[2] > 500 then inBounds = false end
  end
  check(inBounds, "40 presets: grid fits the page")
end

-- ---------- Color swatches ----------
do
  local _, _, controls, sock = loadPlugin(9, 9)
  sock.IsConnected = true
  sock.EventHandler(sock, "Connected")
  controls["Input 1"].EventHandler(controls["Input 1"])
  controls["Input Color Red"].EventHandler()
  check(controls["Input Color"].String == "#C00000"
        and controls["Input 1"].Color == "#C00000",
        "swatches: tap sets input lit color")
  controls["Colors All Blue"].EventHandler()
  check(controls["Input Color"].String == "#00AEEF"
        and controls["Output Color"].String == "#00AEEF",
        "swatches: All Blue sets input and output blue")
  controls["Colors Cyan Green"].EventHandler()
  check(controls["Output Color"].String == "#00B050",
        "swatches: Cyan + Green restores green outputs")
end

print(failures == 0 and "\nALL TESTS PASSED" or ("\n" .. failures .. " FAILURES"))
os.exit(failures == 0 and 0 or 1)
