--[[
 * ReaScript Name: Starting Blocks
 * Description:    A catalogue of the smallest useful pieces of music - chords,
 *                 arpeggios, runs, melodic steps and leaps - picked by key,
 *                 scale and scale degree, and put into the project as MIDI.
 *
 * About:          Pick a key. Pick a degree of it. Pick a block. Then insert it
 *                 at the edit cursor, write it out as a .mid, or audition it.
 *
 *                 Needs ReaImGui, from the ReaTeam Extensions repository.
 * Author:         Kallum Shah
 * Links:          https://github.com/KallumS/Starting-Blocks
 * Version:        2.10
 * Provides:
 *   sb_window.lua
 *   sb_engine.lua
 *   sb_midi.lua
 *   sb_place.lua
 *   sb_look.lua
--]]

-- The window is sb_window.lua's, and Starting Blocks Notation's too. What is
-- here is what makes this app this one: its name and its piano roll.

local HERE = ({ reaper.get_action_context() })[2]:match("^(.*[/\\])")

------------------------------------------------------------------------------
-- The preview roll
------------------------------------------------------------------------------

local function roll(w)
  local ImGui, Place, st, ui, px = w.ImGui, w.Place, w.st, w.ui, w.px

  -- The roll is drawn rather than composed of widgets. The dark end of the same
  -- cool ramp, with the notes in the accent.
  local NOTE_COL    = w.SELECTED
  local ROLL_BG     = 0x111419FF
  -- The bar lines say where each bar starts, so they are 3:1 on the roll (the
  -- ramp's #3A404A was 1.8:1); the beat lines between them stay a faint guide.
  local ROLL_BAR    = 0x6D7581FF
  local ROLL_BEAT   = 0x1E2228FF
  local PLAYHEAD    = 0xF2F4F7FF

  local function pianoRoll(block, width, height, playhead)
    local dl = ImGui.GetWindowDrawList(w.ctx)
    local x, y = ImGui.GetCursorScreenPos(w.ctx)
    ImGui.InvisibleButton(w.ctx, "##roll", width, height)

    ImGui.DrawList_AddRectFilled(dl, x, y, x + width, y + height, ROLL_BG, px(3))
    if not block or #block.notes == 0 then return end

    local beats = math.max(block.beats, 1e-9)
    local bar   = math.max(st.barBeats, 1)
    local b = 0
    while b <= beats + 1e-9 do
      local gx = x + width * (b / beats)
      ImGui.DrawList_AddLine(dl, gx, y, gx, y + height,
                             (b % bar < 1e-9) and ROLL_BAR or ROLL_BEAT, math.max(1, px(1)))
      b = b + 1
    end

    local lo, hi = 200, -1
    for _, n in ipairs(block.notes) do
      lo, hi = math.min(lo, n.pitch), math.max(hi, n.pitch)
    end
    -- A repeated single note would fill the whole box, so always show at least
    -- an octave of context around it.
    if hi - lo < 11 then
      lo = math.max(0, math.floor((lo + hi) / 2) - 6)
      hi = lo + 12
    end
    local rowh = height / (hi - lo + 1)

    for _, n in ipairs(block.notes) do
      local nx = x + width * (n.start / beats)
      local nw = math.max(px(2), width * (n.len / beats) - 1)
      local ny = y + height - (n.pitch - lo + 1) * rowh
      ImGui.DrawList_AddRectFilled(dl, nx, ny, nx + nw,
                                   ny + math.max(px(2), rowh - 1), NOTE_COL, px(1))
    end

    if playhead then
      local hx = x + width * math.min(1, playhead)
      ImGui.DrawList_AddLine(dl, hx, y, hx, y + height, PLAYHEAD, px(2))
    end
  end

  return {
    draw = function(block, width)
      pianoRoll(block, math.max(px(120), width), px(92),
                Place.previewRunning() and ui.playhead or nil)
    end,
  }
end

dofile(HERE .. "sb_window.lua")({
  title       = "Starting Blocks",
  section     = "StartingBlocks",
  textSizeKey = "view",
  preview     = roll,
})
