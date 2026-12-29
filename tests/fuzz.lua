-- Keepglow under random use (tests\fuzz.py runs it, many times, each from a seed). A small world is kept
-- here: buffs, debuffs, cooldowns, a target, casts, what the game hides. Steps change it, telling the addon
-- what the game would tell it. After every step the rules are checked against that world: what lights is worked
-- out here a second time, from ns.RULES alone. A broken rule is told once per run, with the step that broke it.
local F = {}

-- A value the game keeps secret from addons: it can be handed on, and nothing else
local secrets = setmetatable({}, { __mode = "k" })
local function Refuse() error("attempt to use a secret value", 2) end
local function Secret()
    local value = setmetatable({}, { __concat = Refuse, __index = Refuse, __newindex = Refuse, __len = Refuse, __eq = Refuse, __lt = Refuse, __le = Refuse,
        __add = Refuse, __sub = Refuse, __mul = Refuse, __div = Refuse, __unm = Refuse, __mod = Refuse, __call = Refuse, __tostring = Refuse })
    secrets[value] = true
    return value
end

-- The seals, by name: the game has one name for all ranks
local RANKS = {
    ["Seal of Righteousness"] = { 20154, 20287, 20288, 20289, 20290, 20291, 20292, 20293, 21084 },
    ["Seal of Command"] = { 20375, 20915, 20918, 20919, 20920 },
    ["Seal of Fury"] = { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 },
    ["Seal of Justice"] = { 20164 }, ["Seal of Light"] = { 20165, 20347, 20348, 20349 }, ["Seal of Wisdom"] = { 20166, 20356, 20357 },
    ["Seal of the Crusader"] = { 21082, 20162, 20305, 20306, 20307, 20308 },
    ["Ambush"] = { 8676, 8724, 8725, 11267, 11268, 11269 }, ["Judgement"] = { 20271 }, ["Hammer of Justice"] = { 853, 5588, 5589 },
    ["Fireball"] = { 133, 143, 145 }, ["Renew"] = { 139, 6074, 6075 }, ["Rend"] = { 772 }, ["Blizzard"] = { 10, 6141 },
}
local ORDINARY = { 133, 143, 853, 139, 772, 10, 20271, 2 }

