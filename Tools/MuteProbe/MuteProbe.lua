-- MuteProbe: what Glass Pearls #200 (mute noisy sounds) needs measured.
--   1. Which of the candidate files, traced from the client's tables (71346),
--      is the noise the owner hears: the shamans' Ghost Wolf at the auction
--      house, First Aid and Alchemy crafting at the mailbox.
--   2. How MuteSoundFile behaves: does it stop a sound already playing, does
--      a mute survive /reload, does UnmuteSoundFile bring it back, and what
--      PlaySoundFile returns for a muted file.
--   3. At the auction house: which mutes make the wolves quiet.
--
-- Every file this probe mutes is listed in MuteProbeDB.muted until it is
-- unmuted again: the procedure unmutes them at its end and when stopped, and
-- /fp mute clean does it by hand.

local ADDON, NS = ...
local MAX_LOG = 2000
local GAP = 2.5          -- seconds between files, and how long each may play

local Probe = ForeverProbe:Module("MuteProbe", { api = 1, cmd = "mute" })
local function say(m) Probe:Say(m) end
local Show = Probe.Show

-- The candidates, from SoundKitEntry through each kit (#200 lists the trace).
local C = {
    wolfPrecast = { label = "Ghost Wolf precast (soundkit 3136, shared by 888 spells)", files = { 568938 } },
    wolfCast = { label = "Ghost Wolf cast (soundkit 1641, shared by 661 spells)", files = { 569766 } },
    wolfForm = { label = "Ghost Wolf form starting (soundkit 3089, mounts and transforms)", files = { 569026 } },
    wolfFidget = { label = "wolf idle sounds (soundkit 1018, every wolf model)", files = { 564211, 564217 } },
    wolfAlert = { label = "wolf alert and aggro (soundkits 1108 and 390, every wolf model)", files = { 564224, 564222 } },
    alchemy = { label = "Alchemy crafting (soundkit 1105)", files = { 569793, 569802, 569812 } },
    firstAidA = { label = "First Aid crafting, first (soundkit 6425, Tailoring too)", files = { 569815 } },
    firstAidB = { label = "First Aid crafting, second (soundkit 48)", files = { 567944 } },
}

local function db()
    if type(MuteProbeDB) ~= "table" then MuteProbeDB = {} end
    if type(MuteProbeDB.muted) ~= "table" then MuteProbeDB.muted = {} end
    return MuteProbeDB
end

--------------------------------------------------------------------------------
-- Sound calls, each logged with its whole return

local playing = {}   -- handles started by play(), stopped by stopAll()

local function playFile(id, channel)
    local ok, willPlay, handle = Probe:Try("PlaySoundFile", rawget(_G, "PlaySoundFile"), id, channel or "Master")
    say(("PLAY %d -> ok=%s willPlay=%s handle=%s"):format(id, Show(ok), Show(willPlay), Show(handle)))
    if ok and type(handle) == "number" then playing[#playing + 1] = handle end
    return ok and willPlay, handle
end

local function stopHandle(handle)
    if type(handle) ~= "number" then return end
    Probe:Try("StopSound", rawget(_G, "StopSound"), handle)
end

local function stopAll()
    for i = #playing, 1, -1 do stopHandle(playing[i]); playing[i] = nil end
end

local function mute(id)
    local ok, r = Probe:Try("MuteSoundFile", rawget(_G, "MuteSoundFile"), id)
    say(("MUTE %d -> ok=%s ret=%s"):format(id, Show(ok), Show(r)))
    if ok then db().muted[id] = true end
    return ok
end

local function unmute(id)
    local ok, r = Probe:Try("UnmuteSoundFile", rawget(_G, "UnmuteSoundFile"), id)
    say(("UNMUTE %d -> ok=%s ret=%s"):format(id, Show(ok), Show(r)))
    if ok then db().muted[id] = nil end
    return ok
end

local function unmuteAll()
    local n = 0
    for id in pairs(db().muted) do unmute(id); n = n + 1 end
    return n
end

local function muteGroups(keys)
    local n = 0
    for _, k in ipairs(keys) do
        for _, id in ipairs(C[k].files) do if mute(id) then n = n + 1 end end
    end
    return n
end

-- One candidate's files in turn, GAP seconds each (a loop is stopped then).
local token = 0
local function play(key)
    stopAll()
    token = token + 1
    local mine, files = token, C[key].files
    say("PLAYING " .. key .. ": " .. C[key].label)
    local results = {}
    local function at(i)
        if mine ~= token or not files[i] then return end
        local willPlay, handle = playFile(files[i])
        results[#results + 1] = files[i] .. "=" .. Show(willPlay)
        C_Timer.After(GAP, function()
            if mine ~= token then return end
            stopHandle(handle)
            at(i + 1)
        end)
    end
    at(1)
    return table.concat(results, " "), #files .. " file(s), " .. GAP .. " s each"
end

--------------------------------------------------------------------------------
-- Commands

Probe:Command("play", function(args)
    local id = tonumber(args)
    if C[args] then play(args) elseif id then playFile(id) else say("play <fileID | candidate>") end
end, "play a file ID or a candidate by key")
Probe:Command("list", function()
    for k, c in pairs(C) do
        local ids = {}
        for _, id in ipairs(c.files) do ids[#ids + 1] = tostring(id) end
        say(k .. ": " .. table.concat(ids, ", ") .. "  " .. c.label)
    end
    local m = {}
    for id in pairs(db().muted) do m[#m + 1] = tostring(id) end
    say("muted by this probe: " .. (#m > 0 and table.concat(m, ", ") or "none"))
end, "the candidates, and what this probe has muted")
Probe:Command("clean", function()
    stopAll()
    say("unmuted " .. unmuteAll() .. " file(s)")
end, "unmute every file this probe muted")
Probe:Command("clear", function() Probe:ClearLog(); say("log cleared") end, "empty the saved log")

--------------------------------------------------------------------------------
-- The procedure

local function cleanup() stopAll(); token = token + 1; unmuteAll() end
local function onStop(outcome) if outcome == "stopped" then cleanup() end end

local function listen(key, question)
    return {
        { text = "Press Play: " .. C[key].label .. ".\n\nRetry plays it again.", button = "Play",
          run = function() return play(key) end, leave = onStop },
        { text = question, ask = true, leave = onStop },
    }
end

local WOLF_Q = "Is that a sound you hear from the shamans' Ghost Wolves at the auction house?\n\n"
    .. "Nothing played: say so in the note."
local MAIL_Q = "Is that the crafting sound you hear around the mailbox?\n\nNothing played: say so in the note."

local steps = {
    rev = 1,
    title = "Noisy sounds (#200)",
    { text = "Turn your sound on (the probe plays on the Master channel).\n\nThe next steps each play a sound: "
        .. "press Play, then answer. Anywhere is fine for this part.",
      auto = true, run = function() cleanup(); return true end },
}
local function add(list) for _, s in ipairs(list) do steps[#steps + 1] = s end end
add(listen("wolfForm", WOLF_Q))
add(listen("wolfFidget", WOLF_Q))
add(listen("wolfAlert", WOLF_Q))
add(listen("wolfCast", WOLF_Q))
add(listen("wolfPrecast", WOLF_Q))
add(listen("alchemy", MAIL_Q))
add(listen("firstAidA", MAIL_Q))
add(listen("firstAidB", MAIL_Q))
add({
    -- Does a mute stop a sound already playing?
    { text = "Press Run: the Ghost Wolf precast plays for 6 seconds, and is muted 2 seconds in.", button = "Run",
      run = function()
          stopAll(); token = token + 1
          local mine = token
          local willPlay, handle = playFile(568938)
          C_Timer.After(2, function() if mine == token then mute(568938) end end)
          C_Timer.After(6, function()
              if mine ~= token then return end
              stopHandle(handle); unmute(568938)
          end)
          return Show(willPlay), "muted at 2 s, stopped and unmuted at 6 s"
      end, leave = onStop },
    { text = "Did the sound stop about 2 seconds in, before the end?\n\nNot sure if it was still playing then: "
        .. "Not sure.", ask = true, leave = onStop },
    -- A muted file played on purpose, then /reload.
    { text = "Press Run: the Ghost Wolf cast is muted, then played.", button = "Run",
      run = function()
          stopAll()
          mute(569766)
          return Show((playFile(569766)))
      end, leave = onStop },
    { text = "Did you hear it?", ask = true, leave = onStop },
    { text = "Type /reload (or press Reload now). The cast stays muted through it, if the client keeps mutes.",
      reload = true },
    { text = "Press Run: the Ghost Wolf cast plays again, nothing muted by the probe since the reload.",
      button = "Run",
      run = function()
          local muted = db().muted[569766] and "the probe's record says muted" or "no record"
          return Show((playFile(569766))), muted
      end, leave = onStop },
    { text = "Did you hear it this time?", ask = true, leave = onStop },
    { text = "Press Run: the cast is unmuted, then played.", button = "Run",
      run = function()
          unmute(569766)
          return Show((playFile(569766)))
      end, leave = onStop },
    { text = "Did you hear it?", ask = true, leave = onStop },
    -- At the auction house.
    { text = "Go to an auction house where shamans stand as Ghost Wolves (Orgrimmar's), and open it.\n\n"
        .. "Next once you're there. Skip this part if you can't now: the answers so far are saved.",
      leave = onStop },
    { text = "Do you hear the wolf noise right now?", ask = true, leave = onStop },
    { text = "Press Run: the Ghost Wolf form, the wolves' idle sounds and their alert and aggro are muted "
        .. "(not the two shared spell sounds). Listen for half a minute.", button = "Run",
      run = function() return muteGroups({ "wolfForm", "wolfFidget", "wolfAlert" }) end, leave = onStop },
    { text = "Is the wolf noise gone?", ask = true, leave = onStop },
    { text = "Press Run: the Ghost Wolf precast and cast are muted too (these quiet hundreds of spells). "
        .. "Listen for half a minute.", button = "Run",
      run = function() return muteGroups({ "wolfPrecast", "wolfCast" }) end, leave = onStop },
    { text = "Is the wolf noise gone now?", ask = true, leave = onStop },
    { text = "Everything the probe muted is unmuted now.", auto = true,
      run = function() return unmuteAll() end },
    { text = "Type /reload (or press Reload now) to save the results.", reload = true },
})
Probe:Steps("sounds", steps)

local boot = CreateFrame("Frame")
Probe:RegisterEvents(boot, { "ADDON_LOADED" })
boot:SetScript("OnEvent", function(_, _, name)
    if name ~= ADDON then return end
    Probe:Ready()
    local d = db()
    if type(d.log) ~= "table" then d.log = {} end
    Probe:UseLog(d.log, MAX_LOG)
    d.loads = (d.loads or 0) + 1
    local m = {}
    for id in pairs(d.muted) do m[#m + 1] = tostring(id) end
    say("loaded (" .. d.loads .. " loads). /fp steps mute sounds"
        .. (#m > 0 and ("; muted by this probe before the reload: " .. table.concat(m, ", ") .. " (/fp mute clean)") or ""))
end)

NS._test = { Probe = Probe }
