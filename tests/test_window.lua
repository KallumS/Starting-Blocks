--[[ What an app hands sb_window.lua, and what it is lent (0013).

     Starting Blocks uses only part of it: it has no switches, no controls of
     its own and nothing to do at the start. Notation uses all of it. So this
     stands up a third app, with everything, and checks each part is called
     when it should be. test_ui.lua checks the window itself.

       lua5.4 tests/test_window.lua
]]

local HERE = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
local SRC  = HERE .. "/../reascripts/"

local failures, checks = 0, 0
local function ok(cond, what)
  checks = checks + 1
  if not cond then failures = failures + 1; io.write("FAIL  ", what, "\n") end
end
local function eq(got, want, what)
  ok(got == want, what .. "\n        got  " .. tostring(got) .. "\n        want " .. tostring(want))
end

-- Just enough ReaImGui for a frame to run. test_ui.lua's is the strict one.
local log, click = {}, nil
local answers = {
  CreateContext = function() return "ctx" end,
  CreateFont = function(_, size) return "font" .. size end,
  Begin = function() return true, true end,
  CalcTextSize = function(_, s) return #s * 7, 13 end,
  GetContentRegionAvail = function() return 640, 400 end,
  GetKeyMods = function() return 0 end,
  SliderInt = function(_, _, v) return false, v end,
  Checkbox = function(_, _, v) return false, v end,
  TextWrapped = function(_, s) log[#log + 1] = "text " .. s end,
  SameLine = function() log[#log + 1] = "beside" end,
  Button = function(_, label) log[#log + 1] = "button " .. label; return label == click end,
}
local ids, nextId = {}, 0
local ImGui = setmetatable({}, { __index = function(_, k)
  if answers[k] then return answers[k] end
  if k:match("^%u%a*_") and not k:match("^DrawList_") then
    if not ids[k] then nextId = nextId + 1; ids[k] = nextId end
    return ids[k]
  end
  return function() return false end
end })

local ext, deferred, atexit, num = {}, nil, nil, 4
reaper = setmetatable({
  ImGui_GetBuiltinPath = function() return "IMGUI" end,
  get_action_context = function() return true, SRC .. "An App.lua", 0, 1 end,
  GetExtState = function(s, k) return ext[s .. ":" .. k] or (k == "look" and "fades=0" or "") end,   -- fades are test_look's
  SetExtState = function(s, k, v) ext[s .. ":" .. k] = v end,
  GetOS = function() return "macOS-arm64" end,
  time_precise = function() return 1 end,
  GetCursorPosition = function() return 0 end,
  TimeMap_GetTimeSigAtTime = function() return num, 4, 120 end,
  Master_GetTempo = function() return 120 end,
  defer = function(f) deferred = f end,
  atexit = function(f) atexit = f end,
}, { __index = function() return function() end end })
local realDofile = dofile
function dofile(p)
  if p == "IMGUI/imgui.lua" then return function() return ImGui end end
  return realDofile(p)
end

local w                 -- what the window lent
local function open(textSizeKey, bare)
  log, click = {}, nil
  dofile(SRC .. "sb_window.lua")({
    title = "An App", section = "AnApp", textSizeKey = textSizeKey,
    preview = function(lent)
      w = lent
      local function said(s) return function() log[#log + 1] = s end end
      local draw = function(block, width)
        log[#log + 1] = "draw"
        w.drawn = { block = block, width = width }
      end
      if bare then return { draw = draw } end
      return {
        flags    = { "light", "wide" },
        start    = function() log[#log + 1] = "start " .. tostring(w.ctx) end,
        rebuilt  = function() log[#log + 1] = "rebuilt " .. tostring(w.ui.block ~= nil) end,
        draw     = draw,
        controls = said("controls"),
      }
    end,
  })
end
local function frame() local f = deferred; deferred = nil; f() end
local function where(what)
  for i, s in ipairs(log) do if s == what then return i end end
end
local function times(what)
  local n = 0
  for _, s in ipairs(log) do if s == what then n = n + 1 end end
  return n
end

-- Started once, with the window made; told of a new block, once it is there.
open()
eq(times("start ctx"), 1, "start is called once, when there is a window to make things for")
frame()
eq(times("rebuilt true"), 1, "rebuilt is called when the first block is made, with the block there")
frame()
eq(times("rebuilt true"), 1, "and not again while nothing changes")
num = 3; frame(); num = 4
eq(times("rebuilt true"), 2, "but again when the time signature does")
eq(times("start ctx"), 1, "and start is still called only once")

-- Drawn every frame, given the block and the room; its controls follow the count.
frame()
log = {}; frame()
eq(times("draw"), 1, "the preview is drawn once a frame")
ok(w.drawn.block and w.drawn.block == w.ui.block, "with the block on screen")
eq(w.drawn.width, 640, "and all the width there is")
local count
for i, s in ipairs(log) do if s:match("^text %d+ notes") then count = i end end
ok(count and where("draw") < count and count < where("controls"),
   "the note count comes after the preview, and the app's controls after that")
for _, k in ipairs({ "HERE", "ImGui", "E", "Place", "st", "ui", "SELECTED",
                     "shade", "px", "pick", "tip", "flowNext", "ctx" }) do
  ok(w[k] ~= nil, k .. " is lent to the app")
end

-- Switches: off to begin with, saved from `ui`, and back again.
eq(w.ui.light, false, "a switch starts off")
w.ui.light = true
atexit()
local saved = ext["AnApp:state"]
ok(saved:find(";light=1;wide=0;textSize=1$"),
   "switches and text size are saved after the music, in the order they are named: " .. saved)
eq(ext["AnApp:view"], nil, "and the text size has no key of its own")
open(); eq(w.ui.light, true, "a switch comes back on")
eq(w.ui.wide, false, "and the other one off")
ext["AnApp:state"] = "light=yes;textSize=3"
open(); eq(w.ui.light, false, "anything but what was written reads as off")
eq(w.ui.textSize, 3, "the text size is read from with the music")

-- An app that keeps its text size apart.
ext = { ["AnApp:state"] = "root=2;textSize=4", ["AnApp:mine"] = "textSize=2" }
open("mine", true)
eq(w.ui.textSize, 2, "with a key of its own, the text size is read from there and nowhere else")
frame()
eq(times("draw"), 1, "an app that only draws needs nothing more")
w.ui.textSize = 3
atexit()
eq(ext["AnApp:mine"], "textSize=3", "and is saved there")
ok(not ext["AnApp:state"]:find("textSize"), "and not with the music")

io.write(("%d checks, %d failures\n"):format(checks, failures))
os.exit(failures == 0 and 0 or 1)
