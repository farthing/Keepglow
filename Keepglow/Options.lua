-- Keepglow: the options window (/keepglow), with every glow style moving side by side.
local _, ns = ...
local P, Glow, Rings = ns.Look, ns.Glow, ns.Rings

local Options = {}
ns.Options = Options
local window
local controls = {}

local function Refresh()
    for _, paint in ipairs(controls) do paint() end
end

local function Changed()
    Glow.Refresh()
    Refresh() -- (after it: each sample goes back to its own style)
    ns.Engine.Queue()
end

local function Title(text, y)
    local line = P.Text(window, "GameFontNormal", text)
    line:SetPoint("TOPLEFT", 16, y)
end

local function Tick(text, x, y, get, set)
    local check = P.Check(window, text, function(on) set(on) Changed() end)
    check:SetPoint("TOPLEFT", x, y)
    controls[#controls + 1] = function() check:SetChecked(get()) end
    return check
end

-- A row of buttons, one of them picked
local function Choice(entries, x, y, width, key)
    for index, entry in ipairs(entries) do
        local button = P.Button(window, entry[2], width, 20, function()
            ns.DB()[key] = entry[1]
            Changed()
        end)
        button:SetPoint("TOPLEFT", x + (index - 1) * (width + 4), y)
        controls[#controls + 1] = function()
            local c = ns.DB()[key] == entry[1] and P.COLORS.accent or P.COLORS.border
            button:SetBackdropBorderColor(c[1], c[2], c[3], 1)
        end
    end
end

local function Step(text, x, y, key, low, high, by, show)
    local label = P.Text(window, "GameFontHighlightSmall", text)
    label:SetPoint("TOPLEFT", x, y - 4)
    local value = P.Text(window, "GameFontHighlightSmall", "")
    value:SetPoint("TOPLEFT", x + 84, y - 4)
    local function Move(way)
        local now = (tonumber(ns.DB()[key]) or low) + way * by
        ns.DB()[key] = math.max(low, math.min(high, math.floor(now / by + 0.5) * by))
        Changed()
    end
    P.Button(window, "-", 20, 20, function() Move(-1) end):SetPoint("TOPLEFT", x + 56, y)
    P.Button(window, "+", 20, 20, function() Move(1) end):SetPoint("TOPLEFT", x + 124, y)
    controls[#controls + 1] = function() value:SetText(show(ns.DB()[key])) end
end

local function Percent(value) return string.format("%d%%", value * 100 + 0.5) end

local function Build()
    local rules = ns.ClassRules()
    local rows = math.ceil(#rules / 2)
    window = P.Panel("KeepglowWindow", UIParent, 420, 470 + rows * 22)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:Hide()
    P.TitleBar(window, "Keepglow", function() window:Hide() end)
    P.Movable(window)
    P.Toplevel(window)
    P.Scalable(window, {
        get = function() return window:GetScale() end,
        set = function(size, done)
            P.ScaleInPlace(window, size)
            if done then ns.DB().scale = size end
        end,
    })
    if UISpecialFrames then table.insert(UISpecialFrames, "KeepglowWindow") end

    Tick("Glow when an ability is ready to use", 16, -42, function() return ns.DB().glow end, function(on) ns.DB().glow = on end)

    -- The four styles, moving. A click picks one.
    window.samples = {}
    for index, style in ipairs(Glow.STYLES) do
        local sample = P.Button(window, "", 44, 44, function() ns.DB().style = style[1] Changed() end)
        sample:SetPoint("TOPLEFT", 40 + (index - 1) * 94, -82)
        local icon = sample:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetTexture("Interface\\Icons\\Spell_Holy_Excorcism_02")
        local name = P.Text(sample, "GameFontHighlightSmall", style[2])
        name:SetPoint("TOP", sample, "BOTTOM", 0, -14)
        sample.style = style[1]
        window.samples[index] = sample
        controls[#controls + 1] = function()
            local picked = ns.DB().style == style[1]
            name:SetText(picked and ("|cff4fc3f7> " .. style[2] .. " <|r") or style[2])
            Glow.Hide(sample)
            Glow.Show(sample, style[1])
        end
    end

    Choice(Glow.COLORS, 16, -164, 51, "color")
    Step("Speed", 16, -194, "speed", 0.5, 2, 0.25, Percent)
    Step("Size", 210, -194, "size", 0.8, 1.4, 0.1, Percent)
    local test = P.Button(window, "Test on my bars", 130, 22, function() ns.Engine.Test(8) end)
    test:SetPoint("TOPLEFT", 16, -224)

    Title("Your class's abilities", -258)
    for index, rule in ipairs(rules) do
        local label = ns.SpellName(rule.buff and rule.buff[1] or rule.spells[1]) or rule.key
        Tick(label, index % 2 == 1 and 16 or 210, -280 - math.floor((index - 1) / 2) * 22,
            function() return not ns.DB().off[rule.key] end, function(on) ns.DB().off[rule.key] = not on or nil end)
    end
    if #rules == 0 then
        P.Text(window, "GameFontDisableSmall", "None that Keepglow knows yet."):SetPoint("TOPLEFT", 16, -280)
    end

    local y = -292 - math.max(1, rows) * 22
    Title("Timer rings", y)
    Tick("Draw rings round the buttons", 16, y - 22, function() return ns.DB().rings end, function(on) ns.DB().rings = on end)
    for index, kind in ipairs(Rings.KINDS) do
        local check = Tick(kind[2], index % 2 == 1 and 16 or 210, y - 46 - math.floor((index - 1) / 2) * 22,
            function() return ns.DB().ring[kind[1]] end, function(on) ns.DB().ring[kind[1]] = on end)
        controls[#controls + 1] = function()
            check.label:SetText(kind[2] .. (Rings.LeftToEnhancer(kind[1]) and " |cff999999(Enhancer has it)|r" or ""))
            check.label:SetTextColor(kind[3], kind[4], kind[5])
        end
    end
    Step("Width", 16, y - 94, "ringSize", 1, 8, 1, function(value) return tostring(value) end)
    local note = P.Text(window, "GameFontDisableSmall", "In a fight the game hides buffs and debuffs, so those rings count from your cast.")
    note:SetPoint("TOPLEFT", 16, y - 124)
end

function Options.Toggle()
    if not window then Build() end
    if window:IsShown() then return window:Hide() end
    window:SetScale(ns.DB().scale or 1)
    window:Show()
    Refresh()
end

-- What Keepglow sees for each lit or listed button: for finding out why one doesn't glow
local function Report()
    local listed = 0
    for _, button in ipairs(ns.Buttons()) do
        local id, slot = ns.ButtonSpell(button)
        local rule = id and ns.RuleFor(id)
        if rule then
            listed = listed + 1
            local usable, noMana = ns.Ask(C_Spell.IsSpellUsable, id)
            ns.Say(string.format("%s: %s (%d), usable %s, no mana %s, glow %s, ring %s", button:GetName(), rule.key, id,
                tostring(usable), tostring(noMana), tostring(ns.Engine.Lit(id, slot)), tostring(Rings.Kind(button))))
        end
    end
    ns.Say(string.format("%d Bartender buttons, %d with an ability that can glow. Buffs hidden now: %s",
        #ns.Buttons(), listed, tostring(ns.Timers.Hidden())))
end

SLASH_KEEPGLOW1, SLASH_KEEPGLOW2 = "/keepglow", "/kglow"
SlashCmdList.KEEPGLOW = function(text)
    text = tostring(text or ""):lower():match("^%s*(.-)%s*$")
    if text == "test" then ns.Engine.Test(8)
    elseif text == "report" then Report()
    elseif text == "size" then
        ns.DB().scale = nil
        if window then P.ScaleInPlace(window, 1) end
    else Options.Toggle() end
end
