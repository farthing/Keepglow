r"""Writes Keepglow\Data.lua: how long each class spell's buff or debuff lasts.

    python tools\make_data.py <folder with the CSV files>

The CSVs are Forever's own tables as wago.tools exports them (https://wago.tools/db2/<Table>/csv?build=...):
SpellMisc, SpellDuration, SkillLineAbility, SkillLine, SpellName and SpellEffect. In a fight the game
hides buffs and debuffs from addons, so the rings count from the cast with these lengths.
Left out: spells whose length depends on combo points or level, and lasting ones.
"""
import csv, pathlib, sys

BUILD = "1.60.1.71427"
src = pathlib.Path(sys.argv[1])
def rows(name):
    path = src / (name + ".csv")
    if not path.exists(): path = src / (name + "_" + BUILD + ".csv")
    with open(path, encoding="utf-8") as handle: yield from csv.DictReader(handle)

lines = {r["ID"] for r in rows("SkillLine") if r["CategoryID"] == "7"}
spells = {r["Spell"] for r in rows("SkillLineAbility") if r["SkillLine"] in lines}
length = {r["ID"]: int(r["Duration"]) for r in rows("SpellDuration")
          if r["Duration"] == r["MaxDuration"] and r["DurationPerLevel"] == "0" and r["DurationPerResource"] == "0"}
names = {r["ID"]: r["Name_lang"] for r in rows("SpellName") if r["ID"] in spells}
# ImplicitTarget: who a spell's aura lands on. 6 one enemy; 15, 16, 22 with 15, 24, 28, 53, 54, 104: enemies in an area
ENEMY = {"6", "15", "16", "24", "28", "53", "54", "104"}
kind = {}
for r in rows("SpellEffect"):
    spell = r["SpellID"]
    if spell not in spells or r["DifficultyID"] != "0": continue
    if r["Effect"] == "27": kind[spell] = "g"            # on the ground (Consecration): a timer of its own
    elif r["Effect"] in ("6", "35", "128", "129") and r["EffectAura"] != "0" and kind.get(spell) != "g":
        enemy = r["ImplicitTarget_0"] in ENEMY or r["ImplicitTarget_1"] in ENEMY
        if enemy: kind[spell] = "h"
        elif spell not in kind: kind[spell] = "b"
out = {}
for r in rows("SpellMisc"):
    spell = r["SpellID"]
    ms = length.get(r["DurationIndex"], 0)
    if spell in kind and r["DifficultyID"] == "0" and 1000 <= ms <= 3600000: out[int(spell)] = (ms / 1000, kind[spell])
text = ["-- Made by tools/make_data.py from Forever " + BUILD + "'s own tables (wago.tools). Don't edit by hand.",
        "-- spell ID -> seconds its buff (b), debuff (h) or ground effect (g) lasts", "local _, ns = ...", "ns.Lengths = {"]
for spell in sorted(out):
    seconds, k = out[spell]
    text.append('    [%d] = { %g, "%s" }, -- %s' % (spell, seconds, k, names.get(str(spell), "?")))
text.append("}")
target = pathlib.Path(__file__).resolve().parent.parent / "Keepglow" / "Data.lua"
target.write_text("\n".join(text) + "\n", encoding="utf-8")
print("wrote", len(out), "spells")
