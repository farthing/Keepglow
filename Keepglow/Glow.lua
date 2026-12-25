-- Keepglow: drawing a glow on a button. Four styles, each in the colour, speed and size of the
-- settings. Everything is a frame of Keepglow's own laid over the button; nothing of the
-- button itself is changed, so it is safe in a fight.
local _, ns = ...

local Glow = {}
ns.Glow = Glow

Glow.STYLES = { { "modern", "Modern" }, { "pulse", "Pulse" }, { "ants", "Sparkles" }, { "soft", "Soft" } }
Glow.COLORS = {
    { "gold", "Gold" }, { "class", "Class" }, { "blue", "Blue", 0.31, 0.76, 0.97 },
    { "green", "Green", 0.30, 1, 0.40 }, { "red", "Red", 1, 0.25, 0.20 }, { "purple", "Purple", 0.75, 0.40, 1 },
    { "white", "White", 1, 1, 1 },
}
local ALERT = "Interface\\SpellActivationOverlay\\IconAlert"
local WHITE = "Interface\\Buttons\\WHITE8x8"

-- red, green, blue, and whether it is the artwork's own gold
function Glow.Color()
    local want = ns.DB().color
    if want == "class" then
        local _, class = UnitClass("player")
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then return c.r, c.g, c.b, false end
    end
    for _, entry in ipairs(Glow.COLORS) do
        if entry[1] == want and entry[3] then return entry[3], entry[4], entry[5], false end
    end
    return 1, 0.82, 0.25, true
end

local function FlipBook(frame, texture, seconds, rows, columns, frames, dots)
    local group = frame:CreateAnimationGroup()
    local flip = group:CreateAnimation("FlipBook")
    flip:SetTarget(texture)
    flip:SetDuration(seconds)
    flip:SetFlipBookRows(rows)
    flip:SetFlipBookColumns(columns)
    flip:SetFlipBookFrames(frames)
    flip:SetFlipBookFrameWidth(dots)
    flip:SetFlipBookFrameHeight(dots)
    group.flip, group.seconds = flip, seconds
    return group
end

-- (no target set: the animation fades the whole frame it belongs to)
local function Breathe(frame, low, seconds)
    local group = frame:CreateAnimationGroup()
    group:SetLooping("BOUNCE")
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(1)
    alpha:SetToAlpha(low)
    alpha:SetDuration(seconds)
    alpha:SetSmoothing("IN_OUT")
    group.flip, group.seconds = alpha, seconds
    return group
end

local MAKE = {}

-- The game's own proc artwork: a burst as it lights, then the loop
function MAKE.modern(frame)
    local loop = frame:CreateTexture(nil, "ARTWORK")
    loop:SetAtlas("UI-HUD-ActionBar-Proc-Loop-Flipbook")
    loop:SetAllPoints()
    local start = frame:CreateTexture(nil, "ARTWORK")
    start:SetAtlas("UI-HUD-ActionBar-Proc-Start-Flipbook")
    start:SetBlendMode("ADD")
    start:SetPoint("CENTER")
    frame.textures, frame.spread, frame.start = { loop, start }, 0.2, start
    local looping = FlipBook(frame, loop, 1, 6, 5, 30, 0)
    looping:SetLooping("REPEAT")
    local burst = FlipBook(frame, start, 0.7, 6, 5, 30, 0)
    burst:SetScript("OnFinished", function()
        start:Hide()
        loop:Show()
        looping:Play()
    end)
    frame.groups = { looping, burst }
    function frame.Begin()
        start:SetSize(frame:GetWidth() * 2.55, frame:GetHeight() * 2.55)
        loop:Hide()
        start:Show()
        burst:Play()
    end
end

