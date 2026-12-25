-- Keepglow: the timer ring round a button. A coloured square a little larger than the button
-- lies behind it, so only its edge shows; the game's own cooldown sweep eats it away as the
-- time runs out. (The idea of a timer behind the button: Bartender4Enhancer by Vve. Its code
-- was read to learn what it does; this is written anew.)
local _, ns = ...

local Rings = {}
ns.Rings = Rings

Rings.KINDS = {
    { "cast", "Casting", 1, 0.85, 0.35 }, { "debuff", "Debuffs", 0.95, 0.30, 0.15 },
    { "buff", "Buffs", 0.20, 0.85, 0.35 }, { "cooldown", "Cooldowns", 0.35, 0.55, 0.85 },
}
local COLOR = {}
for _, kind in ipairs(Rings.KINDS) do COLOR[kind[1]] = { kind[3], kind[4], kind[5] } end

-- Bartender4Enhancer draws rings too. A kind it is drawing is left to it.
local THEIRS = { cast = { "enableCastGlow" }, debuff = { "enableDotGlow" }, buff = { "enableBuffGlow", "enableHotGlow" }, cooldown = { "enableCdGlow" } }
function Rings.LeftToEnhancer(kind)
    if not ns.Loaded("Bartender4Enhancer") or type(BarTimerGlowDB) ~= "table" then return false end
    for _, key in ipairs(THEIRS[kind]) do
        if BarTimerGlowDB[key] then return true end
    end
    return false
end

function Rings.On(kind)
    local db = ns.DB()
    return db.rings and db.ring[kind] and not Rings.LeftToEnhancer(kind) and true or false
end

local made = {}

local function Make(button)
    local ring = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    ring:SetSwipeTexture("Interface\\Buttons\\WHITE8x8")
    ring:SetDrawEdge(false)
    ring:SetDrawBling(false)
    ring:SetHideCountdownNumbers(true)
    ring.noCooldownCount = true -- (OmniCC and its kin: no numbers here)
    made[button] = ring
    return ring
end

-- kind, and either start and length in seconds, or one of the game's own duration objects
-- (which may hold times an addon isn't allowed to read: the game draws them all the same)
function Rings.Show(button, kind, start, length, object)
    local ring = made[button] or Make(button)
    local pad = tonumber(ns.DB().ringSize) or 3
    if ring.pad ~= pad then
        ring.pad = pad
        ring:ClearAllPoints()
        ring:SetPoint("TOPLEFT", button, "TOPLEFT", -pad, pad)
        ring:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", pad, -pad)
    end
    ring:SetFrameLevel(math.max(0, button:GetFrameLevel() - 1))
    if ring.kind ~= kind then
        ring.kind = kind
        local c = COLOR[kind]
        ring:SetSwipeColor(c[1], c[2], c[3], 1)
    end
    if object then
        ring.start, ring.length = nil, nil
        if not pcall(ring.SetCooldownFromDurationObject, ring, object) then return Rings.Hide(button) end
    elseif ring.start ~= start or ring.length ~= length then
        ring.start, ring.length = start, length
        ring:SetCooldown(start, length)
    end
    ring.on = true
    ring:Show()
end

function Rings.Hide(button)
    local ring = made[button]
    if not ring or not ring.on then return end
    ring.on, ring.start, ring.length = false, nil, nil
    ring:Clear()
    ring:Hide()
end

function Rings.Kind(button) return made[button] and made[button].on and made[button].kind or nil end
