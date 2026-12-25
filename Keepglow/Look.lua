-- Keepglow: the look of its window. KeepBug's Look.lua (same author, MIT): dark, a thin black
-- edge, the blue accent, only the game's own fonts and a plain white texture.
local _, ns = ...

local P = {}
ns.Look = P

P.COLORS = {
    background = { 0.06, 0.07, 0.09 }, header = { 0.13, 0.15, 0.19 }, button = { 0.17, 0.20, 0.25 },
    buttonHover = { 0.24, 0.29, 0.36 }, border = { 0, 0, 0 }, accent = { 0.31, 0.76, 0.97 },
}
local WHITE = "Interface\\Buttons\\WHITE8x8"

function P.Skin(frame, color)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    frame:SetBackdropColor(color[1], color[2], color[3], 0.96)
    frame:SetBackdropBorderColor(P.COLORS.border[1], P.COLORS.border[2], P.COLORS.border[3], 1)
end

function P.Panel(name, parent, width, height)
    local frame = CreateFrame("Frame", name, parent, "BackdropTemplate")
    frame:SetSize(width, height)
    P.Skin(frame, P.COLORS.background)
    return frame
end

function P.FontObject() return nil end -- (the game's own fonts)

function P.Text(parent, font, text)
    local fontString = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fontString:SetText(text or "")
    return fontString
end

function P.Button(parent, text, width, height, onClick)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height)
    P.Skin(button, P.COLORS.button)
    button.label = P.Text(button, "GameFontHighlightSmall", text)
    button.label:SetPoint("CENTER")
    button:SetScript("OnClick", function(self, ...) if onClick then onClick(self, ...) end end)
    button:SetScript("OnEnter", function(self)
        local c = P.COLORS.buttonHover
        if self:IsEnabled() then self:SetBackdropColor(c[1], c[2], c[3], 0.96) end
        if self.tooltip and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.tooltip, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave", function(self)
        local c = P.COLORS.button
        self:SetBackdropColor(c[1], c[2], c[3], 0.96)
        if GameTooltip then GameTooltip:Hide() end
    end)
    button:SetScript("OnEnable", function(self) self.label:SetAlpha(1) end)
    button:SetScript("OnDisable", function(self) self.label:SetAlpha(0.35) end)
    return button
end

-- A tick box with its text to the right. onChange(checked) is called when the player clicks.
function P.Check(parent, text, onChange)
    local check = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
    check:SetSize(16, 16)
    P.Skin(check, P.COLORS.button)
    local tick = check:CreateTexture(nil, "OVERLAY")
    tick:SetPoint("TOPLEFT", 3, -3)
    tick:SetPoint("BOTTOMRIGHT", -3, 3)
    tick:SetColorTexture(P.COLORS.accent[1], P.COLORS.accent[2], P.COLORS.accent[3], 1)
    check:SetCheckedTexture(tick)
    check.label = P.Text(check, "GameFontHighlightSmall", text)
    check.label:SetPoint("LEFT", check, "RIGHT", 6, 0)
    check:SetHitRectInsets(0, -(check.label:GetStringWidth() or 0) - 8, 0, 0)
    check:SetScript("OnClick", function(self)
        if onChange then onChange(self:GetChecked() and true or false) end
    end)
    return check
end

function P.ChromeTop() return 0 end
function P.ChromeBottom() return 0 end

function P.TitleBar(window, title, onClose)
    local text = P.Text(window, "GameFontNormalLarge", title)
    text:SetPoint("TOPLEFT", 10, -10)
    local close = P.Button(window, "x", 22, 20, onClose)
    close:SetPoint("TOPRIGHT", -8, -8)
    return text, close
end

function P.Movable(frame)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
end

function P.Toplevel(frame)
    if frame.SetToplevel then frame:SetToplevel(true) end
end

-- ---------------------------------------------------------------------------------------------
-- Sizing a window with the mouse (0.3.1). Hold the RIGHT mouse button on a window's own
-- background (its title, its edges, any bare part of it) and drag: to the right or down makes
-- it bigger, to the left or up smaller. The left button still moves it. Whatever is under the
-- pointer when the button goes down keeps its own right click (an item, a button, a list).
--
--   P.Scalable(frame, spec)   spec = { get = function() return size end,
--                                      set = function(size, done) ... end, least, most }
--   get()            the size now (1 is the size the window was made at)
--   set(size, done)  take the size; done is true once, when the button is let go
--   least, most      the limits (0.6 and 1.6 when left out)
--
-- Several frames may share one spec (a window and the bare parts inside it). Not in combat.
-- One hidden frame follows the pointer for whichever window is being sized.
-- (The same code in Keepnet, Keepbag and KeepBug: same author.)
-- ---------------------------------------------------------------------------------------------
local DRAG_FOR_ONE = 400 -- how far the pointer travels, in the interface's measure, to add 1.0
local sizer, sizing

local function Pointer()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale() or 1
    if scale == 0 then scale = 1 end
    return x / scale, y / scale
end

local function StopScaling()
    local job = sizing
    if not job then return end
    sizing = nil
    if sizer then sizer:Hide() end
    job.spec.set(job.last, true)
end

local function FollowPointer()
    local job = sizing
    if not job then return end
    if (IsMouseButtonDown and not IsMouseButtonDown("RightButton")) or (InCombatLockdown and InCombatLockdown()) then
        return StopScaling()
    end
    local x, y = Pointer()
    local size = job.start + ((x - job.x) + (job.y - y)) / DRAG_FOR_ONE
    size = math.floor(size * 100 + 0.5) / 100
    size = math.max(job.spec.least, math.min(job.spec.most, size))
    if size ~= job.last then
        job.last = size
        job.spec.set(size, false)
    end
end

function P.Scalable(frame, spec)
    spec.least, spec.most = spec.least or 0.6, spec.most or 1.6
    frame:EnableMouse(true)
    frame:HookScript("OnMouseDown", function(_, button)
        if button ~= "RightButton" or sizing then return end
        if InCombatLockdown and InCombatLockdown() then return end
        if spec.locked and spec.locked() then return end
        if not sizer then
            sizer = CreateFrame("Frame")
            sizer:SetScript("OnUpdate", FollowPointer)
        end
        local x, y = Pointer()
        local now = tonumber(spec.get()) or 1
        sizing = { spec = spec, x = x, y = y, start = now, last = now }
        sizer:Show()
    end)
    frame:HookScript("OnMouseUp", function(_, button)
        if button == "RightButton" and sizing and sizing.spec == spec then StopScaling() end
    end)
end

-- Whether a window is being sized just now, and (for the tests) one look at the pointer
function P.Scaling() return sizing ~= nil end
P.ScaleFollow = FollowPointer

-- Gives a window a size and leaves its top left corner where it is on the screen: a frame's
-- place is kept in its own measure, so a new size alone would also move it
function P.ScaleInPlace(frame, size)
    local old = frame:GetScale() or 1
    if old == size then return end
    local left, top = frame:GetLeft(), frame:GetTop()
    frame:SetScale(size)
    if left and top then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / size, top * old / size)
    end
end
