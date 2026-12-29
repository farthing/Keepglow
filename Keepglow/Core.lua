-- Keepglow: settings, safe reading of the game's answers, and Bartender's buttons.
local ADDON, ns = ...

ns.DEFAULTS = {
    glow = true, style = "modern", color = "gold", speed = 1, size = 1,
    off = {},                     -- ability key -> true: never lights
    rings = true, ringSize = 3,
    flash = true,                 -- a flash when a spell's cooldown ends
    minimap = { show = true },    -- (and its angle: Minimap.lua)
    ring = { cast = true, buff = true, debuff = true, cooldown = true },
}

function ns.DB() return KeepglowDB end

local function Fill(into, from)
    for key, value in pairs(from) do
        if type(value) == "table" then
            if type(into[key]) ~= "table" then into[key] = {} end
            Fill(into[key], value)
        elseif type(into[key]) ~= type(value) then
            into[key] = value
        end
    end
end

function ns.LoadSettings()
    if type(KeepglowDB) ~= "table" then KeepglowDB = {} end
    Fill(KeepglowDB, ns.DEFAULTS)
    -- (the window's size: only one the mouse can give it)
    local scale = tonumber(KeepglowDB.scale)
    KeepglowDB.scale = scale and math.max(0.6, math.min(1.6, scale)) or nil
end

-- In a fight Forever hides some answers ("secret" values): testing or comparing one is an
-- error. Read returns the value, or nil when it is hidden.
function ns.Read(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

-- Calls a game function that may refuse; its first two answers, hidden ones as nil
function ns.Ask(fn, ...)
    if not fn then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil end
    return ns.Read(a), ns.Read(b)
end

function ns.SpellName(id)
    return id and ns.Ask(C_Spell and C_Spell.GetSpellName, id)
end

-- Bartender's action buttons come from LibActionButton, which keeps the list of them all.
-- Other addons may use the same library, so only the ones named BT4Button are taken.
function ns.Library()
    return LibStub and LibStub("LibActionButton-1.0", true)
end

function ns.Buttons()
    local lib, list = ns.Library(), {}
    for button in pairs(lib and lib.buttonRegistry or {}) do
        local name = button.GetName and button:GetName()
        if type(name) == "string" and name:find("^BT4Button%d") then list[#list + 1] = button end
    end
    return list
end

-- The spell on a button, and its action slot (nil for an empty button, an item, a hidden bar)
function ns.ButtonSpell(button)
    if not button:IsVisible() or not button.GetSpellId then return nil end
    local id = ns.Ask(button.GetSpellId, button)
    if type(id) ~= "number" then return nil end
    local slot = button._state_type == "action" and tonumber(button._state_action) or nil
    return id, slot
end

function ns.Loaded(name)
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name) and true or false
end

function ns.Say(text) print("|cff4fc3f7Keepglow|r: " .. text) end

-- The settings are ready at ADDON_LOADED; the bars at PLAYER_LOGIN
local start = CreateFrame("Frame")
start:RegisterEvent("ADDON_LOADED")
start:RegisterEvent("PLAYER_LOGIN")
start:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == ADDON then ns.LoadSettings() end
        return
    end
    ns.Engine.Start()
    if ns.Loaded("Bartender4ModernGlowEffects") then
        ns.Say("Bartender4 Modern Glow Effects is still on. Keepglow does its job, so you can switch it off.")
    end
end)