function F.run(load, seed, steps)
    math.randomseed(seed)
    for _ = 1, 5 do math.random() end
    local R = math.random
    local function Any(list) return list[R(#list)] end
    local function One(n) return R(n) == 1 end
    local broken, found = {}, {}
    local step, trail = "loading", {}
    local function Rule(ok, name, more)
        if ok or broken[name] then return end
        broken[name] = true
        found[#found + 1] = name .. "  [" .. step .. "] " .. tostring(more or "") .. "  after: " .. table.concat(trail, "; ", math.max(1, #trail - 6))
    end

    local plainType, plainText, plainCall = type, tostring, pcall
    function issecretvalue(value) return secrets[value] == true end
    function type(value) if secrets[value] then return "number" end return plainType(value) end
    -- What fails inside Keepglow's own pcalls would never be seen: it is a finding too
    function pcall(fn, ...)
        local results = { plainCall(fn, ...) }
        if not results[1] then
            local why = plainText(results[2])
            if why:find("^[%w]+%.lua:") and not why:find("fuzz%.lua") and not why:find("wowstub%.lua") then Rule(false, "fails unseen: " .. why:sub(1, 110)) end
        end
        return unpack(results, 1, table.maxn(results))
    end
    wipe = wipe or function(t) for key in pairs(t) do t[key] = nil end return t end

    -- -----------------------------------------------------------------------------------------
    -- The world
    -- -----------------------------------------------------------------------------------------
    local W = { auras = { player = {}, target = {} }, cool = {}, usable = {}, noMana = {}, cast = nil, gcd = 0, changed = Stub.now, target = nil, base = {},
        fight = false, hidden = false, encounter = false }
    local lateNames = One(4) and Stub.now + R(1, 4) or 0
    local noContainers = One(8) and R(2) or nil -- (1: none can be made; 2: at times one can't)
    local laggy = One(3) and 0.2 or 0           -- (after its end the game goes on calling a cooldown active for a moment)
    local throws = One(2)
    local classes = { "WARRIOR", "PALADIN", "ROGUE", "HUNTER", "PRIEST", "WARLOCK", "MAGE", "SHAMAN", "DRUID" }
    local class = Any(classes)
    local ns, names, spells

    local function Names()
        names = {}
        for index, rule in ipairs(ns.RULES) do
            for _, id in ipairs(rule.spells) do names[id] = names[id] or (rule.key .. " spell") end
        end
        for name, ids in pairs(RANKS) do for _, id in ipairs(ids) do names[id] = name end end
        names[900001], names[900002], names[900003] = "Ambush", "Execute spell", "Seal of Command" -- (ranks no list knows)
        names[2] = nil
    end

    local function Has(unit, id)
        local most
        for _, aura in ipairs(W.auras[unit]) do
            if aura.spellId == id and (unit == "player" or aura.sourceUnit == "player") then most = math.max(most or 0, aura.applications) end
        end
        return most
    end
    local function OwnCooling(id) return W.cool[id] ~= nil and (W.cool[id].ends > Stub.now or W.cool[id].ends + laggy > Stub.now) end
    -- (one the game tells of only after its end: as far as an addon can know it still runs)

    C_Secrets = { ShouldAurasBeSecret = function() return W.hidden end }
    C_ActionBar.IsUsableAction = function(slot)
        for _, button in ipairs(W.buttons or {}) do
            if button._state_action == slot then return W.usable[button.spell] or false, W.noMana[button.spell] or false end
        end
        return false, false
    end
    C_Spell = {
        GetSpellName = function(id)
            if plainType(id) ~= "number" then error("bad argument #1 to 'GetSpellName'") end
            if Stub.now < lateNames then return nil end
            return names[id]
        end,
        IsSpellUsable = function(id) return W.usable[id] or false, W.noMana[id] or false end,
        GetSpellCooldown = function(id)
            local own, short = OwnCooling(id), W.gcd > Stub.now
            local hide = W.hidden or One(5)
            return { isActive = own or short, isOnGCD = (short and not own) or (One(2) and nil or false), isEnabled = true,
                startTime = hide and Secret() or 0, duration = hide and Secret() or 0 }
        end,
        GetSpellCooldownDuration = function(id, noShort) return { ends = W.cool[id] and W.cool[id].ends or not noShort and W.gcd or 0 } end,
        GetSpellInfo = function(id) return { castTime = W.base[id] or 0, name = names[id] } end,
    }
    C_UnitAuras = { GetAuraDataByIndex = function(unit, index)
        if W.hidden then
            if throws then error("Auras cannot be accessed when secret") end
            return W.auras[unit][index] and { spellId = Secret(), name = Secret(), duration = Secret(), expirationTime = Secret(), sourceUnit = Secret(), applications = Secret() }
        end
        local at = 0
        for _, aura in ipairs(W.auras[unit]) do
            if unit == "player" or aura.sourceUnit == "player" then
                at = at + 1
                if at == index then
                    if aura.always then return { spellId = Secret(), name = Secret(), duration = Secret(), expirationTime = Secret(), sourceUnit = Secret(), applications = Secret() } end
                    return aura
                end
            end
        end
    end }
    function UnitClass() return class, class, 1 end
    function UnitExists(unit) return unit == "player" or (unit == "target" and W.target ~= nil) end
    function UnitCanAttack() return W.target ~= nil and W.target.foe end
    function UnitIsDeadOrGhost() return W.target ~= nil and W.target.dead end
    function UnitCreatureType() if W.target.secret then return Secret(), Secret() end return "?", W.target.kind end
    function UnitCastingInfo()
        local cast = W.cast
        if cast and not cast.channel then return "x", "x", 1, cast.from * 1000, cast.to * 1000, false, "g", false, cast.id end
    end
    function UnitChannelInfo()
        local cast = W.cast
        if cast and cast.channel then return "x", "x", 1, cast.from * 1000, cast.to * 1000, false, false, cast.id end
    end

    -- The action bars, and the icon library of other addons
    local bars, icons, callbacks = { buttonRegistry = {} }, nil, {}
    function bars.RegisterCallback(target, event, fn) callbacks[event] = callbacks[event] or {} callbacks[event][target] = fn end
    function bars.UnregisterCallback(target, event) if callbacks[event] then callbacks[event][target] = nil end end
    local function ButtonUpdate(button)
        W.changed = Stub.now
        for target, fn in pairs(callbacks.OnButtonUpdate or {}) do fn("OnButtonUpdate", button) end
    end
    local data = { NewDataObject = function(_, _, object) return object end }
    if One(3) then
        icons = { objects = {} }
        function icons:Register(name, object, db)
            if not object.icon then error("Can't register LDB objects without icons set!") end
            if self.objects[name] then error("Object '" .. name .. "' is already registered.") end
            self.objects[name] = { db = db, shown = not db.hide, object = object }
        end
        function icons:Show(name) self.objects[name].shown = true end
        function icons:Hide(name) self.objects[name].shown = false end
        function icons:Refresh(name) local each = self.objects[name] each.shown = not each.db.hide end
    end
    function LibStub(name)
        if name == "LibActionButton-1.0" then return bars end
        if name == "LibDataBroker-1.1" then return icons and data end
        if name == "LibDBIcon-1.0" then return icons end
    end
    C_AddOns = { IsAddOnLoaded = function(name) return W.enhancer and name == "Bartender4Enhancer" or false end, GetAddOnMetadata = function() return "1.0.0" end }
    -- The game's Cooldown Manager, asked only when the containers can't be made
    local viewer = {}
    function viewer:GetItemFrames()
        if W.viewer == 1 then return Secret() elseif W.viewer == 2 then return { { cooldownID = Secret(), isActive = Secret() }, {} } end
        local list = {}
        for index, id in ipairs(W.tracked or {}) do list[index] = { cooldownID = id, isActive = Has("player", id) ~= nil } end
        return list
    end
    BuffIconCooldownViewer = One(2) and viewer or nil
    C_CooldownViewer = { GetCooldownViewerCooldownInfo = function(id)
        return Any({ { spellID = id }, { spellID = Secret(), overrideSpellID = id }, { linkedSpellIDs = { Secret(), 5, id } } })
    end }
    local shape
    function GetMinimapShape() return shape end
    local mouseDown = false
    function IsMouseButtonDown() return mouseDown end

    -- Cooldown frames that say when they are done, and the game's own aura containers
    local plainCreate, clocks, containers = CreateFrame, {}, {}
    CreateFrame = function(kind, name, parent, template)
        if kind == "AuraContainer" and noContainers and (noContainers == 1 or One(4)) then error("no such frame type here") end
        local frame = plainCreate(kind, name, parent, template)
        if kind == "Cooldown" then
            clocks[#clocks + 1] = frame
            function frame:SetCooldownFromDurationObject(object) self.clock = object.ends end
            function frame:SetCooldown(start, length)
                Rule(plainType(start) == "number" and plainType(length) == "number" and length > 0 and length < math.huge, "a ring without a time", plainText(length))
                self.clock = nil
            end
            function frame:Clear() self.clock = nil end
        elseif kind == "AuraContainer" then
            containers[#containers + 1] = frame
            function frame:SetUnit(unit) self.unit = unit end
            function frame:SetEnabled(on) self.enabled = on end
            function frame:Look()
                self.count = nil
                for id in pairs(self.which) do
                    local count = Has(self.unit, id)
                    if count and (not self.count or count > self.count) then self.count = count end
                end
            end
            function frame:UpdateAllAuras() if self.unit and self.which then self:Look() end end
            function frame:AddAuraSlot(_, filter, options)
                Rule(filter == "HELPFUL" or filter == "HARMFUL|PLAYER", "an odd filter", filter)
                self.which = options.candidateFilters.includeSpellIDs
                local aura = plainCreate("AuraButton", nil, self)
                function aura:SetApplicationBar(bar, how) self.bar, self.how = bar, how end
                function aura:AddAuraAssignedAnimation(group) self.group = group end
                self.aura = aura
                options.initializeFrame(aura)
                -- (from now on nothing under it may be touched while auras are hidden)
                local mark
                local function Guard(object)
                    local plain = getmetatable(object).__index
                    setmetatable(object, { __index = function(self, key)
                        if W.hidden and plainType(key) == "string" and key:find("^%u") and not key:find("^Is") and not key:find("^Get") then
                            Rule(false, "touches what is the game's while auras are hidden", key)
                        end
                        return plain(self, key)
                    end })
                    for _, child in ipairs(object.children) do Guard(child) end
                end
                Guard(aura)
            end
            function frame:Lit()
                if not self:IsVisible() or not self.enabled or not self.aura then return false end
                return self.count ~= nil and self.count >= self.aura.how.minApplications
            end
        end
        return frame
    end
    -- The game's containers listen while they are in sight, and look when they come into it
    local function ContainersLook(unit)
        for _, container in ipairs(containers) do
            local seen = container:IsVisible()
            if seen and container.which and (container.unit == unit or not container.seen) then container:Look() end
            container.seen = seen
        end
    end

    -- -----------------------------------------------------------------------------------------
    -- Bartender's buttons
    -- -----------------------------------------------------------------------------------------
    local flashes, ended, testUntil = {}, {}, 0
    local function PickSpell()
        if One(12) then return nil end
        if One(4) then return Any(ORDINARY) end
        if One(15) then return Any({ 900001, 900002, 900003 }) end
        return Any(spells)
    end
    local function MakeButtons()
        W.buttons, bars.buttonRegistry, callbacks = {}, {}, {}
        for i = 1, 8 do
            local button = plainCreate("CheckButton", i == 8 and "OtherBarButton1" or "BT4Button" .. i, UIParent)
            button:SetSize(36, 36)
            button.protected = true
            button._state_type, button._state_action = "action", i
            if i % 3 == 0 then button._state_type, button._state_action = Any({ "empty", "macro", "spell" }), "0" end
            button.spell = PickSpell()
            button.since = Stub.now
            function button:GetSpellId()
                if self.odd == 1 then error("no action") elseif self.odd == 2 then return Secret() elseif self.odd == 3 then return "Fireball" end
                return self.spell
            end
            bars.buttonRegistry[button] = true
            W.buttons[i] = button
        end
    end

    local function Fresh(new)
        ns = new
        local flash, test = ns.Glow.Flash, ns.Engine.Test
        ns.Glow.Flash = function(button)
            flashes[#flashes + 1] = { button = button, at = Stub.now }
            return flash(button)
        end
        ns.Engine.Test = function(seconds)
            testUntil = Stub.now + (seconds or 8)
            return test(seconds)
        end
        local all = {}
        for _, rule in ipairs(ns.RULES) do
            for _, id in ipairs(rule.spells) do all[#all + 1] = { id, rule.class } end
            for _, ids in pairs(rule.echoes or {}) do for _, id in ipairs(ids) do all[#all + 1] = { id, rule.class } end end
        end
        spells = {}
        for _, each in ipairs(all) do if each[2] == class then spells[#spells + 1] = each[1] end end
        if One(3) then for _ = 1, 20 do spells[#spells + 1] = Any(all)[1] end end
        Names()
    end

    local function Fire(event, ...)
        W.changed = Stub.now
        local ok, why = plainCall(Stub.fire, event, ...)
        Rule(ok, "an event fails: " .. plainText(why):sub(1, 140), event)
    end

    -- Time goes on, and what ends on the way ends then
    local function Advance(seconds)
        local stop = Stub.now + seconds
        while true do
            local at, what, which = stop, nil, nil
            local function Next(time, name, thing) if time <= at then at, what, which = time, name, thing end end
            for unit, list in pairs(W.auras) do for _, aura in ipairs(list) do if aura.duration > 0 then Next(aura.expirationTime, "aura", { unit, aura }) end end end
            for id, cool in pairs(W.cool) do Next(cool.ends + laggy, "cooldown", id) end
            if W.cast then Next(W.cast.to, "cast") end
            if W.gcd > Stub.now then Next(W.gcd, "gcd") end
            for _, frame in ipairs(clocks) do if frame.clock and frame.scripts.OnCooldownDone then Next(math.max(Stub.now, frame.clock), "clock", frame) end end
            local ok, why = plainCall(Stub.advance, math.max(0, at - Stub.now))
            Rule(ok, "a timer fails: " .. plainText(why):sub(1, 140))
            if not what then break end
            if what == "aura" then
                for i = #W.auras[which[1]], 1, -1 do if W.auras[which[1]][i] == which[2] then table.remove(W.auras[which[1]], i) end end
                Fire("UNIT_AURA", which[1], {})
                ContainersLook(which[1])
            elseif what == "cooldown" then
                local cool = W.cool[which]
                W.cool[which] = nil
                ended[#ended + 1] = { id = which, from = cool.ends, at = Stub.now, began = cool.began }
                Fire("SPELL_UPDATE_COOLDOWN")
            elseif what == "gcd" then
                W.gcd = 0
                Fire("SPELL_UPDATE_COOLDOWN")
            elseif what == "clock" then
                if which.clock and which.clock <= Stub.now + 0.0001 then -- (not one given a new end on the way here)
                    which.clock = nil
                    local fine, wrong = plainCall(which.scripts.OnCooldownDone, which)
                    Rule(fine, "a cooldown's end fails: " .. plainText(wrong):sub(1, 140))
                end
            elseif what == "cast" then
                local cast = W.cast
                W.cast = nil
                Fire(cast.channel and "UNIT_SPELLCAST_CHANNEL_STOP" or "UNIT_SPELLCAST_STOP", "player", "guid", cast.id)
                if not cast.channel then F.Went(cast.id) end
            end
        end
    end

    local function RulesOf(id)
        local name, list = names[id], {}
        for _, rule in ipairs(ns.RULES) do
            local mine, byName = false, false
            for _, other in ipairs(rule.spells) do
                if other == id then mine = true end
                if name and names[other] == name then byName = true end
            end
            for _, ids in pairs(rule.echoes or {}) do for _, other in ipairs(ids) do if other == id then mine = true end end end
            if mine or (byName and id >= 900000) then list[#list + 1] = rule end
        end
        return list
    end
    local function EchoOf(rule, id)
        for echo, ids in pairs(rule.echoes) do for _, other in ipairs(ids) do if other == id then return echo end end end
    end
    -- Is a buff with this spell's name on you, or is it counted from its cast in a fight?
    local function SealOn(id)
        for _, aura in ipairs(W.auras.player) do if not aura.always and names[aura.spellId] ~= nil and names[aura.spellId] == names[id] then return true end end
        return false
    end
    local function RuleSays(rule, id)
        if KeepglowDB.off[rule.key] then return false end
        if not W.usable[id] or OwnCooling(id) then return false end
        if rule.echoes then
            if SealOn(id) then return false end
            local own = EchoOf(rule, id)
            for echo in pairs(rule.echoes) do if echo ~= own and (Has("player", echo) or 0) >= 3 then return true end end
            return false
        elseif rule.buff then
            for _, buff in ipairs(rule.buff) do
                local count = Has(rule.unit == "target" and "target" or "player", buff)
                if count and count >= (rule.stacks or 0) and (rule.unit ~= "target" or W.target) then return true end
            end
            return false
        elseif rule.undead then
            local t = W.target
            return t ~= nil and t.foe and not t.dead and not t.secret and (t.kind == 6 or t.kind == 3)
        end
        return true
    end

    -- A spell goes off: its cooldown, the short one, and what it leaves
    -- (missed: a debuff that was resisted, or a buff that went to somebody else)
    local function Drop(list, name) for i = #list, 1, -1 do if (names[list[i].spellId] or ""):find(name) then table.remove(list, i) end end end
    function F.Went(id, missed)
        W.gcd = Stub.now + 1.5
        -- (given back and hidden again by the short cooldown at once: nobody can see that one)
        for _, each in ipairs(ended) do if each.reset and Stub.now - each.at < 0.1 then each.quiet = true end end
        if One(2) then
            if W.cool[id] then ended[#ended + 1] = { id = id, from = Stub.now, at = Stub.now, began = W.cool[id].began, quiet = true } end
            W.cool[id] = { began = Stub.now, ends = Stub.now + R(20, 120) / 10 }
        end
        Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id)
        Fire("SPELL_UPDATE_COOLDOWN")
        local name, known = names[id], ns.Lengths[id]
        if not known then
            if name == "Judgement" then
                Drop(W.auras.player, "^Seal of")
                W.usable[20271], W.noMana[20271] = false, false
                Fire("UNIT_AURA", "player", {})
                ContainersLook("player")
                Fire("SPELL_UPDATE_USABLE")
                W.changed = Stub.now + 0.3 -- (the addon waits that long before it asks)
            end
            return
        end
        if W.stopped then W.unseen = true end
        W.settling = math.max(W.settling or 0, Stub.now + 1.2) -- (a ring from a cast stands for a moment, whatever the game's lists say)
        if known[2] == "g" then W.settling = math.max(W.settling, Stub.now + known[1]) return end
        local isSeal = name and name:find("^Seal of")
        if missed and not isSeal then return end
        local unit = known[2] == "h" and "target" or "player"
        if unit == "target" and not W.target then return end
        local list = W.auras[unit]
        if isSeal then Drop(list, "^Seal of") end
        for i = #list, 1, -1 do if list[i].spellId == id then table.remove(list, i) end end
        table.insert(list, { spellId = id, name = name, duration = known[1], expirationTime = Stub.now + known[1], sourceUnit = "player", applications = 0 })
        Fire("UNIT_AURA", unit, {})
        ContainersLook(unit)
    end

    -- Everything that can be put on you or the target and matters, with a few that don't
    local function Buffs()
        local good, bad = {}, {}
        for _, rule in ipairs(ns.RULES) do
            if rule.class == class or One(6) then
                for _, id in ipairs(rule.buff or {}) do local list = rule.unit == "target" and bad or good list[#list + 1] = id end
                for echo in pairs(rule.echoes or {}) do good[#good + 1] = echo end
            end
        end
        for _, id in ipairs({ 139, 139 }) do good[#good + 1] = id end
        for _, id in ipairs({ 772, 853 }) do bad[#bad + 1] = id end
        return good, bad
    end

    local WHAT = { "a buff", "a debuff", "usable", "a cooldown", "a target", "a cast", "a fight", "a page", "an action", "a click", "a command",
        "time", "a reload", "odd events", "talents", "the minimap", "a reset", "sizing",
        "off and on", "Enhancer", "an odd button", "the Cooldown Manager" }
    local function Clickable()
        local list = {}
        for _, frame in ipairs(Stub.frames) do
            if (frame.kind == "Button" or frame.kind == "CheckButton") and frame.scripts.OnClick and frame:IsVisible() and (not frame.IsEnabled or true) then list[#list + 1] = frame end
        end
        return list
    end
    local function Try(what, fn, ...)
        local ok, why = plainCall(fn, ...)
        Rule(ok, what .. " fails: " .. plainText(why):sub(1, 140))
        return ok
    end
    local function Restrict()
        -- (the game tells of it before it begins and after it has ended)
        local want = W.fight or W.encounter
        if want == W.hidden then return end
        if want then
            Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 1)
            W.hidden = true
        else
            W.hidden = false
            Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
        end
    end

    local STEPS = {
        function() -- a buff comes, grows, is refreshed or goes
            local good = Buffs()
            local id, list = Any(good), W.auras.player
            local at
            for i, aura in ipairs(list) do if aura.spellId == id then at = i end end
            if at and One(3) then
                table.remove(list, at)
            elseif at then
                list[at].applications = math.max(0, list[at].applications + R(-1, 2))
                list[at].expirationTime = Stub.now + math.max(list[at].duration, 0)
            else
                for i = #list, 1, -1 do -- (only one seal's echoes at a time)
                    if ns.RULES[8].echoes[id] and ns.RULES[8].echoes[list[i].spellId] then table.remove(list, i) end
                end
                local length = One(8) and 0 or R(10, 200) / 10
                table.insert(list, R(#list + 1), { spellId = id, name = names[id] or "buff " .. id, duration = length, expirationTime = length > 0 and Stub.now + length or 0,
                    sourceUnit = One(4) and "party1" or "player", applications = R(0, 6) })
                if One(12) then table.insert(list, 1, { spellId = 7, name = "hidden", duration = 0, expirationTime = 0, sourceUnit = "player", applications = 0, always = true }) end
            end
            Fire("UNIT_AURA", "player", {})
            ContainersLook("player")
        end,
        function()
            if not W.target then return end
            local _, bad = Buffs()
            local id, list = Any(bad), W.auras.target
            local at
            for i, aura in ipairs(list) do if aura.spellId == id then at = i end end
            if at and One(3) then table.remove(list, at)
            elseif at then
                list[at].applications = math.max(1, list[at].applications + R(-1, 2))
                list[at].expirationTime = Stub.now + list[at].duration
            else
                local length = R(10, 200) / 10
                table.insert(list, { spellId = id, name = names[id] or "debuff " .. id, duration = length, expirationTime = Stub.now + length,
                    sourceUnit = One(4) and "party1" or "player", applications = R(1, 5) })
            end
            Fire("UNIT_AURA", "target", {})
            ContainersLook("target")
        end,
        function()
            for _ = 1, R(4) do
                local id = Any(W.buttons).spell
                if id then W.usable[id], W.noMana[id] = One(4) == false, One(5) end
            end
            Fire(Any({ "ACTION_USABLE_CHANGED", "SPELL_UPDATE_USABLE" }), {})
        end,
        function() -- a spell goes off
            local id = Any(W.buttons).spell
            if id then F.Went(id, One(5)) end
        end,
        function()
            W.auras.target = {}
            W.target = not One(4) and { foe = not One(4), dead = One(6), kind = Any({ 6, 3, 7, 1, 0 }), secret = One(3) } or nil
            Fire("PLAYER_TARGET_CHANGED")
        end,
        function()
            local id = Any(W.buttons).spell
            if not id then return end
            if W.cast then
                W.cast = nil
                Fire(Any({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }), "player", "guid", id)
            else
                W.cast = { id = id, from = Stub.now, to = Stub.now + R(5, 40) / 10, channel = One(4) }
                Fire(W.cast.channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", "player", "guid", id)
            end
        end,
        function() -- a fight begins or ends; an encounter or a match hides things longer than the fight itself
            if W.fought and Stub.now - W.fought < 0.2 then return end -- (no fight is over the moment it began)
            W.fought = Stub.now
            if One(4) then W.encounter = not W.encounter Restrict() return end
            W.fight = not W.fight
            if W.fight then
                if One(2) then Restrict() end
                Fire("PLAYER_REGEN_DISABLED")
                Stub.lockdown = true
                Restrict()
            else
                Stub.lockdown = false
                if One(2) then Restrict() end
                Fire("PLAYER_REGEN_ENABLED")
                Restrict()
            end
        end,
        function() -- another page: buttons go and come, with other spells
            for _ = 1, R(4) do
                local button = Any(W.buttons)
                if One(2) then
                    button.shown = not button.shown
                    if button.shown then ButtonUpdate(button) end
                else
                    button.spell = PickSpell()
                    ButtonUpdate(button)
                end
                button.since = Stub.now
            end
            if One(2) then Fire(Any({ "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR" })) end
        end,
        function()
            local button = Any(W.buttons)
            button.spell = PickSpell()
            button.since = Stub.now
            if One(2) then ButtonUpdate(button) else Fire("ACTIONBAR_SLOT_CHANGED", button._state_action) end
        end,
        function()
            local list = Clickable()
            if #list == 0 then return SlashCmdList.KEEPGLOW("") end
            local button = Any(list)
            W.changed = Stub.now
            step = "a click on " .. plainText(button.name or button.label and button.label.text)
            Try("a click", button.Click, button, Any({ "LeftButton", "RightButton" }))
            for _, script in ipairs({ "OnEnter", "OnLeave" }) do if button.scripts[script] then Try(script, button.scripts[script], button) end end
        end,
        function()
            local word = Any({ "", "", "test", "report", "minimap", "size", " TEST ", "what", "%s", "|", "\0", ("x"):rep(5000), 5 })
            W.changed = Stub.now
            step = "/keepglow " .. plainText(word):sub(1, 20)
            if One(20) then word = nil end
            Try("a command", SlashCmdList.KEEPGLOW, word)
        end,
        function() Advance(R(0, 60) / 10) end,
        function() -- a reload, at times with saved data something has spoilt
            if One(2) then
                local spoilt = R(12)
                step = "a reload with spoilt data " .. spoilt
                local db, junk = KeepglowDB, Any({ 5, "x", true, {}, -3, 1.5, 0, 1e9 })
                if spoilt == 1 then KeepglowDB = Any({ 5, "x", true })
                elseif spoilt == 2 then db.style = junk elseif spoilt == 3 then db.color = junk elseif spoilt == 4 then db.speed = junk
                elseif spoilt == 5 then db.size = junk elseif spoilt == 6 then db.off = junk elseif spoilt == 7 then db.ringSize = junk
                elseif spoilt == 8 then db.minimap = Any({ 5, "x", { angle = "x" }, { angle = {} }, { show = 5 }, { angle = 1e9 } })
                elseif spoilt == 9 then db.ring = junk elseif spoilt == 10 then db.scale = junk
                elseif spoilt == 11 then db.glow, db.rings, db.flash = junk, junk, junk
                else for _, key in ipairs({ "style", "color", "speed", "size", "off", "ring", "minimap", "flash" }) do if One(2) then db[key] = nil end end end
                step = step .. " (" .. plainText(junk) .. ")"
            end
            W.fight, W.encounter, W.hidden, Stub.lockdown, W.cast, W.stopped = false, false, false, false, nil, false
            clocks, containers, flashes, ended, testUntil, mouseDown = {}, {}, {}, {}, 0, false
            if icons then icons.objects = {} end
            local ok = Try("loading", function() Fresh(Stub.reload()) end)
            if not ok then return "stop" end
            for _, button in ipairs(W.buttons) do button.since = Stub.now end
        end,
        function() -- events with nothing, or something odd, beside them
            local event = Any({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_AURA", "PLAYER_TARGET_CHANGED", "SPELLS_CHANGED", "UPDATE_MACROS",
                "UNIT_HEALTH", "ACTIONBAR_SLOT_CHANGED", "PLAYER_ENTERING_WORLD" })
            step = "odd " .. event
            local odd = { Secret(), "x", 0, -1, {}, false }
            if event:find("UNIT") then Fire(event, "player", Any(odd), Any(odd)) Fire(event, "player") else Fire(event, Any(odd), Any(odd)) end
        end,
        function() -- talents: a longer cast time, another class's spells are not known, a spell's length
            for _ = 1, 3 do local id = Any(spells) W.base[id] = Any({ 0, 1500, 2500, 3500 }) end
            Fire("SPELLS_CHANGED")
        end,
        function()
            W.changed = Stub.now
            shape = Any({ "ROUND", "SQUARE", "CORNER-TOPLEFT", "SIDE-LEFT", "TRICORNER-TOPLEFT", "what", 5, false })
            local mini = KeepglowMinimapButton
            Stub.cursor = { R(0, 1400), R(0, 1000) }
            if mini and mini:IsVisible() then
                Try("dragging", function()
                    mini.scripts.OnDragStart(mini)
                    if mini.scripts.OnUpdate then mini.scripts.OnUpdate(mini) end
                    if not One(6) then mini.scripts.OnDragStop(mini) end
                    mini.scripts.OnEnter(mini)
                    mini.scripts.OnLeave(mini)
                end)
            end
            if Minimap.scripts.OnSizeChanged then Try("a new minimap size", Minimap.scripts.OnSizeChanged, Minimap) end
            Try("the addon menu", Any({ Keepglow_OnAddonCompartmentClick, Keepglow_OnAddonCompartmentEnter, Keepglow_OnAddonCompartmentLeave }), nil, Any({ "LeftButton", "RightButton" }))
        end,
        function() -- something gives a spell back before its time
            for id, cool in pairs(W.cool) do
                if cool.ends <= Stub.now then break end
                W.cool[id] = nil
                ended[#ended + 1] = { id = id, from = Stub.now, at = Stub.now, began = cool.began, reset = true }
                Fire("SPELL_UPDATE_COOLDOWN")
                if W.gcd > Stub.now then ended[#ended].quiet = true end -- (told once the short one is over)
                break
            end
        end,
        function()
            local window = KeepglowWindow
            if not window or not window:IsShown() then return end
            Try("sizing", function()
                window.scripts.OnMouseDown(window, "RightButton")
                mouseDown = true
                Stub.cursor = { R(0, 1400), R(0, 1000) }
                ns.Look.ScaleFollow()
                if One(4) then window:Hide() end
                mouseDown = false
                if One(2) then window.scripts.OnMouseUp(window, "RightButton") else ns.Look.ScaleFollow() end
            end)
            Rule(not ns.Look.Scaling(), "still being sized")
        end,
        function() -- (as KeepUI does with its glow part)
            W.changed = Stub.now
            if W.stopped then Try("Start", ns.Engine.Start) else Try("Stop", ns.Engine.Stop) testUntil = 0 end
            W.stopped = not W.stopped
            for _, button in ipairs(W.buttons) do button.since = Stub.now end
        end,
        function()
            W.enhancer = not W.enhancer
            BarTimerGlowDB = Any({ false, 5, {}, { enableCastGlow = true }, { enableDotGlow = true, enableCdGlow = true }, { enableHotGlow = true } })
            Fire("SPELLS_CHANGED")
        end,
        function()
            local button = Any(W.buttons)
            button.odd = not button.odd and R(3) or nil
            button.since = Stub.now
            ButtonUpdate(button)
        end,
        function()
            W.viewer, W.tracked = R(4), {}
            for _, rule in ipairs(ns.RULES) do if rule.buff and One(2) then W.tracked[#W.tracked + 1] = Any(rule.buff) end end
            Fire("SPELLS_CHANGED")
        end,
    }
    local WEIGHTS = { 1, 1, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 7, 8, 9, 9, 10, 10, 10, 11, 12, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22 }

    -- -----------------------------------------------------------------------------------------
    local reloading = Stub.loadAddon
    names, spells = {}, { 5308 }
    Stub.loadAddon = function() MakeButtons() return reloading() end
    local globals = {}
    for key in pairs(_G) do globals[key] = true end
    local ok, why = plainCall(function()
        MakeButtons()
        Fresh(load())
        for _, button in ipairs(W.buttons) do button.spell = PickSpell() end
        Stub.fire("PLAYER_LOGIN")
        Stub.fire("PLAYER_ENTERING_WORLD")
    end)
    Rule(ok, "loading fails: " .. plainText(why):sub(1, 140))
    if not ok then steps = 0 end
    Advance(5)

    local FRAMES = 0
    for _ = 1, steps do
        local which = Any(WEIGHTS)
        step = WHAT[which]
        local done, stop = plainCall(STEPS[which])
        if not done then found[#found + 1] = "the fuzzer: " .. plainText(stop) break end
        trail[#trail + 1] = step
        if stop == "stop" then break end
        -- Long enough for one look, and a few times while something is just being cast
        Advance(One(3) and 0 or laggy + R(11, 16) / 100)
        if not One(3) then Advance(0.12) end
        if testUntil <= Stub.now and testUntil > W.changed then W.changed = testUntil end
        ContainersLook("nobody")

        -- The rules. Not in the moment between a change and the next look
        if Stub.now - W.changed > 0.11 then
            for _, button in ipairs(W.buttons) do
                local id = not button.odd and button.spell or nil
                local own = ns.Glow.IsLit(button)
                local game = false
                for _, container in ipairs(containers) do
                    if container.parent.button == button and container:Lit() then game = true end
                end
                if button.name == "OtherBarButton1" then
                    Rule(not own and not game, "another addon's button lights")
                elseif W.stopped then
                    Rule(not own and not game and not ns.Rings.Kind(button) and not ns.Glow.Flashing(button), "switched off, and something still shows")
                elseif button:IsVisible() then
                    local what = plainText(id) .. " " .. plainText(names[id]) .. (W.hidden and " hidden" or " open") .. (W.fight and " fight" or "")
                    if id and testUntil > Stub.now then
                        Rule(own, "the test leaves a button dark", what)
                    elseif not id or not KeepglowDB.glow then
                        Rule(not own and not game, "a button lights that shouldn't: " .. (id and "glow is off" or "it is empty"), what)
                    elseif Stub.now >= lateNames and not ns.Glow.stackProblem then
                        local want, seal = false, false
                        for _, rule in ipairs(RulesOf(id)) do
                            if RuleSays(rule, id) then want = true if rule.echoes then seal = true end end
                        end
                        if not W.hidden then W.unseen = nil end
                        for _, rule in ipairs(RulesOf(id)) do if rule.echoes and W.unseen then want = own or game end end -- (cast while it was off)
                        local how = own and "own" or "game"
                        if want then Rule(own or game, "a button stays dark that should light", what)
                        else Rule(not own and not game, "a button lights that should be dark, " .. how, what) end
                        Rule(not (own and game) or seal, "lit twice", what)
                        if not W.hidden then
                            local r, g, b, gold = ns.Glow.Color()
                            if gold then r, g, b = 1, 1, 1 end
                            for _, container in ipairs(containers) do
                                local halo = container.parent.button == button and container.parent.wanted ~= nil and container.parent.halo
                                local used = false
                                for _, rule in ipairs(RulesOf(id)) do for _, set in pairs(rule.watch or {}) do used = used or set == container.which and (not rule.echoes or set == rule.watch[EchoOf(rule, id) or false]) end end
                                if halo and used then
                                    Rule(halo.vertex and halo.vertex[1] == r and halo.vertex[2] == g and halo.vertex[3] == b, "the game's glow has another colour", what)
                                end
                            end
                        end
                    elseif not W.usable[id] or OwnCooling(id) then
                        Rule(not own and not game, "lights what can't be used", what)
                    end
                    if own then
                        local styles, want = {}, ({ pulse = "pulse", ants = "ants", soft = "soft" })[KeepglowDB.style] or "modern"
                        for _, child in ipairs(button.children) do if child.style and child.shown then styles[#styles + 1] = child.style end end
                        Rule(#styles == 1 and styles[1] == want, "lit in another style", table.concat(styles, " ") .. " for " .. want)
                    end
                    if ns.Glow.stackProblem and W.hidden and W.viewer and W.viewer > 2 and BuffIconCooldownViewer and id and testUntil < Stub.now and KeepglowDB.glow and Stub.now >= lateNames then
                        for _, rule in ipairs(RulesOf(id)) do
                            if rule.buff and not rule.stacks and not rule.unit and RuleSays(rule, id) then
                                local seen = false
                                for _, buff in ipairs(rule.buff) do for _, each in ipairs(W.tracked) do if each == buff and Has("player", buff) then seen = true end end end
                                if seen then Rule(own, "the Cooldown Manager's buff doesn't light", what) end
                            end
                        end
                    end
                    local ringing
                    for _, child in ipairs(button.children) do if child.kind == ns.Rings.Kind(button) and child.on then ringing = child end end
                    -- The rings, when the game hides nothing
                    if not W.hidden and Stub.now >= lateNames then
                        local kind = ns.Rings.Kind(button)
                        local Mine = function(unit)
                            if not id then return end
                            for _, aura in ipairs(W.auras[unit]) do
                                if not aura.always and (unit == "player" or aura.sourceUnit == "player") and (aura.spellId == id or (names[id] and aura.name == names[id])) and aura.duration > 0 then return true end
                            end
                        end
                        local db, expect = { rings = KeepglowDB.rings, ring = {} }, nil
                        for _, each in ipairs({ { "cast", "enableCastGlow" }, { "debuff", "enableDotGlow" }, { "buff", "enableHotGlow" }, { "cooldown", "enableCdGlow" } }) do
                            db.ring[each[1] ] = KeepglowDB.ring[each[1] ] and not (W.enhancer and plainType(BarTimerGlowDB) == "table" and BarTimerGlowDB[each[2] ])
                        end
                        if not id then expect = nil
                        elseif W.cast and W.cast.id == id and db.rings and db.ring.cast then expect = "cast"
                        elseif db.rings and db.ring.debuff and Mine("target") then expect = "debuff"
                        elseif db.rings and db.ring.buff and Mine("player") then expect = "buff"
                        elseif db.rings and db.ring.cooldown and OwnCooling(id) then expect = "cooldown" end
                        if kind ~= expect and not (W.settling and W.settling > Stub.now) then
                            Rule(false, "a wrong ring: " .. plainText(kind) .. " for " .. plainText(expect), what)
                        elseif (kind == "buff" or kind == "debuff") and ringing and not (W.settling and W.settling > Stub.now) then
                            local right = false
                            for _, aura in ipairs(W.auras[kind == "buff" and "player" or "target"]) do
                                if ringing.start and math.abs(ringing.start + ringing.length - aura.expirationTime) < 0.01 then right = true end
                            end
                            Rule(right, "a ring that ends at another time", what)
                        end
                    end
                else
                    Rule(not own or not button:IsVisible(), "never")
                end
            end
        end
        -- The samples in the window, each in its own style
        if KeepglowWindow and KeepglowWindow:IsShown() then
            for _, sample in ipairs(KeepglowWindow.samples) do
                local styles = {}
                for _, child in ipairs(sample.children) do if child.style and child.shown then styles[#styles + 1] = child.style end end
                Rule(#styles == 1 and styles[1] == sample.style, "a sample in another style", table.concat(styles, " ") .. " for " .. sample.style)
            end
        end
        -- Flashes: one for each cooldown that ended on a button that showed its spell all the while
        if KeepglowDB.flash and not W.stopped and testUntil < Stub.now - 1 then
            for i = #ended, 1, -1 do
                local each = ended[i]
                if Stub.now - each.at > 0.3 then
                    table.remove(ended, i)
                    for _, button in ipairs(W.buttons) do
                        if button.spell == each.id and button:IsVisible() and button.since < each.began and each.at - each.began > 1.5 and not each.quiet
                            and button.name ~= "OtherBarButton1" and not W.flashOff and not button.odd and not W.stopped then
                            local count = 0
                            for _, flash in ipairs(flashes) do if flash.button == button and flash.at >= each.from - 0.01 and flash.at <= each.at + 0.3 then count = count + 1 end end
                            Rule(count > 0, "no flash at a cooldown's end", plainText(each.id) .. " after " .. (each.at - each.began))
                            Rule(count < 2, "two flashes at a cooldown's end", count)
                        end
                    end
                end
            end
        else ended = {} end
        W.flashOff = not KeepglowDB.flash and Stub.now + 15 or W.flashOff and W.flashOff > Stub.now and W.flashOff or nil

        local count = 0
        for _ in pairs(ns.Timers.buffs) do count = count + 1 end
        for key in pairs(ns.Timers.debuffs) do count = count + 1 Rule(not secrets[key], "a secret used as a key") end
        Rule(count < 60, "the timers pile up", count)
        FRAMES = math.max(FRAMES, #Stub.frames)
        Rule(FRAMES < 900, "frames pile up", FRAMES)
        Rule(Stub.blocked == 0, "touches something protected in a fight")
        local mini = KeepglowMinimapButton
        if ns.MinimapButton.Kind() == "own" then Rule(mini:IsShown() == (KeepglowDB.minimap.show and true or false), "the minimap button isn't as set")
        elseif ns.MinimapButton.Kind() == "library" then Rule(icons.objects.Keepglow.shown == (KeepglowDB.minimap.show and true or false), "the library's button isn't as set") end
        for key in pairs(_G) do
            if not globals[key] and not plainText(key):find("^BT4Button") and not plainText(key):find("^OtherBar") and not plainText(key):lower():find("keepglow") and key ~= "BarTimerGlowDB" then
                Rule(false, "a stray global: " .. plainText(key))
            end
        end
        -- Can it be saved, and is it no more than settings?
        local size = 0
        local function Walk(value, depth)
            size = size + 1
            if plainType(value) == "table" and not secrets[value] then
                if depth > 6 then Rule(false, "saved data goes round in circles") return end
                for key, inner in pairs(value) do Walk(key, depth + 1) Walk(inner, depth + 1) end
            else
                Rule(plainType(value) ~= "function" and not secrets[value] and value == value and value ~= math.huge and value ~= -math.huge, "saved data can't be saved", plainText(value))
            end
        end
        Walk(KeepglowDB, 0)
        Rule(size < 200, "saved data grows", size)
        if #flashes > 200 then flashes = {} ended = {} end
    end
    pcall, type, tostring = plainCall, plainType, plainText
    return table.concat(found, "\1")
end

return F
