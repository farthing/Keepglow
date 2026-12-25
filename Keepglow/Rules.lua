-- Keepglow: which abilities light, and when.
--
-- Forever's game data has no table of "this proc lights that button" (retail's
-- SpellActivationOverlay), so the game never tells the bars to glow. Keepglow works it out:
--   use     the ability lights while the game lets you use it (after a dodge, on a target under 20%)
--   undead  it lights while your target is undead or a demon, and it can be used
--   buff    it lights while a buff of yours is up. In a fight buffs are hidden, so then it reads
--             cast    the spell's own cast time, as a share of its longest seen: a proc that
--                     shortens the cast shows there
--             or the game's Cooldown Manager, when you track the buff in it
--   echoes  a paladin's seals (Unsealed Wrath): each melee hit stores an echo of your seal, on you,
--             up to three, and a hit with another seal spends them. At three the other seals
--             light. The game itself counts them, in a fight too: Glow.Stacks
-- The buffs, their IDs and the cast time idea come from Tylesser - Proc Glow (MIT, see CREDITS.md).
local _, ns = ...

ns.RULES = {
    { key = "Execute", class = "WARRIOR", use = true, spells = { 5308, 20658, 20660, 20661, 20662 } },
    { key = "Overpower", class = "WARRIOR", use = true, spells = { 7384, 7887, 11584, 11585 } },
    { key = "Revenge", class = "WARRIOR", use = true, spells = { 6572, 6574, 7379, 11600, 11601, 25288 } },
    { key = "Hammer of Wrath", class = "PALADIN", use = true, spells = { 24275, 24274, 24239 } },
    { key = "Exorcism", class = "PALADIN", undead = true, spells = { 879, 5614, 5615, 10312, 10313, 10314 } },
    { key = "Holy Wrath", class = "PALADIN", undead = true, spells = { 2812, 10318 } },
    { key = "Infusion of Light", class = "PALADIN", buff = { 437063 }, cast = 0.65,
        spells = { 635, 639, 647, 1026, 1042, 3472, 10328, 10329, 25292 } },
    -- (each echo's ID, and the seals that leave it; the Crusader's leaves none. IDs from the game's own data)
    { key = "Seal stacks", label = "Other seals at 3 stacks", class = "PALADIN", stacks = 3, echoes = {
        [1311704] = { 20154, 20287, 20288, 20289, 20290, 20291, 20292, 20293, 21084 }, -- Righteousness
        [1311703] = { 20375, 20915, 20918, 20919, 20920 },                             -- Command
        [1311701] = { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 },           -- Fury
        [1311705] = { 20164 },                                                         -- Justice
        [1328198] = { 20165, 20347, 20348, 20349 },                                    -- Light
        [1328206] = { 20166, 20356, 20357 },                                           -- Wisdom
    }, spells = { 21082, 20162, 20305, 20306, 20307, 20308 } },                        -- the Crusader
    { key = "Riposte", class = "ROGUE", use = true, spells = { 14251 } },
    { key = "Counterattack", class = "HUNTER", use = true, spells = { 19306, 20909, 20910 } },
    { key = "Mongoose Bite", class = "HUNTER", use = true, spells = { 1495, 14269, 14270, 14271 } },
    { key = "Shadow Trance", class = "WARLOCK", buff = { 17941 }, cast = 0.05,
        spells = { 686, 695, 705, 1088, 1106, 7641, 11659, 11660, 11661, 25307 } },
    { key = "Decimation", class = "WARLOCK", buff = { 440873 }, cast = 0.65, spells = { 6353, 17924 } },
    { key = "Heating Up", class = "MAGE", buff = { 400625 }, stacks = 3, cast = 0.3,
        spells = { 11366, 12505, 12522, 12523, 12524, 12525, 12526, 18809 } },
    { key = "Missile Barrage", class = "MAGE", buff = { 1326083, 400589, 467409 },
        spells = { 5143, 5144, 5145, 8416, 8417, 10211, 10212, 25345 } },
    { key = "Fingers of Frost", class = "MAGE", buff = { 400670, 400669 },
        spells = { 1312002, 400640, 1240044, 1240045, 1240046, 1240047 } },
    { key = "Maelstrom Weapon", class = "SHAMAN", buff = { 408505 }, stacks = 5, cast = 0.05,
        spells = { 403, 529, 548, 915, 943, 6041, 10391, 10392, 15207, 15208 } },
    { key = "Eclipse", class = "DRUID", buff = { 408255 },
        spells = { 2912, 8949, 8950, 8951, 9875, 9876, 25298 } },
}

local bySpell = {}
for _, rule in ipairs(ns.RULES) do
    for _, id in ipairs(rule.spells) do bySpell[id] = rule end
    if rule.echoes then
        rule.echoOf = {} -- seal -> its echo
        for echo, seals in pairs(rule.echoes) do
            for _, id in ipairs(seals) do bySpell[id], rule.echoOf[id] = rule, echo end
        end
    end
end

-- The rule for a spell: by its ID, else by its name (a rank these lists don't know). Only a
-- real answer is kept: early in loading the game may not have a name yet.
local byName
function ns.RuleFor(id)
    local rule = bySpell[id]
    if rule ~= nil then return rule or nil end
    local name = ns.SpellName(id)
    if not name then return nil end
    if not byName then
        local names, complete = {}, true
        for _, each in ipairs(ns.RULES) do
            local own = ns.SpellName(each.spells[1])
            if own then names[own] = each else complete = false end
        end
        if not complete then return names[name] end
        byName = names
    end
    bySpell[id] = byName[name] or false
    return byName[name]
end

-- The player's own class's abilities, for the options
function ns.ClassRules()
    local _, class = UnitClass("player")
    local list = {}
    for _, rule in ipairs(ns.RULES) do
        if rule.class == class then list[#list + 1] = rule end
    end
    return list
end
