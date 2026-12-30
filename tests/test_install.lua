--[[ Every file the script needs is in every list people install from.

     The lists are the script's own Provides, the README's folder and the
     newest version in index.xml. They are written by hand, and a file left out
     of one stops the script opening for whoever used it: sb_look.lua was
     missing from the README for a while.

     index.xml is pinned after a release is on main, so until its newest
     version is this script's there is nothing in it to check, and this says so.

       lua5.4 tests/test_install.lua
]]

local ROOT = ((arg and arg[0] or ""):match("^(.*)[/\\]") or ".") .. "/.."

local failures, checks = 0, 0
local function ok(cond, what)
  checks = checks + 1
  if not cond then failures = failures + 1; io.write("FAIL  ", what, "\n") end
end
local function read(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("a"); f:close()
  return (s:gsub("\r\n", "\n"))
end

local readme, index = read(ROOT .. "/README.md"), read(ROOT .. "/index.xml")
local MAIN = index:match('<source main="main" file="([^"]+)"')
local script = read(ROOT .. "/reascripts/" .. MAIN)
local version = script:match("%* Version:%s*(%S+)")

-- What it loads, and what those load.
local loaded = {}
local function follow(name)
  local s = read(ROOT .. "/reascripts/" .. name)
  ok(s, name .. " is loaded, and is in reascripts")
  for f in (s or ""):gmatch('dofile%(HERE %.%. "([^"]+)"%)') do
    if not loaded[f] then loaded[f] = true; follow(f) end
  end
end
follow(MAIN)
ok(next(loaded), "the script loads something")

local function set(names) local t = {} for _, n in ipairs(names) do t[n] = true end return t end
local function all(s, pattern) local t = {} for n in (s or ""):gmatch(pattern) do t[#t + 1] = n end return t end

local provides = set(all(script:match("%* Provides:\n(.-)%-%-%]%]"), "%*%s+(%S+)\n"))
for f in pairs(loaded) do ok(provides[f], f .. " is loaded but is not in the script's Provides") end
for f in pairs(provides) do ok(read(ROOT .. "/reascripts/" .. f), f .. " is in Provides but not in reascripts") end

local function same(list, where)
  ok(list[MAIN], MAIN .. " is missing from " .. where)
  for f in pairs(provides) do ok(list[f], f .. " is missing from " .. where) end
  for f in pairs(list) do ok(f == MAIN or provides[f], f .. " is in " .. where .. " but not in Provides") end
end
same(set(all(readme:match("```\nScripts/[^\n]*\n(.-)```"), " +([^\n]+)\n")), "the README's folder")

local newest, body
for v, b in index:gmatch('<version name="([^"]+)".->(.-)</version>') do newest, body = v, b end
local note = ""
if newest == version then
  same(set(all(body, '<source[^>]-file="([^"]+)"')), "index.xml's " .. newest)
else
  note = (" (index.xml is at %s, so %s is not pinned yet)"):format(newest, version)
end

io.write(("%d checks, %d failures%s\n"):format(checks, failures, note))
os.exit(failures == 0 and 0 or 1)
