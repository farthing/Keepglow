-- Keepglow: looks at the action buttons when something changed, and lights them.
local _, ns = ...
local Glow, Rings, Timers = ns.Glow, ns.Rings, ns.Timers

local Engine = {}
ns.Engine = Engine

local UNDEAD, DEMON = 6, 3 -- the game's numbers for creature types
local longest = {}         -- spell -> its longest cast time seen this session

local function Usable(id, slot)
    local usable
    if slot then usable = ns.Ask(C_ActionBar and C_ActionBar.IsUsableAction, slot) end
    if usable == nil then usable = ns.Ask(C_Spell.IsSpellUsable, id) end
    return usable == true
end

-- Is the spell's own cooldown running? (Not the short one every spell shares. These two
-- answers are never hidden, even in a fight.)
local function CoolingDown(id)
    local info = ns.Ask(C_Spell.GetSpellCooldown, id)
    return type(info) == "table" and info.isActive == true and info.isOnGCD ~= true
end

local function OnUndead()
    if not UnitExists("target") or not UnitCanAttack("player", "target") or UnitIsDeadOrGhost("target") then return false end
    local ok, name, kind = pcall(UnitCreatureType, "target")
    kind = ok and ns.Read(kind)
    return kind == UNDEAD or kind == DEMON
end

-- The proc buff in the game's Cooldown Manager, when the player tracks it there: that part of
-- the game may see buffs in a fight. Only looked at, never changed.
local function InCooldownManager(rule)
    for _, viewerName in ipairs({ "BuffIconCooldownViewer", "BuffBarCooldownViewer" }) do
        local viewer = _G[viewerName]
        local items = viewer and viewer.GetItemFrames and ns.Ask(viewer.GetItemFrames, viewer)
        for _, item in ipairs(type(items) == "table" and items or {}) do
            local which = ns.Read(item.cooldownID)
            if which and ns.Read(item.isActive) == true then
                local info = ns.Ask(C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCooldownInfo, which)
                if type(info) == "table" then
                    for _, buff in ipairs(rule.buff) do
                        if ns.Read(info.spellID) == buff or ns.Read(info.overrideSpellID) == buff then return true end
                        for _, linked in ipairs(type(info.linkedSpellIDs) == "table" and info.linkedSpellIDs or {}) do
                            if ns.Read(linked) == buff then return true end
                        end
                    end
                end
            end
        end
    end
    return false
end

-- The spell's cast time is a share of its longest one: the proc has shortened it
local function CastShortened(id, share)
    local info = ns.Ask(C_Spell.GetSpellInfo, id)
    local time = type(info) == "table" and ns.Read(info.castTime)
    if not time then return false end
    if time > (longest[id] or 0) then longest[id] = time end
    return longest[id] and longest[id] > 0 and time <= longest[id] * share or false
end

-- In a fight the game itself lights a button for a buff (Glow.Stacks), unless that couldn't be made
local function GameLights()
    return Timers.Hidden() and not Glow.stackProblem
end

