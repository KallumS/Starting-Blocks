--[[ Runs the whole script, headlessly.

     ReaImGui only exists inside REAPER, so this stands a mock in its place and
     drives the real "Starting Blocks.lua" through every panel, clicking every
     control in turn. It cannot tell you the window looks right. It can tell
     you that nothing in it raises, that no call reaches a ReaImGui function
     that does not exist, that every PushID and PushStyleColor is matched by
     its pop, and that every control it clicks leaves the state somewhere the
     engine can still generate from.

       lua5.4 tests/test_ui.lua
       python3 tools/run_lua.py tests/test_ui.lua
]]

local HERE   = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
local SCRIPT = HERE .. "/../reascripts/Starting Blocks.lua"

local failures, checks = 0, 0
local function ok(cond, what)
  checks = checks + 1
  if not cond then failures = failures + 1; io.write("FAIL  ", what, "\n") end
end
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    failures = failures + 1
    io.write("FAIL  ", what, "\n        got  ", tostring(got),
             "\n        want ", tostring(want), "\n")
  end
end

------------------------------------------------------------------------------
-- A ReaImGui that records instead of drawing
--
-- Unknown keys raise rather than returning nil, so a call to a function that
-- ReaImGui does not have is a failure here instead of a silent no-op in REAPER.
------------------------------------------------------------------------------

local imgui = {
  idDepth = 0, colDepth = 0, widthDepth = 0, varDepth = 0,
  buttons = {}, sliders = {}, checkboxes = {},
  bgAlpha = nil, windowBg = nil, windowBgPushes = 0,
  highlights = {}, hovered = {}, held = {}, buttonColourPushes = 0,
  colStack = {}, buttonInk = {},
  texts = {}, lines = {}, gaps = {},
  textColours = {}, drawColours = {},
  clickTarget = nil, clicked = nil,
  tooltips = {}, drawCalls = 0, maxIdDepth = 0,
}

local function count(name) imgui.calls[name] = (imgui.calls[name] or 0) + 1 end
imgui.calls = {}

local ImGui = {}

-- Constants ReaImGui exposes as plain values.
-- Distinct values, so the mock can tell which colour is being pushed rather
-- than only that one was.
for i, k in ipairs({ "Col_Button", "Col_ButtonHovered", "Col_ButtonActive",
                     "Col_Text", "Col_TextDisabled", "Col_WindowBg",
                     "Col_PopupBg", "Col_Border", "Col_FrameBg",
                     "Col_FrameBgHovered", "Col_FrameBgActive",
                     "Col_TitleBg", "Col_TitleBgActive", "Col_TitleBgCollapsed",
                     "Col_CheckMark", "Col_SliderGrab", "Col_SliderGrabActive",
                     "Col_Separator", "Col_ScrollbarBg", "Col_ScrollbarGrab",
                     "Col_ScrollbarGrabHovered", "Col_ScrollbarGrabActive",
                     "Cond_FirstUseEver", "Key_Escape",
                     "HoveredFlags_AnyWindow", "StyleVar_WindowRounding" }) do
  ImGui[k] = i
end

function ImGui.CreateContext(name) return { name = name } end
function ImGui.SetNextWindowSize() count("SetNextWindowSize") end
function ImGui.SetNextWindowBgAlpha(_, a)
  if type(a) ~= "number" or a < 0 or a > 1 then
    error("window background alpha is " .. tostring(a) .. ", not a 0..1 number")
  end
  imgui.bgAlpha = a
end
function ImGui.PushStyleVar(_, var, v)
  if var == nil then error("PushStyleVar with no variable") end
  if type(v) ~= "number" then error("style var value is a " .. type(v)) end
  imgui.varDepth = imgui.varDepth + 1
  imgui.windowRounding = (var == ImGui.StyleVar_WindowRounding) and v
                         or imgui.windowRounding
end
function ImGui.PopStyleVar(_, n)
  imgui.varDepth = imgui.varDepth - (n or 1)
  if imgui.varDepth < 0 then error("PopStyleVar without a push") end