-- A plain square border that breathes: the quiet one
function MAKE.pulse(frame)
    frame.textures, frame.spread = {}, 0.04
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local line = frame:CreateTexture(nil, "OVERLAY")
        line:SetTexture(WHITE)
        line:SetPoint(side[1])
        line:SetPoint(side[2])
        line:SetSize(3, 3)
        frame.textures[#frame.textures + 1] = line
    end
    frame.groups = { Breathe(frame, 0.25, 0.5) }
    function frame.Begin() frame.groups[1]:Play() end
end

-- The older game's marching sparkles
function MAKE.ants(frame)
    local ants = frame:CreateTexture(nil, "OVERLAY")
    ants:SetTexture("Interface\\SpellActivationOverlay\\IconAlertAnts")
    ants:SetAllPoints()
    frame.textures, frame.spread = { ants }, 0.1
    local march = FlipBook(frame, ants, 0.6, 5, 5, 22, 48)
    march:SetLooping("REPEAT")
    frame.groups = { march }
    function frame.Begin() march:Play() end
end

-- A soft halo that breathes
function MAKE.soft(frame)
    local halo = frame:CreateTexture(nil, "ARTWORK")
    halo:SetTexture(ALERT)
    halo:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
    halo:SetBlendMode("ADD")
    halo:SetAllPoints()
    frame.textures, frame.spread = { halo }, 0.22
    frame.groups = { Breathe(frame, 0.35, 0.7) }
    function frame.Begin() frame.groups[1]:Play() end
end

local function Stop(frame)
    for _, group in ipairs(frame.groups) do group:Stop() end
end

local function Dress(frame)
    local r, g, b, gold = Glow.Color()
    for _, texture in ipairs(frame.textures) do
        if frame.style == "pulse" then
            texture:SetVertexColor(r, g, b, 1)
        else
            texture:SetDesaturated(not gold)
            if gold then texture:SetVertexColor(1, 1, 1, 1) else texture:SetVertexColor(r, g, b, 1) end
        end
    end
    local speed = math.max(0.25, tonumber(ns.DB().speed) or 1)
    for _, group in ipairs(frame.groups) do group.flip:SetDuration(group.seconds / speed) end
end

local function Place(frame, button)
    local width, height = button:GetWidth(), button:GetHeight()
    local grow = frame.spread + ((tonumber(ns.DB().size) or 1) - 1) * 0.5
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", button, "CENTER")
    frame:SetSize(width * (1 + 2 * grow), height * (1 + 2 * grow))
end

local made = {}       -- button -> style -> frame
local lit = {}        -- button -> the frame showing on it

-- Shows the glow on a button (style: another one than the settings', for the previews)
function Glow.Show(button, style)
    style = MAKE[style or ns.DB().style] and (style or ns.DB().style) or "modern"
    local now = lit[button]
    if now and now.style == style then return end
    if now then Glow.Hide(button) end
    made[button] = made[button] or {}
    local frame = made[button][style]
    if not frame then
        frame = CreateFrame("Frame", nil, button)
        frame:Hide()
        frame.style = style
        MAKE[style](frame)
        -- (animations stop while a frame is out of sight, as when a bar pages: begin again)
        frame:SetScript("OnShow", function(self) Stop(self) self.Begin() end)
        frame:SetScript("OnHide", Stop)
        made[button][style] = frame
    end
    frame:SetFrameLevel(button:GetFrameLevel() + 8)
    Place(frame, button)
    Dress(frame)
    lit[button] = frame
    frame:Show()
end

function Glow.Hide(button)
    local frame = lit[button]
    if not frame then return end
    lit[button] = nil
    frame:Hide()
end

function Glow.IsLit(button) return lit[button] ~= nil end

-- One short flash: the icon lights up and a star bursts from it, for a spell that is ready again.
-- (The game's own cooldown flash looks much like it, and is switched off on Forever's action
-- buttons: drawBling="false" in ActionButtonTemplate.xml. The star is that flash's picture.)
local flashes = {}
local function MakeFlash(button)
    local frame = CreateFrame("Frame", nil, button)
    frame:SetAllPoints(button)
    frame:Hide()
    local light = frame:CreateTexture(nil, "ARTWORK")
    light:SetTexture(WHITE)
    light:SetBlendMode("ADD")
    light:SetAllPoints()
    light:SetAlpha(0)
    local star = frame:CreateTexture(nil, "OVERLAY")
    star:SetTexture("Interface\\Cooldown\\star4")
    star:SetBlendMode("ADD")
    star:SetPoint("CENTER")
    star:SetAlpha(0)
    local group = frame:CreateAnimationGroup()
    local function Fade(texture, from, seconds)
        local fade = group:CreateAnimation("Alpha")
        fade:SetTarget(texture)
        fade:SetFromAlpha(from)
        fade:SetToAlpha(0)
        fade:SetDuration(seconds)
        fade:SetSmoothing("OUT")
    end
    Fade(light, 0.75, 0.35)
    Fade(star, 1, 0.6)
    local grow = group:CreateAnimation("Scale")
    grow:SetTarget(star)
    grow:SetScaleFrom(0.5, 0.5)
    grow:SetScaleTo(1.5, 1.5)
    grow:SetDuration(0.6)
    grow:SetSmoothing("OUT")
    group:SetScript("OnFinished", function() frame:Hide() end)
    frame:SetScript("OnHide", function() group:Stop() end)
    frame.star, frame.group = star, group
    flashes[button] = frame
    return frame
end

function Glow.Flash(button)
    if not button:IsVisible() then return end
    local frame = flashes[button] or MakeFlash(button)
    frame:SetFrameLevel(button:GetFrameLevel() + 9)
    frame.star:SetSize(button:GetWidth() * 1.4, button:GetHeight() * 1.4)
    frame.group:Stop()
    frame:Show()
    frame.group:Play()
end

function Glow.Flashing(button) return flashes[button] and flashes[button]:IsShown() or false end
function Glow.StopFlash(button) if flashes[button] then flashes[button]:Hide() end end

-- The glow for a buff on you, or its stacks (or your debuff on the target). In a fight an addon can't read a buff, but it may hand the
-- game a bar of its own to show from so many stacks on (an aura button's application bar): the
-- glow is that bar's child, so the game lights it and nothing here knows whether it is lit.
-- In a fight nothing under the aura button may be touched either, so the glow is always the soft
-- halo, its breathing is started by the game, and new settings wait until the fight is over.
local stacks = {} -- button -> the set of buffs looked for (from Rules.lua) -> its holder

local function DressStacks(holder, new) -- (new: as it is being made, which is allowed at any time)
    if not holder.halo or (ns.Timers.Hidden() and not new) then return end
    holder.stale = false
    local r, g, b, gold = Glow.Color()
    local grow = 0.22 + ((tonumber(ns.DB().size) or 1) - 1) * 0.5
    local x, y = holder.button:GetWidth() * grow, holder.button:GetHeight() * grow
    holder.halo:ClearAllPoints()
    holder.halo:SetPoint("TOPLEFT", holder, "TOPLEFT", -x, y)
    holder.halo:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", x, -y)
    holder.halo:SetDesaturated(not gold)
    if gold then holder.halo:SetVertexColor(1, 1, 1, 1) else holder.halo:SetVertexColor(r, g, b, 1) end
    holder.breath:SetDuration(0.7 / math.max(0.25, tonumber(ns.DB().speed) or 1))
end

local function MakeStacks(button, rule, which)
    local holder = CreateFrame("Frame", nil, button)
    holder:SetAllPoints(button)
    holder.button, holder.stale = button, true
    local count = rule.stacks or 0 -- (0: its being there is enough)
    local function Dress(aura)
        aura:EnableMouse(false) -- (clicks belong to the action button)
        aura:SetSize(1, 1)
        aura:ClearAllPoints()
        aura:SetPoint("CENTER", holder, "CENTER")
        local bar = CreateFrame("StatusBar", nil, aura)
        bar:SetAllPoints(aura)
        local halo = bar:CreateTexture(nil, "ARTWORK")
        halo:SetTexture(ALERT)
        halo:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
        halo:SetBlendMode("ADD")
        halo:SetPoint("TOPLEFT", holder, "TOPLEFT", -8, 8)
        halo:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 8, -8)
        local group = aura:CreateAnimationGroup()
        group:SetLooping("BOUNCE")
        local breath = group:CreateAnimation("Alpha")
        breath:SetTarget(halo)
        breath:SetFromAlpha(1)
        breath:SetToAlpha(0.35)
        breath:SetDuration(0.7)
        breath:SetSmoothing("IN_OUT")
        holder.halo, holder.breath = halo, breath
        DressStacks(holder, true)
        aura:SetApplicationBar(bar, { minApplications = count, maxApplications = math.max(count, 1) })
        aura:AddAuraAssignedAnimation(group)
    end
    local ok, problem = pcall(function()
        local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
        container:SetPoint("CENTER", holder, "CENTER")
        container:SetSize(1, 1)
        container:AddAuraSlot("Stacks", rule.unit == "target" and "HARMFUL|PLAYER" or "HELPFUL", { candidateFilters = { includeSpellIDs = which }, initializeFrame = Dress })
        container:SetUnit(rule.unit or "player")
        container:SetEnabled(true)
        if rule.unit == "target" then holder.follows = container end
    end)
    if not ok then Glow.stackProblem = tostring(problem) end
    return holder
end

-- Lets the game light the button while one of the buffs in the set is up with the rule's stacks,
-- or not (on). Made the first time it is asked about, best before a fight.
function Glow.Stacks(button, rule, which, on)
    local mine = stacks[button]
    if not mine then mine = {} stacks[button] = mine end
    local holder = mine[which]
    if not holder then
        holder = MakeStacks(button, rule, which)
        holder:Hide()
        mine[which] = holder
    end
    holder.wanted = on and true or false
    if holder.stale then DressStacks(holder) end -- (also while it is off: in a fight it is too late)
    if on then
        holder:SetFrameLevel(button:GetFrameLevel() + 6)
        holder:Show()
    end
end

-- Hides what this look at the button didn't ask for (all: everything)
function Glow.StacksDone(button, all)
    for _, holder in pairs(stacks[button] or {}) do
        if all or not holder.wanted then holder:Hide() end
        holder.wanted = false
    end
end

-- Another target: the game's containers are told to look again
function Glow.TargetChanged()
    for _, mine in pairs(stacks) do
        for _, holder in pairs(mine) do
            if holder.follows then holder.follows:UpdateAllAuras() end
        end
    end
end

-- Is the game watching a buff for this button? (Not: is it lit. That can't be known.)
function Glow.Watching(button)
    for _, holder in pairs(stacks[button] or {}) do
        if holder:IsShown() then return true end
    end
    return false
end

-- After a change in the settings: what is lit is drawn anew
function Glow.Refresh()
    for _, mine in pairs(stacks) do
        for _, holder in pairs(mine) do holder.stale = true end
    end
    local again = {}
    for button in pairs(lit) do again[#again + 1] = button end
    for _, button in ipairs(again) do
        Glow.Hide(button)
        Glow.Show(button)
    end
end
