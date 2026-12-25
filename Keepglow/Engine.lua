-- Keepglow: looks at Bartender's buttons when something changed, and lights them.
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

local function ProcUp(rule, id)
    -- (asked first and always, so the full cast time is learned before a fight)
    local shortened = rule.cast and CastShortened(id, rule.cast)
    if not Timers.Hidden() then
        for _, buff in ipairs(rule.buff) do
            local timer = Timers.buffs[buff]
            if timer and timer.ends > GetTime() and (not rule.stacks or (timer.stacks or 0) >= rule.stacks) then return true end
        end
        return false
    end
    if shortened then return true end
    -- (a buff that must reach a number of stacks can't be counted there)
    return not rule.stacks and InCooldownManager(rule)
end

-- Should this button glow?
function Engine.Lit(id, slot)
    local rule = ns.RuleFor(id)
    if not rule or ns.DB().off[rule.key] then return false end
    -- (should the game ever light it by itself, Bartender draws that)
    if C_SpellActivationOverlay and ns.Ask(C_SpellActivationOverlay.IsSpellOverlayed, id) then return false end
    local up
    if rule.buff then up = ProcUp(rule, id) else up = not rule.undead or OnUndead() end
    return up and Usable(id, slot) and not CoolingDown(id) or false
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

local testing = 0
local wake = 0

function Engine.Update()
    local db = ns.DB()
    if not db then return end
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
        if id then DrawRing(button, id, casting, from, length) else Rings.Hide(button) end
    end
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
    C_Timer.After((seconds or 8) + 0.05, Engine.Queue)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")

local function Start()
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
    local lib = ns.Library()
    if lib and lib.RegisterCallback then lib.RegisterCallback(Engine, "OnButtonUpdate", Engine.Queue) end
    if ns.Loaded("Bartender4ModernGlowEffects") then
        ns.Say("Bartender4 Modern Glow Effects is still on. Keepglow does its job, so you can switch it off.")
    end
end

events:SetScript("OnEvent", function(_, event, first, _, third)
    if event == "ADDON_LOADED" then
        if first == ns.ADDON then ns.LoadSettings() end
        return
    elseif event == "PLAYER_LOGIN" then
        Start()
    elseif event == "PLAYER_TARGET_CHANGED" then
        Timers.TargetChanged()
    elseif event == "UNIT_AURA" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then
        Timers.Update()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        Timers.Cast(ns.Read(third))
    end
    Engine.Queue()
end)