end
function ImGui.Begin() count("Begin"); return true, true end
function ImGui.End() count("End") end
function ImGui.IsKeyPressed() return false end
function ImGui.SeparatorText(_, s) count("SeparatorText"); imgui.lastHeading = s end
function ImGui.Text(_, s)
  count("Text")
  if type(s) ~= "string" then error("Text got a " .. type(s)) end
  imgui.texts[#imgui.texts + 1] = s
end
function ImGui.Dummy(_, w, h)
  count("Dummy")
  imgui.gaps[#imgui.gaps + 1] = h
end
function ImGui.SameLine() count("SameLine") end
function ImGui.NewLine() count("NewLine") end
function ImGui.PushID(_, v)
  if v == nil then error("PushID with nil") end
  imgui.idDepth = imgui.idDepth + 1
  imgui.maxIdDepth = math.max(imgui.maxIdDepth, imgui.idDepth)
end
function ImGui.PopID()
  imgui.idDepth = imgui.idDepth - 1
  if imgui.idDepth < 0 then error("PopID without a PushID") end
end
-- What a style colour actually is at this moment: the last push of it that
-- has not been popped. The theme is pushed like anything else, so this is the
-- real answer and not just "was it ever pushed".
local function effective(idx)
  for i = #imgui.colStack, 1, -1 do
    if imgui.colStack[i].idx == idx then return imgui.colStack[i].col end
  end
  return nil
end

function ImGui.Button(_, label, w, h)
  if type(label) ~= "string" then error("Button label is a " .. type(label)) end
  imgui.buttons[#imgui.buttons + 1] = label
  -- Recorded per button rather than per frame: a scheme can push dark ink for
  -- the chosen button alone and leave every other one unreadable, and a frame
  -- tally cannot tell those two apart.
  imgui.buttonInk[#imgui.buttons] =
    { bg = effective(ImGui.Col_Button), text = effective(ImGui.Col_Text) }
  if imgui.clickTarget == #imgui.buttons then
    imgui.clicked = label
    return true
  end
  return false
end
function ImGui.PushStyleColor(_, idx, col)
  if type(col) ~= "number" then error("style colour is a " .. type(col)) end
  if col % 256 == 0 then
    error(("style colour %08X is fully transparent - colours are 0xRRGGBBAA")
          :format(col))
  end
  if idx == ImGui.Col_WindowBg then
    imgui.windowBg = col
    imgui.windowBgPushes = imgui.windowBgPushes + 1
  end
  if idx == ImGui.Col_Button then
    imgui.highlights[col] = true
    imgui.buttonColourPushes = imgui.buttonColourPushes + 1
  end
  if idx == ImGui.Col_ButtonHovered then imgui.hovered[col] = true end
  if idx == ImGui.Col_ButtonActive  then imgui.held[col] = true end
  if idx == ImGui.Col_Text          then imgui.textColours[col] = true end
  imgui.colStack[#imgui.colStack + 1] = { idx = idx, col = col }
  imgui.colDepth = imgui.colDepth + 1
end
function ImGui.PopStyleColor(_, n)
  for _ = 1, (n or 1) do imgui.colStack[#imgui.colStack] = nil end
  imgui.colDepth = imgui.colDepth - (n or 1)
  if imgui.colDepth < 0 then error("PopStyleColor without a push") end
end
function ImGui.IsItemHovered() return true end        -- so every tooltip is built
function ImGui.SetTooltip(_, s)
  if type(s) ~= "string" then error("tooltip is a " .. type(s)) end
  imgui.tooltips[#imgui.tooltips + 1] = s
end
function ImGui.PushItemWidth() imgui.widthDepth = imgui.widthDepth + 1 end
function ImGui.PopItemWidth()
  imgui.widthDepth = imgui.widthDepth - 1
  if imgui.widthDepth < 0 then error("PopItemWidth without a push") end
end
function ImGui.SliderInt(_, label, v, lo, hi)
  if type(v) ~= "number" then error("SliderInt " .. tostring(label) .. " got a " .. type(v)) end
  -- A slider handed a value outside its own range is a bug either way round:
  -- either the range is wrong or the state has drifted past it.
  if v < lo or v > hi then
    error(("SliderInt %s: value %s is outside its range %s..%s"):format(label, v, lo, hi))
  end
  imgui.sliders[#imgui.sliders + 1] = label
  if imgui.sliderMode == "max" then return true, hi end
  if imgui.sliderMode == "min" then return true, lo end
  return false, v
end
function ImGui.Checkbox(_, label, v)
  imgui.checkboxes[#imgui.checkboxes + 1] = label
  if imgui.toggleBoxes then return true, not v end
  return false, v
end
function ImGui.GetWindowDrawList() return {} end
function ImGui.GetCursorScreenPos() return 0, 0 end
function ImGui.InvisibleButton() return false end
function ImGui.DrawList_AddRectFilled(_, x1, y1, x2, y2, col)
  imgui.drawCalls = imgui.drawCalls + 1
  if type(col) ~= "number" then error("rect colour is a " .. type(col)) end
  if x2 < x1 or y2 < y1 then error("rect is inside out") end
  imgui.drawColours[col] = true
end
function ImGui.DrawList_AddLine(_, x1, y1, x2, y2, col)
  imgui.drawCalls = imgui.drawCalls + 1
  if type(col) ~= "number" then error("line colour is a " .. type(col)) end
  for _, v in ipairs({ x1, y1, x2, y2 }) do
    if type(v) ~= "number" then error("line coordinate is a " .. type(v)) end
  end
  imgui.lines[col] = (imgui.lines[col] or 0) + 1
end
function ImGui.GetContentRegionAvail() return 960, 400 end
function ImGui.IsMouseClicked() return imgui.mouseClicked == true end
function ImGui.IsWindowHovered() return imgui.windowHovered ~= false end

------------------------------------------------------------------------------
-- What the final HIG sweep added (16 October 2026), and a ruler
--
-- The ruler lays the window out as ImGui does, a line at a time: an item after
-- SameLine goes beside the one before, anything else starts a new line. So a
-- row that would run past the edge of a narrow window - and be cut off there,
-- out of reach - shows up as a line wider than the room it had.
------------------------------------------------------------------------------

for i, k in ipairs({ "Col_MenuBarBg", "Col_Header", "Col_HeaderHovered",
                     "Col_HeaderActive", "Col_ResizeGrip", "Col_ResizeGripHovered",
                     "Col_ResizeGripActive", "StyleVar_FrameBorderSize",
                     "PopupFlags_AnyPopup" }) do
  ImGui[k] = 9000 + i
end

imgui.avail = 960
imgui.vars, imgui.itemWidths = {}, {}
imgui.edges, imgui.tipFor = {}, {}
local function newRuler()
  imgui.ruler = { x = 0, same = false, gap = 12, widest = 0, what = nil }
end
newRuler()

-- The value of a style variable now: the last push of it still standing.
local function styleVar(idx, which)
  for i = #imgui.vars, 1, -1 do
    if imgui.vars[i].var == idx then return imgui.vars[i][which or 1] end
  end
end
local function textW(s)
  return (ImGui.CalcTextSize(nil, (tostring(s):gsub("##.*$", ""))))
end
local function place(w, what)
  local R = imgui.ruler
  if R.inTip then return end
  if R.same then R.x = R.x + R.gap + w else R.x = w end
  R.same = false
  if R.x > R.widest then R.widest, R.what = R.x, what end
end

local function before(name, fn)
  local orig = ImGui[name]
  ImGui[name] = function(...)
    local skip = fn(...)
    if skip then return table.unpack(skip) end
    if orig then return orig(...) end
  end
end

before("SetNextWindowSize", function()
  newRuler()
  imgui.vars, imgui.itemWidths = {}, {}
end)
before("PushStyleVar", function(_, var, a, b)
  imgui.vars[#imgui.vars + 1] = { var = var, a, b }
end)
before("PopStyleVar", function(_, n)
  for _ = 1, (n or 1) do imgui.vars[#imgui.vars] = nil end
end)
before("PushItemWidth", function(_, w) imgui.itemWidths[#imgui.itemWidths + 1] = w end)
before("PopItemWidth", function() imgui.itemWidths[#imgui.itemWidths] = nil end)
before("SameLine", function(_, _, spacing)
  imgui.ruler.same = true
  imgui.ruler.gap = (spacing and spacing > 0) and spacing
                    or styleVar(ImGui.StyleVar_ItemSpacing) or 12
end)
before("Button", function(_, label, w)
  imgui.lastItem = label
  place((w and w > 0) and w or textW(label) + 16, label)
end)
before("InvisibleButton", function(_, id, w)
  imgui.lastItem = id
  place(w, id)
end)
before("Dummy", function(_, w) place(w or 0, "a gap") end)
before("SeparatorText", function() place(0, "a heading") end)
before("Text", function(_, s)
  if imgui.ruler.inTip then
    imgui.tooltips[#imgui.tooltips + 1] = s
    imgui.tipFor[imgui.lastItem or "?"] = s
    return {}
  end
  place(textW(s), s)
end)

-- Words that wrap take what is left of the line, and never less than their
-- first word.
function ImGui.TextWrapped(ctx, s)
  if type(s) ~= "string" then error("TextWrapped got a " .. type(s)) end
  local R = imgui.ruler
  local start = R.same and (R.x + R.gap) or 0
  local first = textW(s:match("^%S*") or "")
  place(math.min(textW(s), math.max(imgui.avail - start, first)), s)
  count("Text")
  imgui.texts[#imgui.texts + 1] = s
end

-- A slider and a tick box: as wide as the control, the gap and the label, and
-- the edge each was drawn with.
local function frameEdge(label)
  imgui.edges[label] = { size = styleVar(ImGui.StyleVar_FrameBorderSize) or 0,
                         col = effective(ImGui.Col_Border) }
end
before("SliderInt", function(_, label)
  imgui.lastItem = label
  frameEdge(label)
  place((imgui.itemWidths[#imgui.itemWidths] or 0)
        + (styleVar(ImGui.StyleVar_ItemInnerSpacing) or 4) + textW(label), label)
end)
before("Checkbox", function(_, label)
  imgui.lastItem = label
  frameEdge(label)
  local size = select(2, ImGui.CalcTextSize(nil, "x"))
  place(size + 2 * (styleVar(ImGui.StyleVar_FramePadding, 2) or 0)
        + (styleVar(ImGui.StyleVar_ItemInnerSpacing) or 4) + textW(label), label)
end)

-- bool BeginTooltip(ctx); EndTooltip(ctx);
-- PushTextWrapPos(ctx, optional wrap_local_pos_x); PopTextWrapPos(ctx)
function ImGui.BeginTooltip() imgui.ruler.inTip = true; return true end
function ImGui.EndTooltip() imgui.ruler.inTip = false end
function ImGui.PushTextWrapPos(_, x)
  if imgui.ruler.inTip then imgui.tipWrap = x end
end
function ImGui.PopTextWrapPos() end

-- What is left of the line, as ImGui answers: less after SameLine.
function ImGui.GetContentRegionAvail()
  local R = imgui.ruler
  return imgui.avail - (R.same and (R.x + R.gap) or 0), 400
end
before("Begin", function(_, label) imgui.title = label end)

-- SetNextWindowSizeConstraints(ctx, size_min_w, size_min_h, size_max_w, size_max_h)
function ImGui.SetNextWindowSizeConstraints(_, a, b, c, d)
  for _, v in ipairs({ a, b, c, d }) do
    if type(v) ~= "number" then error("size constraint is a " .. type(v)) end
  end
  if a > c or b > d then error("minimum size larger than the maximum") end
  imgui.minSize = { a, b }
end

-- bool IsAnyItemFocused(ctx); bool IsPopupOpen(ctx, str_id, optional popup_flags)
function ImGui.IsAnyItemFocused() return imgui.focused == true end
function ImGui.IsPopupOpen(_, id, flags)
  if type(id) ~= "string" then error("IsPopupOpen's id is text") end
  return imgui.popupOpen == true and flags == ImGui.PopupFlags_AnyPopup
end

-- The theme as it was pushed (the first push of each colour in a frame is the
-- theme's), every line drawn with where it starts, and how tall the preview is.
before("SetNextWindowSize", function() imgui.firstPush, imgui.lineAt = {}, {} end)
before("PushStyleColor", function(_, idx, col)
  imgui.firstPush[idx] = imgui.firstPush[idx] or col
end)
before("DrawList_AddLine", function(_, x1, y1, x2, y2, col)
  imgui.lineAt[#imgui.lineAt + 1] = { x = x1, col = col }
end)
before("InvisibleButton", function(_, id, w, h) imgui.previewH = h end)

local HIG = dofile(HERE .. "/hig_mock.lua")(ImGui)
setmetatable(ImGui, { __index = function(_, k)
  error("the script called ImGui." .. tostring(k) .. ", which the mock does not have")
end })

------------------------------------------------------------------------------
-- A REAPER that records instead of doing
------------------------------------------------------------------------------

-- A folder of this run's own, so two runs at once (both repositories, or main
-- and plugin) cannot empty each other's.
local tmpdir = os.tmpname()
os.remove(tmpdir)
os.execute('mkdir -p "' .. tmpdir .. '"')

-- The script loads ReaImGui by dofile-ing a shim; give it one that hands over
-- the mock.
local shimDir = tmpdir .. "/shim"
os.execute('mkdir -p "' .. shimDir .. '"')
local shim = assert(io.open(shimDir .. "/imgui.lua", "w"))
shim:write("return function(version) return _G.__MOCK_IMGUI end\n")
shim:close()
_G.__MOCK_IMGUI = ImGui

local deferred, items, stuffed, extstate = nil, {}, {}, {}
local now = 1000.0
local tsNum, tsDen, refuseNotes = 4, 4, false

reaper = {
  ImGui_GetBuiltinPath = function() return shimDir end,
  MB = function(msg) error("the script gave up: " .. tostring(msg)) end,
  get_action_context = function()
    local abs = SCRIPT
    if not abs:match("^/") then abs = (os.getenv("PWD") or ".") .. "/" .. abs end
    return true, abs, 0, 1, 0, 0, 0
  end,
  defer = function(f) deferred = f end,
  atexit = function(f) reaper.atexitHandler = f end,
  set_action_options = function() end,
  SetToggleCommandState = function() end,
  RefreshToolbar2 = function() end,
  time_precise = function() return now end,

  GetExtState = function(s, k) return extstate[s .. ":" .. k] or (k == "look" and "fades=0" or "") end,   -- fades are test_look's
  -- string GetOS(): "Win32", "Win64", "OSX32", "OSX64", "macOS-arm64", or "Other"
  GetOS = function() return "macOS-arm64" end,
  SetExtState = function(s, k, v) extstate[s .. ":" .. k] = v end,

  Master_GetTempo = function() return 120 end,
  TimeMap_GetTimeSigAtTime = function() return tsNum, tsDen, 120 end,
  GetCursorPosition = function() return 0 end,
  TimeMap2_timeToQN = function(_, t) return t * 2 end,
  TimeMap2_QNToTime = function(_, qn) return qn / 2 end,

  GetSelectedTrack = function() return "track1" end,
  GetLastTouchedTrack = function() return nil end,

  CreateNewMIDIItemInProj = function(track, a, b)
    local item = { track = track, pos = a, fin = b, take = { notes = {} } }
    items[#items + 1] = item
    return item
  end,
  GetActiveTake = function(i) return i.take end,
  MIDI_GetPPQPosFromProjQN = function(_, qn) return qn * 960 end,
  MIDI_InsertNote = function(take, _, _, sp, ep, ch, pitch, vel)
    take.notes[#take.notes + 1] = { sp = sp, ep = ep, pitch = pitch, vel = vel }
    return not refuseNotes
  end,
  DeleteTrackMediaItem = function() items[#items] = nil; return true end,
  MIDI_Sort = function() end,
  GetSetMediaItemTakeInfo_String = function(take, k, v) if k == "P_NAME" then take.name = v end end,
  UpdateArrange = function() end,
  Undo_BeginBlock = function() end,
  Undo_EndBlock = function() end,

  GetResourcePath = function() return tmpdir end,
  RecursiveCreateDirectory = function(p) os.execute('mkdir -p "' .. p .. '"') end,
  StuffMIDIMessage = function(mode, a, b, c)
    stuffed[#stuffed + 1] = { mode = mode, a = a, b = b, c = c }
  end,
}

------------------------------------------------------------------------------
-- Load it
------------------------------------------------------------------------------

local loaded, err = pcall(dofile, SCRIPT)
ok(loaded, "the script loads: " .. tostring(err))
ok(deferred ~= nil, "and defers a loop")
if not loaded or not deferred then
  io.write("cannot continue\n")
  os.exit(1)
end

local E = dofile(HERE .. "/../reascripts/sb_engine.lua")

-- One frame, optionally clicking the nth button drawn.
local function frame(clickNth)
  imgui.buttons, imgui.tooltips = {}, {}
  imgui.sliders, imgui.checkboxes = {}, {}
  imgui.clickTarget, imgui.clicked = clickNth, nil
  imgui.idDepth, imgui.colDepth, imgui.widthDepth, imgui.varDepth = 0, 0, 0, 0
  imgui.bgAlpha, imgui.windowBg, imgui.windowBgPushes = nil, nil, 0
  imgui.highlights, imgui.textColours, imgui.drawColours = {}, {}, {}
  imgui.hovered, imgui.held = {}, {}
  imgui.buttonColourPushes = 0
  imgui.colStack, imgui.buttonInk = {}, {}
  imgui.texts, imgui.lines, imgui.gaps = {}, {}, {}
  local good, e = pcall(deferred)
  if not good then return false, e end
  if imgui.idDepth ~= 0 then return false, "unbalanced PushID: " .. imgui.idDepth end
  if imgui.colDepth ~= 0 then return false, "unbalanced PushStyleColor: " .. imgui.colDepth end
  if imgui.widthDepth ~= 0 then return false, "unbalanced PushItemWidth" end
  if imgui.varDepth ~= 0 then return false, "unbalanced PushStyleVar: " .. imgui.varDepth end
  return true
end

------------------------------------------------------------------------------
-- Every panel draws
------------------------------------------------------------------------------

local good, e = frame()
ok(good, "the first frame draws: " .. tostring(e))
ok(#imgui.buttons > 0, "and puts buttons on screen")
ok(imgui.drawCalls > 0, "and draws the preview roll")

-- The window is solid rather than transparent. It is easy to lose in a later
-- edit and shows up nowhere else, so it is asserted rather than left to be
-- noticed missing.
eq(imgui.bgAlpha, 1.0, "the window background is fully opaque, not transparent")

-- The window carries a whole theme now. Two things have to hold: the theme
-- goes on once and comes off once, and a chosen button still looks different
-- from an unchosen one, or the window cannot be used.
do
  local function count(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
  end

  local ACCENT = 0xFFF200FF    -- what is switched on, and the notes
  local INK    = 0x14171CFF

  -- How light a colour is, roughly. Enough to tell "the text will be read off
  -- this" from "it will not".
  local function lum(col)
    local b = math.floor(col / 256) % 256
    local g = math.floor(col / 65536) % 256
    local r = math.floor(col / 16777216) % 256
    return (r * 299 + g * 587 + b * 114) / 1000
  end

  -- Two colours paint buttons: the theme's, and the accent a chosen one takes.
  eq(count(imgui.highlights), 2, "the theme's button colour and the chosen one")
  ok(imgui.highlights[ACCENT], "a chosen button takes the accent")
  eq(count(imgui.hovered), 2, "each with a hover shade")
  eq(count(imgui.held), 2, "and a held shade")
  for col in pairs(imgui.highlights) do
    ok(col % 256 == 255, ("button colour %08X is fully opaque"):format(col))
  end

  -- Both button colours are far lighter than the chrome, so the window's own
  -- light text would vanish on either. Every button gets dark ink instead -
  -- the unchosen ones too, which is what no earlier scheme here needed. Drop
  -- that push and the grey buttons go unreadable, so it is asserted rather
  -- than left to be noticed.
  local worst, seen = nil, 0
  for i, b in ipairs(imgui.buttonInk) do
    seen = seen + 1
    if not worst then
      if b.bg == nil or b.text == nil then
        worst = ("button %d (%s) has no colour at all"):format(i, imgui.buttons[i])
      elseif lum(b.bg) < lum(imgui.windowBg) + 60 then
        worst = ("button %d (%s) is %08X, not clear of the chrome")
                :format(i, imgui.buttons[i], b.bg)
      elseif lum(b.bg) - lum(b.text) < 100 then
        worst = ("button %d (%s): %08X text on %08X does not read")
                :format(i, imgui.buttons[i], b.text, b.bg)
      end
    end
  end
  ok(seen > 0, "buttons record the colours they were drawn in")
  ok(worst == nil, "every button is dark ink on light grey: " .. tostring(worst))
  ok(imgui.textColours[INK], "and the ink is the scheme's own")

  -- The theme is pushed once a frame and popped once. Col_WindowBg belongs to
  -- the theme alone, so seeing it exactly once is what says so.
  eq(imgui.windowBgPushes, 1, "the theme goes on once a frame")
  ok(imgui.windowBg ~= nil, "and it sets the window's own background")
  eq(imgui.bgAlpha, 1.0, "which is solid rather than transparent")

  -- The notes share the accent with a chosen button, which every earlier
  -- scheme here deliberately avoided - the note colour used to be asserted to
  -- paint no button. One yellow is what was asked for, so what keeps a note
  -- from reading as a selection is no longer its hue but its ground: the roll
  -- is drawn far darker than the chrome the buttons sit on. That is the thing
  -- worth holding, so that is what is checked.
  ok(imgui.drawColours[ACCENT], "the notes are drawn in the accent too")
  local roll
  for col in pairs(imgui.drawColours) do
    if not roll or lum(col) < lum(roll) then roll = col end
  end
  ok(roll ~= nil and lum(roll) < lum(imgui.windowBg) - 15,
     "and the roll they sit on is darker than the chrome, so they read apart")
end

-- The category buttons are the way in to each panel, so find and click them.
local function clickLabel(label)
  frame()
  for i, l in ipairs(imgui.buttons) do
    if l == label then return frame(i) end
  end
  return false, "no button labelled " .. label
end

for _, cat in ipairs(E.CATEGORIES) do
  local g, err2 = clickLabel(cat)
  ok(g, "switching to " .. cat .. ": " .. tostring(err2))
  local g2, err3 = frame()
  ok(g2, cat .. " draws: " .. tostring(err3))
  ok(#imgui.buttons > 0, cat .. " has controls")
end

------------------------------------------------------------------------------
-- Every control, clicked
--
-- For each panel in turn, click the nth button and redraw, for every n. A
-- control that indexes off the end of a table, or leaves the state somewhere
-- the engine cannot generate from, shows up here.
------------------------------------------------------------------------------

local clicks, worst = 0, nil
for _, cat in ipairs(E.CATEGORIES) do
  clickLabel(cat)
  frame()
  local n = #imgui.buttons
  for i = 1, n do
    clickLabel(cat)                       -- back to a known panel each time
    local g, err2 = frame(i)
    clicks = clicks + 1
    if not g then
      worst = ("%s: clicking button %d (%s) raised: %s")
              :format(cat, i, tostring(imgui.clicked), tostring(err2))
      break
    end
    local g2, err3 = frame()              -- and the frame after it
    if not g2 then
      worst = ("%s: the frame after clicking %s raised: %s")
              :format(cat, tostring(imgui.clicked), tostring(err3))
      break
    end
  end
  if worst then break end
end
ok(worst == nil, "every control survives being clicked: " .. tostring(worst))
ok(clicks > 200, "and there were enough of them to mean something (" .. clicks .. ")")

------------------------------------------------------------------------------
-- Every slider, driven to both ends
--
-- The click sweep never moves a slider, so on its own it leaves every numeric
-- setting at its default and never finds out what the engine does with an
-- octave range of four or a gate of five.
------------------------------------------------------------------------------

do
  -- A panel can hide a control behind another one - a held melody note has no
  -- direction or shape to offer - so driving the sliders
  -- with each panel in its default state misses those. Click each control in
  -- turn and drive the sliders from there, which reaches the conditional ones
  -- without the test needing to know which they are.
  local names, worstSlider = {}, nil
  for _, cat in ipairs(E.CATEGORIES) do
    clickLabel(cat)
    frame()
    local buttons = #imgui.buttons

    for click = 0, buttons do
      clickLabel(cat)
      if click > 0 then frame(click) end
      frame()
      for _, l in ipairs(imgui.sliders) do names[l] = true end

      for _, mode in ipairs({ "max", "min" }) do
        imgui.sliderMode = mode
        local g, err2 = frame()
        imgui.sliderMode = nil
        if not g then
          worstSlider = ("%s: sliders at their %s raised: %s")
                        :format(cat, mode, tostring(err2))
          break
        end
        local g2, err3 = frame()        -- and the frame that reads them back
        if not g2 then
          worstSlider = ("%s: the frame after the %s raised: %s")
                        :format(cat, mode, tostring(err3))
          break
        end
      end
      if worstSlider then break end
    end
    if worstSlider then break end
  end
  ok(worstSlider == nil, "every slider survives both ends: " .. tostring(worstSlider))

  local found = {}
  for l in pairs(names) do found[#found + 1] = l end
  table.sort(found)
  -- Named rather than counted, so a control that stops being reachable shows
  -- up as a missing name instead of a number that quietly went down by one.
  eq(table.concat(found, ", "),
     "Gate %##gate, Octave##oct, Octaves##octaves, Repeats##repeats",
     "every slider in the window is reached")

  imgui.toggleBoxes = true
  local g, err2 = frame()
  imgui.toggleBoxes = false
  ok(g, "toggling the checkboxes: " .. tostring(err2))
  ok(frame(), "and the frame after")
end

------------------------------------------------------------------------------
-- The Melody panel swaps one control for another
--
-- Sustain has no direction and no shape, so the panel puts the scale degree
-- where the shape was. The click sweep above walks every button and would not
-- notice if the swap stopped happening - both states draw, both balance, and
-- the sliders are the same either way. So it is asserted directly.
------------------------------------------------------------------------------

do
  -- The sweep above clicked every button, so the key is wherever it left it.
  -- Come back up on the defaults, where the degrees are the C major numerals.
  for k in pairs(extstate) do extstate[k] = nil end
  deferred = nil
  ok(pcall(dofile, SCRIPT), "the script loads fresh for the Melody check")

  local function tally(label)
    local n = 0
    for _, l in ipairs(imgui.buttons) do if l == label then n = n + 1 end end
    return n
  end

  ok(clickLabel("Melody"), "switching to Melody")
  frame()
  eq(tally("V"), 1, "a moving melody shows the degree once, up in step 2")
  eq(tally("Single"), 1, "and it has a shape to choose")
  eq(tally("Up"), 1, "and a direction to move in")

  ok(clickLabel("Sustain"), "choosing Sustain")
  frame()
  eq(tally("V"), 2, "a sustained note shows the degree again, down in the panel")
  eq(tally("Single"), 0, "and the shape is gone rather than greyed")
  eq(tally("Up"), 0, "as is the direction, which has nothing to point at")

  -- One degree shown twice, not two degrees. So click the panel's copy - the
  -- second "vi" on screen, never step 2's - and the one saved degree has to
  -- move. A second, independent degree would leave it where it was.
  local target
  frame()
  do
    local seen = 0
    for i, l in ipairs(imgui.buttons) do
      if l == "vi" then
        seen = seen + 1
        if seen == 2 then target = i break end
      end
    end
  end
  ok(target ~= nil, "the panel draws its own copy of the degree buttons")
  if target then
    ok(frame(target), "clicking the panel's copy draws")
    frame()
    reaper.atexitHandler()
    eq(extstate["StartingBlocks:state"]:match("degree=%d+"), "degree=5",
       "and it moves the one degree there is, not a second one")
  end
end

------------------------------------------------------------------------------
-- Tooltips
------------------------------------------------------------------------------

frame()
ok(#imgui.tooltips > 0, "controls carry tooltips")

------------------------------------------------------------------------------
-- The block the window is holding is one the placement layer can take
--
-- What insert, place and export actually do is tests/test_place.lua's job.
-- What matters here is that the two halves fit together.
------------------------------------------------------------------------------

local Place = dofile(HERE .. "/../reascripts/sb_place.lua")
Place.setMidi(dofile(HERE .. "/../reascripts/sb_midi.lua"))

do
  for _, cat in ipairs(E.CATEGORIES) do
    local st2 = E.newState()
    st2.cat = cat
    local block = E.generate(st2)
    items = {}
    eq(Place.insert(block), Place.OK, "a " .. cat .. " block can be inserted")
    eq(#items[1].take.notes, #block.notes, "with all of its notes")
  end
end

------------------------------------------------------------------------------
-- Settings survive the window closing
------------------------------------------------------------------------------

do
  clickLabel("Melody")
  frame()
  reaper.atexitHandler()
  local blob = extstate["StartingBlocks:state"]
  ok(blob and blob ~= "", "closing saves the settings")
  ok(blob:match("cat=Melody"), "including which block was on screen")

  -- Saving one thing and loading another is the classic way for settings to
  -- rot, so load the script again on top of what it just wrote and check it
  -- comes back up on the same block.
  deferred = nil
  local reloaded, err2 = pcall(dofile, SCRIPT)
  ok(reloaded, "the script loads again from its own saved settings: " .. tostring(err2))
  ok(deferred ~= nil, "and defers a loop")
  local g, err3 = frame()
  ok(g, "and draws: " .. tostring(err3))
  reaper.atexitHandler()
  ok(extstate["StartingBlocks:state"]:match("cat=Melody"),
     "on the block it was left on, not the default")
end

------------------------------------------------------------------------------
-- What closing and reopening must not change: the block itself
------------------------------------------------------------------------------

-- "6 notes, 3.00 beats", from under the preview.
local function blockLine()
  imgui.texts = {}
  frame()
  for _, s in ipairs(imgui.texts) do
    if s:match("^%d+ notes, ") then return s end
  end
end
local function reopen()
  reaper.atexitHandler()
  deferred = nil
  dofile(SCRIPT)
end
local function labels(want)
  frame()
  local n = 0
  for _, l in ipairs(imgui.buttons) do if l == want then n = n + 1 end end
  return n
end

do
  extstate["StartingBlocks:state"] = ""
  dofile(SCRIPT)
  tsNum, tsDen = 3, 4
  clickLabel("Arpeggio"); clickLabel("Bars")
  local before = blockLine()
  ok(before and before:match("^6 notes, 3%.00 beats"), "a one-bar arpeggio in 3/4 is six notes: " .. tostring(before))
  reopen()
  eq(blockLine(), before, "and still is when the window is opened again")

  -- Every setting the engine has is saved, bar the one the project decides.
  -- The list is written by hand, and leaving a setting out of it is silent.
  reaper.atexitHandler()
  for k in pairs(E.newState()) do
    if k ~= "barBeats" then
      ok((";" .. extstate["StartingBlocks:state"]):find(";" .. k .. "=", 1, true), k .. " is saved")
    end
  end
end

------------------------------------------------------------------------------
-- The project's time signature, changed with the window open
------------------------------------------------------------------------------

do
  tsNum, tsDen = 4, 4
  clickLabel("Chord")
  ok(blockLine():match("4%.00 beats"), "a one-bar chord in 4/4 is four beats")
  tsNum, tsDen = 3, 4
  ok(blockLine():match("3%.00 beats"), "and three as soon as the project is in 3/4")
  items = {}
  clickLabel("Insert at Cursor")
  eq((items[1].fin - items[1].pos) * 2, 3, "which is what goes into the project")
  tsNum, tsDen = 4, 4
  frame()
end

------------------------------------------------------------------------------
-- Shuffle, and only where there is something to shuffle
------------------------------------------------------------------------------

do
  clickLabel("Run"); clickLabel("Up")
  eq(labels("Shuffle"), 0, "no Shuffle on a run that goes up")
  clickLabel("Random")
  eq(labels("Shuffle"), 1, "one once it is Random")
  local seed = function()
    reaper.atexitHandler()
    return extstate["StartingBlocks:state"]:match("seed=(%d+)")
  end
  local was = seed()
  clickLabel("Shuffle"); frame()
  local is = seed()
  ok(was and is and was ~= is, "pressing it changes the order that is saved")
  reopen(); frame()
  eq(seed(), is, "and reopening keeps it")
  clickLabel("Arpeggio"); clickLabel("Random")
  eq(labels("Shuffle"), 1, "an arpeggio has it too")
  clickLabel("Up"); clickLabel("Run"); clickLabel("Up")
end

------------------------------------------------------------------------------
-- What went wrong is said on screen
------------------------------------------------------------------------------

do
  local function onScreen(words)
    imgui.texts = {}
    frame()
    for _, s in ipairs(imgui.texts) do if s:find(words, 1, true) then return true end end
    return false
  end
  ok(not onScreen("outside MIDI’s range"), "a block that fits has no warning")
  reaper.atexitHandler()
  extstate["StartingBlocks:state"] = "cat=Run;octaves=4;oct=3"
  deferred = nil; dofile(SCRIPT)
  ok(onScreen("10 notes are outside MIDI’s range"), "a run past the top of MIDI says how much is missing")

  extstate["StartingBlocks:state"] = ""
  deferred = nil; dofile(SCRIPT)
  refuseNotes = true
  clickLabel("Insert at Cursor")
  refuseNotes = false
  ok(onScreen("couldn’t be inserted"), "an insert REAPER refused says so, and does not blame the track")
end

------------------------------------------------------------------------------
-- Settings from a project that knew a different version
--
-- A saved block can name a chord, a block or an octave that this build does
-- not have - Bass and Drums among them, which this build no longer offers.
-- Every one of those is used to look something up or to fill a slider, so
-- none of them may arrive unchecked.
------------------------------------------------------------------------------

do
  local junk = {
    "root=99", "scale=99", "family=99", "chord=999", "dia=99", "rate=99",
    "rateMod=99", "runDir=99", "pattern=99", "interval=99", "melDir=9",
    "shape=99", "bassTone=99", "drumPiece=99", "drumPattern=99",
    "inv=99", "oct=99", "bassOct=-99", "octaves=99", "vel=999", "gate=999",
    "baseOct=99", "bars=99", "repeats=99", "degree=99", "cat=Sousaphone",
  }
  extstate["StartingBlocks:state"] = table.concat(junk, ";")

  deferred = nil
  local loadedJunk, err2 = pcall(dofile, SCRIPT)
  ok(loadedJunk, "settings full of nonsense still load: " .. tostring(err2))
  ok(deferred ~= nil, "and the script still runs")
  local g, err3 = frame()
  ok(g, "and draws without reaching past the end of anything: " .. tostring(err3))

  -- And every panel, since each reads different settings.
  for _, cat in ipairs(E.CATEGORIES) do
    local g2, err4 = clickLabel(cat)
    ok(g2, cat .. " survives nonsense settings: " .. tostring(err4))
  end

  -- Negative and empty are their own kind of nonsense.
  extstate["StartingBlocks:state"] = "root=-5;scale=0;degree=-3;vel=-1;repeats=0"
  deferred = nil
  ok(pcall(dofile, SCRIPT), "negative and empty settings load")
  ok(frame(), "and draw")

  extstate["StartingBlocks:state"] = "this is not settings at all"
  deferred = nil
  ok(pcall(dofile, SCRIPT), "a blob that is not settings at all loads")
  ok(frame(), "and draws")

  -- Left on Bass or Drums by an older build: the window opens on the chord,
  -- draws, and saves the chord back rather than the block that is gone.
  for _, gone in ipairs({ "Bass", "Drums" }) do
    extstate["StartingBlocks:state"] =
      "cat=" .. gone .. ";bassTone=2;bassOct=-2;drumPiece=3;drumRate=1/8;shuffle=40"
    deferred = nil
    ok(pcall(dofile, SCRIPT), "settings left on " .. gone .. " load")
    ok(frame(), "and draw")
    reaper.atexitHandler()
    local saved = extstate["StartingBlocks:state"]
    ok(saved:match("cat=Chord"), "and open on the chord instead of " .. gone)
    ok(not saved:match("drumPiece") and not saved:match("bassTone")
       and not saved:match("shuffle"),
       "and the settings only " .. gone .. " used are not written back")
  end
end

------------------------------------------------------------------------------
-- The clamps and the slider ranges have to agree
--
-- clampState decides the widest a setting may be; a slider declares the widest
-- it will show. ReaImGui refuses a value outside a slider's declared range, so
-- a setting that can legally reach 100 shown by a slider declared 0..50 is a
-- runtime error in REAPER. Loading state at both ends of every clamp and
-- drawing every panel is what finds it.
------------------------------------------------------------------------------

do
  local EXTREMES = {
    { "oct=3",      "oct=-3" },
    { "octaves=4",  "octaves=1" },
    { "gate=100",   "gate=5" },
    { "repeats=" .. E.MAX_REPEATS, "repeats=1" },
    { "bars=8",     "bars=1" },
    { "chop=" .. #E.RATES, "chop=1" },
    { "inv=3",      "inv=0" },
    { "baseOct=8",  "baseOct=0" },
  }

  for _, pair in ipairs(EXTREMES) do
    for _, setting in ipairs(pair) do
      extstate["StartingBlocks:state"] = setting
      deferred = nil
      local loadedIt = pcall(dofile, SCRIPT)
      ok(loadedIt, "loads with " .. setting)
      for _, cat in ipairs(E.CATEGORIES) do
        local g, err2 = clickLabel(cat)
        ok(g, ("%s with %s: %s"):format(cat, setting, tostring(err2)))
      end
    end
  end

  -- And all of them at once, clicking every button on the Melody panel, since
  -- a held note hides controls the other intervals show.
  extstate["StartingBlocks:state"] =
    "oct=3;octaves=4;gate=100;repeats=" .. E.MAX_REPEATS ..
    ";bars=8;chop=1;inv=3;baseOct=8;cat=Melody"
  deferred = nil
  ok(pcall(dofile, SCRIPT), "loads with every setting at an extreme")
  frame()
  local n = #imgui.buttons
  local worst
  for i = 1, n do
    local g, err2 = frame(i)
    if not g then worst = ("button %d: %s"):format(i, tostring(err2)); break end
    if not frame() then worst = "the frame after button " .. i; break end
  end
  ok(worst == nil, "every melody draws at those extremes: " .. tostring(worst))
end

------------------------------------------------------------------------------
-- The order to do things in
--
-- Three numbered steps with an arrow from each to the next. The arrows are
-- drawn out of lines rather than set as a character, so what is asserted is
-- that the lines are there - a missing arrow is silent otherwise.
------------------------------------------------------------------------------

do
  frame()
  local STEP = 0xBFC5CEFF

  local seen = {}
  for _, t in ipairs(imgui.texts) do seen[t] = true end
  for _, n in ipairs({ "1", "2", "3" }) do
    ok(seen[n], "step " .. n .. " is numbered on screen")
  end
  ok(not seen["4"], "and there is no fourth step")

  -- The arrows that used to sit between the steps are gone; the space they
  -- took is what separates them now, so the space is what is checked.
  local wide = 0
  for _, h in ipairs(imgui.gaps) do if h == 22 then wide = wide + 1 end end
  eq(wide, 3, "three step gaps, one after each numbered step")
  ok(not imgui.lines[STEP], "and nothing is drawn in them")

  -- The step numbers are deliberately neutral. STEP is pushed as a text colour
  -- nowhere but on the numbers, so this is what holds that in place.
  ok(imgui.textColours[STEP], "the step numbers are neutral, not an accent")
end

------------------------------------------------------------------------------
-- A chord offers the inversions it has and no more: a triad its 1st and 2nd,
-- a thirteenth up to its 6th. "6th" is also a chord on this panel, so a
-- thirteenth shows it twice.
------------------------------------------------------------------------------

do
  for k in pairs(extstate) do extstate[k] = nil end
  deferred = nil
  ok(pcall(dofile, SCRIPT), "the script loads fresh for the inversion check")
  local function tally(label)
    local n = 0
    for _, l in ipairs(imgui.buttons) do if l == label then n = n + 1 end end
    return n
  end

  ok(clickLabel("Chord"), "switching to Chord")
  ok(clickLabel("Triad"), "choosing a triad")
  frame()
  eq(tally("1st") + tally("2nd"), 2, "a triad offers its 1st and 2nd inversions")
  eq(tally("3rd"), 0, "and no 3rd, which it does not have")

  ok(clickLabel("7th"), "choosing a seventh")
  frame()
  eq(tally("3rd"), 1, "a seventh offers its 3rd inversion")
  eq(tally("4th"), 0, "and stops there")

  ok(clickLabel("13th"), "choosing a thirteenth")
  frame()
  eq(tally("4th") + tally("5th"), 3, "a thirteenth offers its 4th and 5th (and 5th is a chord here too)")
  eq(tally("6th"), 2, "and its 6th, beside the 6th chord")
end

local VIEW_KEY = "StartingBlocks:view"
local function VIEW_FOR(size) return "textSize=" .. size end

------------------------------------------------------------------------------
-- The final sweep of Apple's HIG Foundations (16 October 2026)
------------------------------------------------------------------------------

do
  local GROUND = 0x23272EFF
  local function chan(col)
    return math.floor(col / 16777216) % 256, math.floor(col / 65536) % 256,
           math.floor(col / 256) % 256
  end
  local function L(col)
    local function c(v) v = v / 255; return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
    local r, g, b = chan(col)
    return 0.2126 * c(r) + 0.7152 * c(g) + 0.0722 * c(b)
  end
  local function fresh(view)
    for k in pairs(extstate) do extstate[k] = nil end
    if view then extstate[VIEW_KEY] = view end
    deferred = nil
    ok(pcall(dofile, SCRIPT), "the script loads for the final sweep")
    frame()
  end

  -- Dark Mode: what sits in front is lighter, and every grey stays cool.
  fresh()
  local T = imgui.firstPush
  ok(T[ImGui.Col_PopupBg] and L(T[ImGui.Col_PopupBg]) > L(T[ImGui.Col_WindowBg]),
     "menus and tooltips are a step lighter than the window they sit in front of")
  ok(T[ImGui.Col_Border] and L(T[ImGui.Col_Border]) > L(T[ImGui.Col_PopupBg]),
     "with a rule round them lighter still")
  ok(T[ImGui.Col_HeaderHovered] and HIG.contrast(T[ImGui.Col_Text], T[ImGui.Col_HeaderHovered]) >= 7,
     "a menu item under the pointer keeps its words 7:1, not ImGui's blue")
  ok(T[ImGui.Col_MenuBarBg] ~= nil, "the menu bar wears the scheme, not ImGui's neutral grey")
  ok(HIG.contrast(T[ImGui.Col_TextDisabled], T[ImGui.Col_PopupBg]) >= 7,
     "a menu item's shortcut keys are 7:1 on the menu")
  ok(imgui.title and imgui.title:find("###", 1, true)
     and imgui.title:find(E.generate(E.newState()).name or "?", 1, true),
     "the window's title names the block on screen: " .. tostring(imgui.title))
  local warm
  for idx, col in pairs(T) do
    local r, g, b = chan(col)
    if math.max(r, g, b) - math.min(r, g, b) < 40 and not (r < g and g < b) then
      warm = warm or ("%08X"):format(col)
    end
  end
  ok(warm == nil, "every grey in the theme is blue-shifted, R < G < B: " .. tostring(warm))
  ok(HIG.contrast(T[ImGui.Col_ScrollbarGrab], T[ImGui.Col_ScrollbarBg]) >= 3,
     "the scrollbar's grab is 3:1 on its track")
  ok(HIG.contrast(T[ImGui.Col_ResizeGrip], GROUND) >= 3,
     "the corner that resizes the window is 3:1 on the ground")

  -- A slider's track and a box to tick have an edge 3:1 on the ground.
  local seen, bad = {}, nil
  local function edges()
    for label, e in pairs(imgui.edges) do
      seen[label] = true
      if not (e.size >= 1 and e.col and HIG.contrast(e.col, GROUND) >= 3) then bad = bad or label end
    end
  end
  for _, cat in ipairs(E.CATEGORIES) do clickLabel(cat); frame(); edges() end
  ok(seen["Loop"] and seen["Gate %##gate"], "sliders and the box were reached")
  ok(bad == nil, "every slider and tick box has an edge 3:1 on the ground: " .. tostring(bad))

  -- Every slider and the box say what they do; tooltips wrap at a reading width.
  local untold
  for label in pairs(seen) do
    if not imgui.tipFor[label] then untold = untold or label end
  end
  for _, cat in ipairs(E.CATEGORIES) do
    clickLabel(cat); frame()
    for label in pairs(imgui.edges) do
      if not imgui.tipFor[label] then untold = untold or label end
    end
  end
  ok(untold == nil, "every slider and tick box has a tooltip: " .. tostring(untold))
  ok(imgui.tipWrap and imgui.tipWrap >= 300 and imgui.tipWrap <= 500,
     "a tooltip wraps at a reading width, about 60 characters: " .. tostring(imgui.tipWrap))

  -- The window has a minimum size, and at it nothing runs off the edge, at
  -- 100% and at 200%: every row wraps.
  local mins = {}
  for _, size in ipairs({ 1, 4 }) do
    fresh(VIEW_FOR(size))
    ok(imgui.minSize ~= nil, "the window has a minimum size")
    if not imgui.minSize then break end
    mins[size] = imgui.minSize[1]
    imgui.avail = imgui.minSize[1] - 2 * 8 - 14    -- the window's padding and scrollbar
    local worst
    for _, cat in ipairs(E.CATEGORIES) do
      clickLabel(cat); frame()
      local n = #imgui.buttons
      for click = 0, n do
        clickLabel(cat)
        if click > 0 then frame(click) end
        frame()
        if imgui.ruler.widest > imgui.avail + 0.5 and not worst then
          worst = ("%s: %s reaches %d of %d"):format(cat, tostring(imgui.ruler.what),
                                                     math.floor(imgui.ruler.widest), imgui.avail)
        end
      end
    end
    ok(worst == nil, ("at %d%% and the narrowest window, nothing runs off the edge: %s")
                     :format(({ 100, 125, 150, 200 })[size], tostring(worst)))
    imgui.avail = 960
  end
  eq(mins[4], mins[1] and mins[1] * 2, "the minimum grows with the text")
  fresh()

  -- Escape lets go first: a control with the keyboard's ring, or a menu, takes
  -- it; only an Escape with nothing in hand closes the window.
  local function escFrame(esc, focused, popup)
    imgui.focused, imgui.popupOpen = focused, popup
    HIG.keys = esc and { [ImGui.Key_Escape] = true } or {}
    local loopFn = deferred
    deferred = nil
    local good, e = pcall(loopFn)
    HIG.keys = {}
    local kept = deferred ~= nil
    deferred = loopFn
    if not good then error(e) end
    return kept
  end
  ok(escFrame(false, true, false), "a frame with the ring on a control")
  ok(escFrame(true, false, false), "Escape then takes the ring away and the window stays")
  ok(not escFrame(true, false, false), "a second Escape, with nothing in hand, closes it")
  ok(escFrame(false, false, true), "a frame with the View menu open")
  ok(escFrame(true, false, false), "Escape then closes the menu and the window stays")
  ok(not escFrame(true, false, false), "Escape with nothing open closes the window")
  imgui.focused, imgui.popupOpen = false, false
end

------------------------------------------------------------------------------
-- The roll, after the final sweep: its bar lines carry meaning, so they are
-- 3:1 on the roll; and it grows with the text like everything else.
------------------------------------------------------------------------------

do
  for k in pairs(extstate) do extstate[k] = nil end
  deferred = nil
  dofile(SCRIPT)
  frame()
  local roll
  for col in pairs(imgui.drawColours) do
    if not roll or HIG.contrast(col, 0xFFFFFFFF) > HIG.contrast(roll, 0xFFFFFFFF) then roll = col end
  end
  local bar
  for _, l in ipairs(imgui.lineAt) do if l.x == 0 then bar = l.col end end
  ok(bar and HIG.contrast(bar, roll) >= 3,
     ("the roll's bar lines are 3:1 on the roll: %.2f"):format(bar and HIG.contrast(bar, roll) or 0))
  local h100 = imgui.previewH
  for k in pairs(extstate) do extstate[k] = nil end
  extstate["StartingBlocks:view"] = "textSize=4"
  deferred = nil
  dofile(SCRIPT)
  frame()
  eq(imgui.previewH, h100 and h100 * 2, "the roll is twice as tall at 200%")
  for k in pairs(extstate) do extstate[k] = nil end
end

------------------------------------------------------------------------------
-- Apple's Human Interface Guidelines (decision 0009)
------------------------------------------------------------------------------

do
  local function fresh()
    for k in pairs(extstate) do extstate[k] = nil end
    dofile(SCRIPT)
    frame()
  end
  local function hframe() local good, e = frame(); if not good then error(e) end end
  HIG.check({
    ok = ok, eq = eq, frame = hframe,
    loaded = fresh,
    warned = function()
      fresh()
      local keep = reaper.GetSelectedTrack
      reaper.GetSelectedTrack = function() return nil end
      clickLabel("Insert at Cursor")
      reaper.GetSelectedTrack = keep
      hframe()
      return "No track is selected."
    end,
    dismiss = function() clickLabel("Dismiss"); hframe() end,
    quit = function() reaper.atexitHandler() end,
    restart = function() dofile(SCRIPT) end,
    saved = function() return extstate["StartingBlocks:view"] end,
    setSaved = function(v) extstate["StartingBlocks:view"] = v end,
    sizeKey = "textSize",
  })
end

os.execute('rm -rf "' .. tmpdir .. '"')
io.write(("%d checks, %d failure%s\n"):format(checks, failures, failures == 1 and "" or "s"))
os.exit(failures == 0 and 0 or 1)
