-- Keepglow: which buttons light, the rings, what happens when the game hides things, the window.
local T = {}
local SECRET = setmetatable({}, { __eq = function() error("compared a secret") end, __lt = function() error("compared a secret") end })
local names = { [24275] = "Hammer of Wrath", [24274] = "Hammer of Wrath", [879] = "Exorcism", [635] = "Holy Light", [999001] = "Hammer of Wrath",
    [853] = "Hammer of Justice", [20154] = "Seal of Righteousness", [20375] = "Seal of Command", [20271] = "Judgement", [437063] = "Infusion of Light", [133] = "Fireball" }
local containers
local usable, noMana, cooling, castTime, auras, creature, hidden, target, casting

local function Button(index, id)
    local button = CreateFrame("Button", "BT4Button" .. index, UIParent)
    button:SetSize(36, 36)
    button._state_type, button._state_action = "action", index
    button.spell = id
    function button:GetSpellId() return self.spell end
    LibStub("LibActionButton-1.0").buttonRegistry[button] = true
    return button
end

function T.before()
    usable, noMana, cooling, castTime, auras, creature, hidden, target = {}, {}, {}, {}, { player = {}, target = {} }, nil, false, false
    local lib = { buttonRegistry = {}, RegisterCallback = function() end }
    LibStub = function() return lib end
    issecretvalue = function(value) return rawequal(value, SECRET) end
    wipe = function(t) for key in pairs(t) do t[key] = nil end return t end
    UnitClass = function() return "Paladin", "PALADIN" end
    UnitExists = function(unit) return unit == "player" or target end
    UnitCanAttack = function() return true end
    UnitIsDeadOrGhost = function() return false end
    UnitCreatureType = function() return "?", creature end
    UnitCastingInfo = function() if casting then return "x", "x", 1, GetTime() * 1000, GetTime() * 1000 + 2500, false, "g", false, casting end end
    UnitChannelInfo = function() end
    C_Secrets = { ShouldAurasBeSecret = function() return hidden end }
    C_ActionBar.IsUsableAction = function(slot)
        for button in pairs(lib.buttonRegistry) do
            if button._state_action == slot then return usable[button.spell] or false, noMana[button.spell] or false end
        end
    end
    C_Spell = C_Spell or {}
    C_Spell.GetSpellName = function(id) return names[id] end
    C_Spell.IsSpellUsable = function(id) return usable[id] or false, noMana[id] or false end
    C_Spell.GetSpellCooldown = function(id) return { isActive = cooling[id] or false, isOnGCD = false, startTime = SECRET, duration = SECRET } end
    C_Spell.GetSpellCooldownDuration = function() return { object = true } end
    C_Spell.GetSpellInfo = function(id) return { castTime = castTime[id] or 0 } end
    C_UnitAuras = { GetAuraDataByIndex = function(unit, index)
        if hidden then error("Auras cannot be accessed when secret") end
        return auras[unit][index]
    end }
    -- An aura container: counts the player's buffs as the game does, hidden or not
    local plain = CreateFrame
    containers = {}
    CreateFrame = function(kind, ...)
        local frame = plain(kind, ...)
        if kind == "AuraContainer" then
            containers[#containers + 1] = frame
            function frame:SetUnit(unit) self.unit = unit end
            function frame:UpdateAllAuras() self.looked = (self.looked or 0) + 1 end
            function frame:SetEnabled(on) self.enabled = on end
            function frame:AddAuraSlot(key, filter, options)
                self.filter, self.which = filter, options.candidateFilters.includeSpellIDs
                local aura = plain("AuraButton", nil, self)
                aura.shown = false
                function aura:SetApplicationBar(bar, how) self.bar, self.how = bar, how end
                function aura:AddAuraAssignedAnimation(group) self.group = group end
                options.initializeFrame(aura)
                self.aura = aura
            end
            function frame:Count(id, count)
                local has = self.enabled and self.which[id] and count > 0
                self.aura.shown = has and true or false
                self.aura.bar.shown = (has and count or 0) >= self.aura.how.minApplications
            end
        end
        return frame
    end
    C_AddOns = C_AddOns or { IsAddOnLoaded = function() return false end }
end

function T.run(ns)
    local check = Stub.check
    local function eq(a, b, what) check(a == b, what .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
    local Glow, Rings, Timers, Engine = ns.Glow, ns.Rings, ns.Timers, ns.Engine
    local function Look() Stub.advance(0.06) end
    local how, exo, light, hoj, seal, seal2 = Button(1, 24275), Button(2, 879), Button(3, 635), Button(4, 853), Button(5, 20154), Button(6, 20375)
    local fire = Button(7, 133)
    castTime[635] = 2500
    Stub.fire("PLAYER_LOGIN")
    Look()
    check(KeepglowDB.glow and KeepglowDB.style == "modern", "settings are filled in")
    check(not Glow.IsLit(how), "nothing lights when nothing can be used")

    -- Reactive
    usable[24275] = true
    Stub.fire("ACTION_USABLE_CHANGED", {})
    Look()
    check(Glow.IsLit(how), "Hammer of Wrath lights while it can be used")
    cooling[24275] = true
    Stub.fire("SPELL_UPDATE_COOLDOWN")
    Look()
    check(not Glow.IsLit(how), "not while its own cooldown runs")
    eq(Rings.Kind(how), "cooldown", "which gets a cooldown ring")
    cooling[24275] = false
    KeepglowDB.off["Hammer of Wrath"] = true
    Engine.Update()
    check(not Glow.IsLit(how), "nor when it is switched off")
    KeepglowDB.off["Hammer of Wrath"] = nil
    eq(ns.RulesFor(999001) and ns.RulesFor(999001)[1].key, "Hammer of Wrath", "an unknown rank is known by its name")
    eq(ns.RulesFor(133), nil, "an ordinary spell has no rule")
    usable[133] = true
    Engine.Update()
    check(not Glow.IsLit(fire), "an ordinary spell never lights")

    -- Undead and demons
    usable[879], target = true, true
    creature = 7
    Stub.fire("PLAYER_TARGET_CHANGED") Look()
    check(not Glow.IsLit(exo), "Exorcism stays dark on a humanoid")
    creature = 6
    Stub.fire("PLAYER_TARGET_CHANGED") Look()
    check(Glow.IsLit(exo), "and lights on an undead")
    creature = SECRET
    Stub.fire("PLAYER_TARGET_CHANGED") Look()
    check(not Glow.IsLit(exo), "a hidden creature type is no answer, and no error")

    -- A buff proc, read out of a fight
    usable[635] = true
    Engine.Update()
    check(not Glow.IsLit(light), "Holy Light is dark without its proc")
    auras.player = { { spellId = 437063, name = "Infusion of Light", duration = 15, expirationTime = GetTime() + 15, sourceUnit = "player", applications = 0 } }
    Stub.fire("UNIT_AURA", "player") Look()
    check(Glow.IsLit(light), "Infusion of Light lights it")
    auras.player = {}
    Stub.fire("UNIT_AURA", "player") Look()
    check(not Glow.IsLit(light), "and it goes dark when the buff ends")
    -- in a fight: the game lights it, and the cast time is no longer needed
    local function Count(id, count) for _, container in ipairs(containers) do container:Count(id, count) end end
    local function ByGame(button)
        for _, container in ipairs(containers) do
            if container.parent.button == button and container.aura.bar:IsVisible() then return true end
        end
        return false
    end
    Count(437063, 1)
    check(not ByGame(light), "out of a fight the game's own glow stays off")
    Count(437063, 0)
    hidden = true
    Stub.fire("UNIT_AURA", "player") Look()
    check(not ByGame(light), "in a fight: dark without the buff")
    Count(437063, 1)
    check(ByGame(light) and not Glow.IsLit(light), "lit by the game with it, once")
    castTime[635] = 1500
    Stub.fire("SPELL_UPDATE_USABLE") Look()
    check(not Glow.IsLit(light), "a shorter cast lights nothing a second time")
    castTime[635] = 2500
    KeepglowDB.off["Infusion of Light"] = true
    Engine.Update()
    check(not ByGame(light), "switched off: dark in a fight too")
    KeepglowDB.off["Infusion of Light"] = nil
    Count(437063, 0)

    -- Stacks on the target, and an ability with two rules
    hidden = false
    Stub.fire("PLAYER_TARGET_CHANGED") Look()
    names[120], names[8676], usable[120], usable[8676] = "Cone of Cold", "Ambush", true, true
    exo.spell, how.spell = 120, 8676
    auras.target = { { spellId = 12579, name = "Winter's Chill", duration = 15, expirationTime = GetTime() + 15, sourceUnit = "player", applications = 4 } }
    Stub.fire("UNIT_AURA", "target") Look()
    check(not Glow.IsLit(exo), "four Winter's Chill: Cone of Cold is dark")
    auras.target[1].applications = 5
    Stub.fire("UNIT_AURA", "target") Look()
    check(Glow.IsLit(exo), "five: it lights")
    hidden = true
    Stub.fire("PLAYER_REGEN_DISABLED") Look()
    check(not Glow.IsLit(exo), "in a fight that is the game's work")
    Count(12579, 4)
    check(not ByGame(exo), "which waits for five")
    Count(12579, 5)
    check(ByGame(exo), "and lights it")
    for _, container in ipairs(containers) do
        if container.which[12579] then
            check(container.unit == "target" and container.filter == "HARMFUL|PLAYER", "looking at your debuffs on the target")
            local before = container.looked or 0
            Stub.fire("PLAYER_TARGET_CHANGED")
            check(container.looked == before + 1, "and again when the target changes")
        end
    end
    Look()
    Count(14143, 1)
    check(ByGame(how), "Remorseless lights Ambush")
    Count(14143, 0) Count(1329326, 1)
    check(ByGame(how), "so does Ghostly Strike")
    KeepglowDB.off["Ghostly Strike"] = true
    Engine.Update()
    check(not ByGame(how), "each with its own switch")
    KeepglowDB.off["Ghostly Strike"] = nil
    Count(1329326, 0) Count(12579, 0)
    auras.target = {}
    exo.spell, how.spell = 879, 24275
    Engine.Update()

    -- should the game's frames not work: by the cast time, as before
    Glow.stackProblem = "a test"
    Stub.fire("UNIT_AURA", "player") Look()
    check(not Glow.IsLit(light), "in a fight: dark at the full cast time")
    castTime[635] = 1500
    Stub.fire("SPELL_UPDATE_USABLE") Look()
    check(Glow.IsLit(light), "in a fight: lit when the cast time drops")
    castTime[635] = 2500
    Glow.stackProblem = nil

    -- Rings in a fight count from the cast
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 853) Look()
    eq(Rings.Kind(hoj), "debuff", "a debuff of yours gets a ring")
    Stub.advance(3.2)
    eq(Rings.Kind(hoj), nil, "which ends with it")
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 853) Look()
    Stub.fire("PLAYER_TARGET_CHANGED") Look()
    eq(Rings.Kind(hoj), nil, "and is dropped with the target")
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20154) Look()
    eq(Rings.Kind(seal), "buff", "a seal gets a ring")
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20375) Look()
    check(Rings.Kind(seal) == nil and Rings.Kind(seal2) == "buff", "another seal takes its place")
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20271)
    Stub.advance(0.5)
    eq(Rings.Kind(seal2), nil, "Judgement uses the seal up")
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", SECRET) Look()

    -- Seal stacks: at three echoes of one seal the others light, counted by the game itself
    local function Stacks(id, count) for _, container in ipairs(containers) do container:Count(id, count) end end
    local function Lights(button)
        for _, container in ipairs(containers) do
            if container.parent.button == button and container.aura.bar:IsVisible() then return true end
        end
        return false
    end
    local RIGHT, COMMAND = 1311704, 1311703
    usable[20154], usable[20375] = true, true
    Timers.buffs = {}
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20375) Look()
    check(hidden, "(in a fight)")
    Stacks(COMMAND, 2)
    check(not Lights(seal), "two stacks: dark")
    Stacks(COMMAND, 3)
    check(Lights(seal), "three stacks of Command: Righteousness lights")
    check(not Lights(seal2), "Command doesn't")
    check(not Glow.IsLit(seal), "and Keepglow's own glow has no part in it")
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20154) Look()
    check(not Lights(seal), "once Righteousness is on, it is dark again")
    check(not Lights(seal2), "Command is still left out: the stacks are its own")
    Stacks(COMMAND, 0) Stacks(RIGHT, 3)
    check(Lights(seal2) and not Lights(seal), "and the other way round")
    KeepglowDB.off["Seal stacks"] = true
    Engine.Update()
    check(not Lights(seal2), "switched off: dark")
    KeepglowDB.off["Seal stacks"] = nil
    seal2.spell = 133
    Engine.Update()
    check(not Lights(seal2), "another spell on the button: dark")
    seal2.spell = 21082 -- (the Crusader's leaves no echo, but spends the others')
    usable[21082] = true
    Engine.Update()
    Stacks(RIGHT, 3)
    check(Lights(seal2), "the Crusader's seal lights too")
    usable[21082] = false
    Engine.Update()
    check(not Lights(seal2), "not when it can't be cast")
    seal2.spell = 20375
    Engine.Update()
    for _, container in ipairs(containers) do
        check(container.aura.mouse == false, "the game's aura button lets clicks through")
        check(container.aura.group ~= nil, "the game starts the breathing")
    end
    -- (a proc's, which is off out of a fight, and a seal's)
    local halo, sealHalo
    for _, container in ipairs(containers) do
        if container.parent.button == light then halo = container.parent.halo end
        if container.parent.button == seal then sealHalo = container.parent.halo end
    end
    for _, each in ipairs({ halo, sealHalo }) do
        each.vertex = nil
        function each:SetVertexColor(_, g) self.vertex = g end
    end
    KeepglowDB.color = "red"
    Glow.Refresh() Engine.Update()
    check(halo.vertex == nil and sealHalo.vertex == nil, "a new colour waits while the fight lasts")
    hidden = false
    Timers.buffs = {}
    Engine.Update()
    check(halo.vertex == 0.25 and sealHalo.vertex == 0.25, "and comes after it, also to a glow that is off then")
    hidden = true
    KeepglowDB.color = "gold"
    check(Glow.stackProblem == nil, "nothing went wrong making them")
    check(ns.RULES and ns.RulesFor(1311649)[1].echoOf[1311649] == 1311701, "Fury's first ranks are known")
    Stacks(RIGHT, 0)
    usable[20154], usable[20375] = nil, nil
    Engine.Update()

    -- A debuff that opens the fight: the lists are still open when it is cast, and don't have it
    hidden = false
    Stub.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 853)
    Stub.fire("UNIT_AURA", "target")
    hidden = true
    Look()
    eq(Rings.Kind(hoj), "debuff", "the opening debuff keeps its ring")

    casting = 635
    Stub.fire("UNIT_SPELLCAST_START", "player") Look()
    eq(Rings.Kind(light), "cast", "a cast gets a ring")
    casting = nil

    -- Bartender4Enhancer's rings are left to it
    local loaded = C_AddOns.IsAddOnLoaded
    C_AddOns.IsAddOnLoaded = function(name) return name == "Bartender4Enhancer" end
    BarTimerGlowDB = { enableDotGlow = true, enableBuffGlow = false, enableHotGlow = false }
    check(Rings.LeftToEnhancer("debuff") and not Rings.On("debuff"), "a ring Enhancer draws is left to it")
    check(Rings.On("buff"), "one it doesn't draw is ours")
    C_AddOns.IsAddOnLoaded, BarTimerGlowDB = loaded, nil

    -- The window, every style, the test
    SlashCmdList.KEEPGLOW("")
    check(KeepglowWindow and KeepglowWindow:IsShown(), "/keepglow opens the window")
    for index, style in ipairs(Glow.STYLES) do
        KeepglowWindow.samples[index]:GetScript("OnClick")(KeepglowWindow.samples[index])
        eq(KeepglowDB.style, style[1], "a click picks the style " .. style[1])
        for _, color in ipairs(Glow.COLORS) do KeepglowDB.color = color[1] Glow.Refresh() end
    end
    for _, child in ipairs(KeepglowWindow.children) do
        local click = child:GetScript("OnClick")
        if click and child ~= KeepglowWindow.children[1] then click(child) end
    end
    SlashCmdList.KEEPGLOW("report")
    KeepglowDB.glow = true
    SlashCmdList.KEEPGLOW("test")
    check(Glow.IsLit(fire), "the test lights every button")
    Stub.advance(9)
    check(not Glow.IsLit(fire), "and ends by itself")

    -- The minimap button
    KeepglowWindow:Hide()
    KeepglowDB.minimap = { show = true }
    Stub.fire("PLAYER_ENTERING_WORLD")
    Stub.advance(2)
    local mini = KeepglowMinimapButton
    check(mini and mini:IsShown() and mini:GetParent() == Minimap, "a button on the minimap")
    eq(mini.icon.texture, ns.MinimapButton.ICON, "with Keepglow's icon")
    eq(KeepglowDB.minimap.angle, 250, "at its default place")
    mini:GetScript("OnClick")(mini, "LeftButton")
    check(KeepglowWindow:IsShown(), "left click opens the options")
    mini:GetScript("OnClick")(mini, "LeftButton")
    check(not KeepglowWindow:IsShown(), "and closes them")
    mini:GetScript("OnClick")(mini, "RightButton")
    check(Glow.IsLit(fire), "right click lights the bars")
    Stub.advance(9)
    mini:GetScript("OnEnter")(mini)
    function Minimap:GetCenter() return 70, 70 end
    GetCursorPosition = function() return 70, 200 end
    mini:GetScript("OnDragStart")(mini)
    mini:GetScript("OnUpdate")(mini)
    mini:GetScript("OnDragStop")(mini)
    Minimap.GetCenter = nil
    eq(KeepglowDB.minimap.angle, 90, "dragged to the top: kept")
    SlashCmdList.KEEPGLOW("minimap")
    check(not mini:IsShown() and KeepglowDB.minimap.show == false, "/keepglow minimap hides it")
    SlashCmdList.KEEPGLOW("minimap")
    check(mini:IsShown(), "and shows it again")
    Keepglow_OnAddonCompartmentClick(nil, "LeftButton")
    check(KeepglowWindow:IsShown(), "the addon menu opens the options")
end

return T