local function ProcUp(rule, id)
    -- (asked first and always, so the full cast time is learned before a fight)
    local shortened = rule.cast and CastShortened(id, rule.cast)
    if GameLights() then return false end
    if not Timers.Hidden() then
        local list = rule.unit == "target" and Timers.debuffs or Timers.buffs
        for _, buff in ipairs(rule.buff) do
            local timer = list[buff]
            if timer and timer.ends > GetTime() and (not rule.stacks or (timer.stacks or 0) >= rule.stacks) then return true end
        end
        return false
    end
    if shortened then return true end
    -- (a buff that must reach a number of stacks can't be counted there)
    return not rule.stacks and not rule.unit and InCooldownManager(rule)
end

local function Wanted(rule) return not ns.DB().off[rule.key] end

local function RuleLit(rule, id, slot)
    if rule.echoes or not Wanted(rule) then return false end
    local up
    if rule.buff then up = ProcUp(rule, id) else up = not rule.undead or OnUndead() end
    return up and Usable(id, slot) and not CoolingDown(id) or false
end

-- Should this button glow? (By what is known here: not what the game lights by itself.)
function Engine.Lit(id, slot)
    local rules = ns.RulesFor(id)
    if not rules then return false end
    -- (should the game ever light it by itself, Bartender draws that)
    if C_SpellActivationOverlay and ns.Ask(C_SpellActivationOverlay.IsSpellOverlayed, id) then return false end
    local lit = false
    for _, rule in ipairs(rules) do lit = RuleLit(rule, id, slot) or lit end
    return lit
end

-- What the game is asked to light: a proc's button in a fight, and a seal's button always, while
-- another seal's echo is at full stacks (but not the seal you already have on). Never a spell
-- that can't be cast now.
local function WatchStacks(button, id, slot)
    local rules = id and ns.RulesFor(id)
    for _, rule in ipairs(rules or {}) do
        if rule.watch then
            local on = ns.DB().glow and Wanted(rule) and Usable(id, slot) and not CoolingDown(id)
            if rule.echoes then on = on and not Timers.Buff(id) else on = on and GameLights() end
            Glow.Stacks(button, rule, rule.watch[rule.echoes and rule.echoOf[id] or false], on)
        end
    end
    Glow.StacksDone(button)
end

-- Which ring a button gets: your cast, then a debuff, a buff, a cooldown
local function DrawRing(button, id, casting, from, length)
    if casting == id and Rings.On("cast") then return Rings.Show(button, "cast", from, length) end
    local timer = Rings.On("debuff") and Timers.Debuff(id)
    if timer and timer.length > 0 then return Rings.Show(button, "debuff", timer.start, timer.length) end
    timer = Rings.On("buff") and Timers.Buff(id)
    if timer and timer.length > 0 then return Rings.Show(button, "buff", timer.start, timer.length) end
    if Rings.On("cooldown") and CoolingDown(id) then
        local object = ns.Ask(C_Spell.GetSpellCooldownDuration, id, true)
        if object then return Rings.Show(button, "cooldown", nil, nil, object) end
    end
    Rings.Hide(button)
end

-- A flash when a spell's own cooldown ends. The time left is hidden in a fight, so a Cooldown
-- frame nobody sees (one per button) is given the game's duration object, without the short
-- cooldown every spell shares, and the game says when it is done.
local watched = {} -- button -> { id, cooling, flashed, clock }

local function Ready(button, state)
    state.cooling = false
    state.flashed = GetTime()
    state.clock:Clear()
    if Engine.running and ns.DB().flash then Glow.Flash(button) end
end

local function Watch(button, id)
    local state = watched[button]
    if not id or not ns.DB().flash then
        if state and state.id then
            state.id, state.cooling = nil, false
            state.clock:Clear()
        end
        return
    end
    if not state then
        local clock = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
        clock:SetAllPoints(button)
        clock:SetDrawSwipe(false)
        clock:SetDrawEdge(false)
        clock:SetDrawBling(false)
        clock:SetHideCountdownNumbers(true)
        clock.noCooldownCount = true
        state = { clock = clock, cooling = false, flashed = 0 }
        watched[button] = state
        clock:SetScript("OnCooldownDone", function()
            if state.cooling then Ready(button, state) end
        end)
    end
    if state.id ~= id then -- (another spell on this button: the old one's end is no news here)
        state.id, state.cooling = id, false
        state.clock:Clear()
    end
    local info = ns.Ask(C_Spell.GetSpellCooldown, id)
    local active = type(info) == "table" and info.isActive == true
    if active and info.isOnGCD ~= true then
        -- (for a moment after the end the game may still say it runs: not a second time. It may as well
        -- have been pressed again at once: so another look when that moment is over)
        if not state.cooling and GetTime() - state.flashed < 1 then
            if not state.again then
                state.again = true
                C_Timer.After(1.05, function()
                    state.again = false
                    Engine.Queue()
                end)
            end
            return
        end
        local object = ns.Ask(C_Spell.GetSpellCooldownDuration, id, true)
        state.cooling = true
        if object then pcall(state.clock.SetCooldownFromDurationObject, state.clock, object) end
    elseif not active and state.cooling then
        Ready(button, state) -- (ended early: something reset it)
    end
end

local testing = 0
local wake = 0
local wasHidden = false

function Engine.Update()
    local db = ns.DB()
    if not db or not Engine.running then return end
    -- (buffs can be read again, which may be later than the end of the fight, as after a boss or a
    -- match: what came and went meanwhile was told to nobody)
    local hidden = Timers.Hidden()
    if wasHidden and not hidden then Timers.Update() end
    wasHidden = hidden
    local problem = Glow.stackProblem
    local now = GetTime()
    local casting, from, length = Timers.Casting()
    for _, button in ipairs(ns.Buttons()) do
        local id, slot = ns.ButtonSpell(button)
        if testing > now and button:IsVisible() and id then
            Glow.Show(button)
        elseif id and db.glow and Engine.Lit(id, slot) then
            Glow.Show(button)
        else
            Glow.Hide(button)
        end
        Watch(button, id)
        WatchStacks(button, id, slot)
        if id then DrawRing(button, id, casting, from, length) else Rings.Hide(button) end
    end
    -- (the game's own frames couldn't be made just now: another look, for the ways without them)
    if Glow.stackProblem ~= problem then Engine.Queue() end
    local wait = Timers.NextEnd()
    if wait and (wake <= now or now + wait < wake - 0.05) then
        wake = now + wait
        C_Timer.After(wait + 0.05, Engine.Queue)
    end
end

-- Many events come at once: one look, a moment later, serves them all
local queued = false
function Engine.Queue()
    if queued then return end
    queued = true
    C_Timer.After(0.05, function()
        queued = false
        Engine.Update()
    end)
end

function Engine.Test(seconds)
    testing = GetTime() + (seconds or 8)
    Engine.Update()
    if Engine.running and ns.DB().flash then
        for _, button in ipairs(ns.Buttons()) do
            if ns.ButtonSpell(button) then Glow.Flash(button) end
        end
    end
    C_Timer.After((seconds or 8) + 0.05, Engine.Queue)
end

-- What it sees on each button with an ability that can glow: for finding out why one doesn't
function Engine.Report()
    local listed, buttons = 0, ns.Buttons()
    for _, button in ipairs(buttons) do
        local id, slot = ns.ButtonSpell(button)
        for _, rule in ipairs(id and ns.RulesFor(id) or {}) do
            listed = listed + 1
            local usable, noMana = ns.Ask(C_Spell.IsSpellUsable, id)
            ns.Say(string.format("%s: %s (%d), usable %s, no mana %s, glow %s, ring %s", button:GetName(), rule.key, id,
                tostring(usable), tostring(noMana),
                Glow.Watching(button) and "left to the game" or tostring(Engine.Lit(id, slot)),
                tostring(Rings.Kind(button))))
        end
    end
    ns.Say(string.format("%d buttons, %d with an ability that can glow. Buffs hidden now: %s",
        #buttons, listed, tostring(Timers.Hidden())))
    if Glow.stackProblem then ns.Say("the stack glow couldn't be made: " .. Glow.stackProblem) end
end

-- ---------------------------------------------------------------------------------------------
-- Start and Stop are called by whoever carries these files: Keepglow (Core.lua) or KeepUI's
-- glow part (KeepUI_Glow\Part.lua). Data, Rules, Glow, Rings, Timers and Engine are the same
-- files in both; what differs (settings, which buttons) is in ns.DB and ns.Buttons.
local events = CreateFrame("Frame")

events:SetScript("OnEvent", function(_, event, _, _, spell)
    if event == "PLAYER_TARGET_CHANGED" then
        Timers.TargetChanged()
        Glow.TargetChanged()
    elseif event == "UNIT_AURA" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then
        Timers.Update()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        Timers.Cast(ns.Read(spell))
    end
    Engine.Queue()
end)

function Engine.Start()
    if Engine.running then return end
    Engine.running = true
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
        "ACTION_USABLE_CHANGED", "SPELL_UPDATE_USABLE", "SPELL_UPDATE_COOLDOWN", "SPELLS_CHANGED",
        "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_MACROS" }) do
        events:RegisterEvent(event)
    end
    for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
        "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE",
        "UNIT_SPELLCAST_SUCCEEDED" }) do
        events:RegisterUnitEvent(event, "player")
    end
    events:RegisterUnitEvent("UNIT_AURA", "player", "target")
    events:RegisterUnitEvent("UNIT_HEALTH", "target")
    -- (guarded: a client that doesn't know this one must not keep the rest from starting)
    pcall(events.RegisterEvent, events, "ADDON_RESTRICTION_STATE_CHANGED")
    local lib = ns.Library()
    if lib and lib.RegisterCallback then lib.RegisterCallback(Engine, "OnButtonUpdate", Engine.Queue) end
    wasHidden = Timers.Hidden()
    Timers.Update()
    Engine.Queue()
end

-- Everything dark and quiet again
function Engine.Stop()
    if not Engine.running then return end
    Engine.running = false
    testing = 0
    events:UnregisterAllEvents()
    local lib = ns.Library()
    if lib and lib.UnregisterCallback then lib.UnregisterCallback(Engine, "OnButtonUpdate") end
    for _, button in ipairs(ns.Buttons()) do
        Glow.Hide(button)
        Glow.StopFlash(button)
        Glow.StacksDone(button, true)
        Rings.Hide(button)
        Watch(button, nil)
    end
end
