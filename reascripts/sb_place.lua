--[[ Starting Blocks - getting a block into the project.

     Everything here talks to REAPER. It is kept apart from the UI so that
     tests/test_place.lua can run it against a mocked reaper table and check
     what it asks REAPER to do, which is the half that used to need a separate
     bridge script and a shared memory protocol to reach at all.
]]

local M = {}

M.OK, M.NO_TRACK, M.WRITE_FAILED, M.NOTHING, M.INSERT_FAILED = 0, 1, 2, 3, 4

local SEP = package.config:sub(1, 1)

function M.setMidi(midi) M.midi = midi end

------------------------------------------------------------------------------
-- What the project is doing
------------------------------------------------------------------------------

function M.tempo() return reaper.Master_GetTempo() end

-- Three return values, numerator first: there is no retval in front of them.
function M.timeSig(at)
  local num, den = reaper.TimeMap_GetTimeSigAtTime(0, at or 0)
  if not num or num <= 0 or not den or den <= 0 then return 4, 4 end
  return num, den
end

-- Where the project is looking. Whatever shows a block reads the signature from
-- here, so it is laid out and written down in the same metre it would be
-- inserted into.
function M.cursor() return reaper.GetCursorPosition() end

-- A bar, in quarter notes, so the generators lay blocks out the way the
-- project counts.
function M.barBeats()
  local num, den = M.timeSig(M.cursor())
  return num * 4 / den
end

------------------------------------------------------------------------------
-- Putting a block on a track
------------------------------------------------------------------------------

-- A selected track wins, because that is the one being pointed at.
function M.defaultTrack()
  return reaper.GetSelectedTrack(0, 0) or reaper.GetLastTouchedTrack()
end

function M.insert(block, track, time)
  if #block.notes == 0 then return M.NOTHING end
  track = track or M.defaultTrack()
  if not track then return M.NO_TRACK end
  time = time or reaper.GetCursorPosition()

  local startQN = reaper.TimeMap2_timeToQN(0, time)
  local endTime = reaper.TimeMap2_QNToTime(0, startQN + block.beats)

  reaper.Undo_BeginBlock()
  local item = reaper.CreateNewMIDIItemInProj(track, time, endTime, false)
  if not item then
    reaper.Undo_EndBlock("Starting Blocks", -1)
    return M.NO_TRACK
  end

  local take = reaper.GetActiveTake(item)
  local whole = take ~= nil
  for _, nt in ipairs(whole and block.notes or {}) do
    local sp = reaper.MIDI_GetPPQPosFromProjQN(take, startQN + nt.start)
    local ep = reaper.MIDI_GetPPQPosFromProjQN(take, startQN + nt.start + nt.len)
    whole = reaper.MIDI_InsertNote(take, false, false, sp, ep, 0, nt.pitch, nt.vel, true)
    if not whole then break end
  end
  -- Part of a block is not the block: take the item away again and say so.
  if not whole then
    reaper.DeleteTrackMediaItem(track, item)
    reaper.UpdateArrange()
    reaper.Undo_EndBlock("Starting Blocks", -1)
    return M.INSERT_FAILED
  end
  reaper.MIDI_Sort(take)
  reaper.GetSetMediaItemTakeInfo_String(take, "P_NAME", block.name, true)

  reaper.UpdateArrange()
  reaper.Undo_EndBlock("Starting Blocks: " .. block.name, -1)
  return M.OK
end

------------------------------------------------------------------------------
-- Writing one out
------------------------------------------------------------------------------

function M.binPath()
  return reaper.GetResourcePath() .. SEP .. "Starting Blocks"
end

local function exists(path)
  local f = io.open(path, "rb")
  if f then f:close(); return true end
  return false
end

-- Exporting the same block twice gives two files, not one.
function M.uniquePath(dir, base)
  local path = dir .. SEP .. base .. ".mid"
  local n = 2
  while exists(path) do
    path = dir .. SEP .. base .. " " .. n .. ".mid"
    n = n + 1
    if n > 999 then return nil end
  end
  return path
