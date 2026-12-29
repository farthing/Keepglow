-- Keepglow: what the fuzzing (fuzz.lua) found, each with the shortest way to it.
local T = {}
local names = { [635] = "Holy Light", [853] = "Hammer of Justice", [1022] = "Blessing of Protection", [437063] = "Infusion of Light", [20271] = "Judgement" }
local usable, cooling, auras, castTime = {}, {}, { player = {}, target = {} }, 2500
local hidden, noContainers = false, false

local function Button(index, id)
    local button = CreateFrame("Button", "BT4Button" .. index, UIParent)
    button:SetSize(36, 36)
    button._state_type, button._state_action, button.spell = "action", index, id
    function button:GetSpellId() return self.spell end
    LibStub("LibActionButton-1.0").buttonRegistry[button] = true
    return button
end

function T.before()
    -- (settings as only a damaged file has them)
    KeepglowDB = { speed = "fast", size = {}, scale = 0, glow = 5 }
    local lib = { buttonRegistry = {}, RegisterCallback = function() end }
    LibStub = function() return lib end
    issecretvalue = function() return false end
    wipe = function(t) for key in pairs(t) do t[key] = nil end return t end
    UnitClass = function() return "Paladin", "PALADIN" end
    UnitExists = function(unit) return unit == "player" end
    UnitCanAttack, UnitIsDeadOrGhost = function() return true end, function() return false end
    UnitCastingInfo, UnitChannelInfo = function() end, function() end
    C_Secrets = { ShouldAurasBeSecret = function() return hidden end }
    C_ActionBar.IsUsableAction = nil
    C_Spell = C_Spell or {}
    C_Spell.GetSpellName = function(id) return names[id] end
    C_Spell.IsSpellUsable = function(id) return usable[id] or false, false end
    C_Spell.GetSpellCooldown = function(id) return { isActive = cooling[id] or false, isOnGCD = false } end
    C_Spell.GetSpellCooldownDuration = function() return { object = true } end
    C_Spell.GetSpellInfo = function() return { castTime = castTime } end
    C_UnitAuras = { GetAuraDataByIndex = function(unit, index)
        if hidden then error("Auras cannot be accessed when secret") end
        return auras[unit][index]
    end }
    local plain = CreateFrame
    CreateFrame = function(kind, ...)
        if kind == "AuraContainer" and noContainers then error("not in a fight") end
        local frame = plain(kind, ...)
        if kind == "AuraContainer" then
            for _, what in ipairs({ "SetUnit", "UpdateAllAuras", "SetEnabled", "AddAuraSlot" }) do frame[what] = function() end end
        end
        return frame
    end
    C_AddOns = C_AddOns or { IsAddOnLoaded = function() return false end }
end

function T.run(ns)
    local check = Stub.check
    local Glow, Rings, Engine = ns.Glow, ns.Rings, ns.Engine
    local function Look() Stub.advance(0.06) end
    local light, hoj, bop = Button(1, 635), Button(2, 853), Button(3, 1022)
    Stub.fire("PLAYER_LOGIN")
    Look()

    -- Damaged settings: the window still opens
    check(type(KeepglowDB.speed) == "number" and type(KeepglowDB.size) == "number" and KeepglowDB.glow == true, "a setting of the wrong kind becomes the default")
    check(KeepglowDB.scale == 0.6, "the window's size stays within what the mouse can give it: " .. tostring(KeepglowDB.scale))
    local opened, why = pcall(SlashCmdList.KEEPGLOW, "")
    check(opened and KeepglowWindow:IsShown(), "the window opens: " .. tostring(why))
    KeepglowDB.scale = "x"
    ns.LoadSettings()
    check(KeepglowDB.scale == nil, "a size that is no number is dropped")

    -- After a boss the buffs can be read again only some time after the fight's end
    usable[635] = true
    auras.player = { { spellId = 437063, name = "Infusion of Light", duration = 60, expirationTime = GetTime() + 60, sourceUnit = "player", applications = 0 } }
    Stub.fire("UNIT_AURA", "player") Look()
    check(Glow.IsLit(light), "lit by its buff")
    hidden = true
    Stub.fire("PLAYER_REGEN_DISABLED") Look()
    auras.player = {}
    Stub.fire("UNIT_AURA", "player") Look()
    Stub.fire("PLAYER_REGEN_ENABLED") Look()
    hidden = false
    Stub.fire("ADDON_RESTRICTION_STATE_CHANGED", 1, 0) Look()
    check(not Glow.IsLit(light), "a buff used up in the boss fight lights nothing once buffs can be read again")
    hidden = true
    Stub.fire("PLAYER_REGEN_DISABLED") Look()
    auras.player = { { spellId = 437063, name = "Infusion of Light", duration = 60, expirationTime = GetTime() + 60, sourceUnit = "player", applications = 0 } }
    Stub.fire("UNIT_AURA", "player") Look()
    Stub.fire("PLAYER_REGEN_ENABLED") Look()
    hidden = false
    Stub.fire("ADDON_RESTRICTION_STATE_CHANGED", 1, 0) Look()
    check(Glow.IsLit(light), "and one won in it does")
    auras.player = {}
    Stub.fire("UNIT_AURA", "player") Look()

    -- The same, switched on while they were hidden
    hidden = true
    Engine.Stop()
    auras.player = { { spellId = 437063, name = "Infusion of Light", duration = 60, expirationTime = GetTime() + 60, sourceUnit = "player", applications = 0 } }
    Engine.Start()
    hidden = false
    Stub.fire("ADDON_RESTRICTION_STATE_CHANGED", 1, 0) Look()
    check(Glow.IsLit(light), "switched on in the fight, it reads them after it too")
    auras.player = {}
    Stub.fire("UNIT_AURA", "player") Look()

    -- A buff cast on somebody else: your own list never has it, and no event comes
    ns.Lengths[1022] = ns.Lengths[1022] or { 6, "b" }
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 1022) Look()
    check(Rings.Kind(bop) == "buff", "a ring from the cast on")
    Stub.advance(1.2)
    check(Rings.Kind(bop) == nil, "and none a second later when the buff isn't on you: " .. tostring(Rings.Kind(bop)))

    -- Pressed again the moment it was ready: the next end flashes too
    cooling[853] = true
    Stub.fire("SPELL_UPDATE_COOLDOWN") Look()
    cooling[853] = false
    Stub.fire("SPELL_UPDATE_COOLDOWN") Look()
    check(Glow.Flashing(hoj), "a flash at a cooldown's end")
    Glow.StopFlash(hoj)
    cooling[853] = true
    Stub.fire("SPELL_UPDATE_COOLDOWN") Look()
    Stub.advance(2)
    cooling[853] = false
    Stub.fire("SPELL_UPDATE_COOLDOWN") Look()
    check(Glow.Flashing(hoj), "and at the end of one begun within the same second")

    -- The game's own frames can't be made in the fight: the cast time tells instead, at once
    Engine.Lit(635) -- (the full cast time is known)
    hidden, noContainers = true, true
    Stub.fire("PLAYER_REGEN_DISABLED") Look()
    castTime = 1000
    local late = Button(4, 635)
    Stub.fire("ACTIONBAR_SLOT_CHANGED", 4)
    Stub.advance(0.2)
    check(Glow.stackProblem ~= nil, "(the frames failed)")
    check(Glow.IsLit(late), "the button lights the other way, without waiting for another event")
end

return T
