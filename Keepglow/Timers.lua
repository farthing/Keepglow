-- Keepglow: what is running: your buffs, your debuffs on the target, your cast.
--
-- Out of a fight the game answers, so the times are its own. In a fight buffs and debuffs are
-- hidden from addons: there a timer counts from your cast, with the length in Data.lua (or
-- the one last seen for real, which knows your talents). Such a timer can be wrong: a resisted
-- debuff still counts, and one that ends early runs on until it would have ended.
local _, ns = ...

local Timers = { buffs = {}, debuffs = {}, seen = {} }
ns.Timers = Timers

local SEALS = { 20154, 20162, 20375, 20164, 20165, 20166, 20163 } -- one rank of each: only one seal at a time
local JUDGEMENT = 20271

local function Hidden()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then return C_Secrets.ShouldAurasBeSecret() and true or false end
    return InCombatLockdown() and true or false
end
Timers.Hidden = Hidden

local function Put(list, id, name, start, length, stacks, keep)
    local timer = { start = start, length = length, ends = length > 0 and start + length or math.huge, stacks = stacks, keep = keep }
    if id then list[id] = timer end
    if name then list[name] = timer end
end

local function ReadUnit(unit, filter, list)
    -- (a timer counted from a cast stays a second: the game's list may not have it yet, and a
    -- cast that opens a fight is followed by the lists being hidden. One on the ground is on
    -- no list, so it stays to its end.)
    local now = GetTime()
    for key, timer in pairs(list) do
        if not timer.keep or timer.keep <= now then list[key] = nil end
    end
    for index = 1, 60 do
        local aura = ns.Ask(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
        if type(aura) ~= "table" then break end
        local id, name = ns.Read(aura.spellId), ns.Read(aura.name)
        local length, ends = ns.Read(aura.duration), ns.Read(aura.expirationTime)
        local source = ns.Read(aura.sourceUnit)
        if id and length and ends then
            Put(list, id, name, ends - length, length, ns.Read(aura.applications))
            if source == "player" and length > 0 then Timers.seen[id] = length end
        end
    end
end

-- Reads the game's own lists, when it lets us
function Timers.Update()
    if Hidden() then return end
    ReadUnit("player", "HELPFUL", Timers.buffs)
    if UnitExists("target") then
        ReadUnit("target", "HARMFUL|PLAYER", Timers.debuffs)
    else
        wipe(Timers.debuffs)
    end
end

function Timers.TargetChanged()
    wipe(Timers.debuffs) -- (whose debuffs these were can't be told apart in a fight)
    Timers.Update()
end

local function IsSeal(name)
    for _, id in ipairs(SEALS) do
        if name and ns.SpellName(id) == name then return true end
    end
    return false
end

local function DropSeals()
    for _, id in ipairs(SEALS) do
        local name = ns.SpellName(id)
        if name then Timers.buffs[name] = nil end
    end
    for key in pairs(Timers.buffs) do
        if type(key) == "number" and IsSeal(ns.SpellName(key)) then Timers.buffs[key] = nil end
    end
end

-- A spell of yours went off
function Timers.Cast(id)
    if type(id) ~= "number" then return end
    local name = ns.SpellName(id)
    if name and name == ns.SpellName(JUDGEMENT) then
        -- Judgement uses up the seal: when the game then says it can't be used, and not for
        -- want of mana, the seal is gone
        C_Timer.After(0.3, function()
            local usable, noMana = ns.Ask(C_Spell.IsSpellUsable, JUDGEMENT)
            if usable == false and noMana == false then
                DropSeals()
                ns.Engine.Queue()
            end
        end)
    end
    local known = ns.Lengths[id]
    if not known then return end
    if IsSeal(name) then DropSeals() end
    local harmful = known[2] == "h"
    if harmful and not UnitExists("target") then return end
    local now, length = GetTime(), Timers.seen[id] or known[1]
    Put(harmful and Timers.debuffs or Timers.buffs, id, name, now, length, nil, now + (known[2] == "g" and length or 1))
    -- (then the game's list is looked at, when it can be read: a resisted debuff, or a buff cast on
    -- somebody else, is told to nobody)
    C_Timer.After(1.05, function()
        Timers.Update()
        ns.Engine.Queue()
    end)
end

local function Find(list, id)
    local timer = list[id] or list[ns.SpellName(id) or false]
    if timer and timer.ends > GetTime() then return timer end
end
function Timers.Buff(id) return Find(Timers.buffs, id) end
function Timers.Debuff(id) return Find(Timers.debuffs, id) end

-- Your cast or channel: spell, start, length
function Timers.Casting()
    local ok, _, _, _, from, to, _, _, _, id = pcall(UnitCastingInfo, "player")
    if not ok or not ns.Read(from) then
        ok, _, _, _, from, to, _, _, id = pcall(UnitChannelInfo, "player")
    end
    from, to, id = ns.Read(from), ns.Read(to), ns.Read(id)
    if not ok or not from or not to or not id then return nil end
    return id, from / 1000, (to - from) / 1000
end

-- When the next timer runs out, so the buttons can be looked at again then
function Timers.NextEnd()
    local now, soonest = GetTime(), nil
    for _, list in ipairs({ Timers.buffs, Timers.debuffs }) do
        for _, timer in pairs(list) do
            if timer.ends > now and timer.ends < math.huge and (not soonest or timer.ends < soonest) then soonest = timer.ends end
        end
    end
    return soonest and soonest - now
end