end

function M.export(block)
  if #block.notes == 0 then return M.NOTHING end
  local dir = M.binPath()
  reaper.RecursiveCreateDirectory(dir, 0)

  local path = M.uniquePath(dir, M.midi.sanitise(block.name))
  if not path then return M.WRITE_FAILED end

  local num, den = M.timeSig(reaper.GetCursorPosition())
  local f = io.open(path, "wb")
  if not f then return M.WRITE_FAILED end
  -- A full disk may only show when the file is closed, so both are asked, and
  -- half a file is not left behind.
  local wrote  = f:write(M.midi.build(block.notes, block.beats, block.name, M.tempo(), num, den))
  local closed = f:close()
  if not (wrote and closed) then os.remove(path); return M.WRITE_FAILED end
  return M.OK, path
end

------------------------------------------------------------------------------
-- Hearing one
--
-- Notes go to the virtual keyboard, so a record-armed and monitored track
-- plays them. A deferred script wakes about thirty times a second, so this is
-- a preview rather than a performance: a note lands on the nearest wake-up,
-- not on the sample. Anything that needs to be exact wants the block in the
-- project, where REAPER plays it properly.
------------------------------------------------------------------------------

local preview = { on = false, notes = nil, t0 = 0, idx = 1, sounding = {}, spb = 0.5 }
M.preview = preview

local function allNotesOff()
  for pitch in pairs(preview.sounding) do
    reaper.StuffMIDIMessage(0, 0x80, pitch, 0)
  end
  preview.sounding = {}
end

function M.previewStart(block, tempo, now)
  M.previewStop()
  if #block.notes == 0 then return false end
  -- Sorted by start, so the loop only ever looks at the next one due.
  local notes = {}
  for i, n in ipairs(block.notes) do notes[i] = n end
  table.sort(notes, function(a, b) return a.start < b.start end)

  preview.on, preview.notes = true, notes
  preview.idx, preview.sounding = 1, {}
  preview.spb = 60 / math.max(tempo or 120, 1)
  preview.t0 = now or reaper.time_precise()
  preview.beats = block.beats
  return true
end

function M.previewStop()
  if preview.on then allNotesOff() end
  preview.on, preview.notes = false, nil
end

function M.previewRunning() return preview.on end

local function letGo(upTo)
  for pitch, until_ in pairs(preview.sounding) do
    if upTo >= until_ then
      reaper.StuffMIDIMessage(0, 0x80, pitch, 0)
      preview.sounding[pitch] = nil
    end
  end
end

-- Returns how far through the block the preview is, 0 to 1, or nil when it is
-- not running. Called once per defer.
function M.previewTick(now, loop)
  if not preview.on then return nil end
  now = now or reaper.time_precise()
  local at = (now - preview.t0) / preview.spb        -- in quarter notes

  while preview.idx <= #preview.notes and preview.notes[preview.idx].start <= at do
    local n = preview.notes[preview.idx]
    -- What ends by the time this note starts goes first, as in the MIDI file,
    -- and so does the same pitch if it is somehow still down: at 100% gate a
    -- repeated note ends exactly where the next begins.
    letGo(n.start + 1e-9)
    if preview.sounding[n.pitch] then reaper.StuffMIDIMessage(0, 0x80, n.pitch, 0) end
    reaper.StuffMIDIMessage(0, 0x90, n.pitch, n.vel)
    preview.sounding[n.pitch] = n.start + n.len
    preview.idx = preview.idx + 1
  end
  letGo(at)

  if at >= preview.beats then
    if loop then
      allNotesOff()
      preview.idx, preview.t0 = 1, now
      return 0
    end
    M.previewStop()
    return nil
  end
  return at / math.max(preview.beats, 1e-9)
end

return M
