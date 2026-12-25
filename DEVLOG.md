# Keepglow devlog

## RESUME HERE
0.3.0 (2026-12-26): the cooldown flash (Glow.Flash, Engine's Watch). The owner missed the one Bartender showed. Forever's
ActionButtonTemplate has drawBling="false" and LibActionButton leaves it so. Not simply switched on: it might flash after every
global cooldown (not checked). Spells only, not items. Offline tests only. No new files: /reload is enough.

0.2.0 (2026-12-26): the minimap button (Minimap.lua, KeepBug's adapted; right click = light the bars, my choice). Offline
tests only; a new file, so the game needs a full restart. Keepglow only: KeepUI has its own button.

0.1.1 (2026-12-26). The owner tried 0.1.0 in the game: "oh that works well". What exactly was tried wasn't said, so procs
in a fight and the options window's every setting are not confirmed. 0.1.1 only moved start-up out of the engine.

It is ALSO a part of KeepUI (`Projects\KeepUI\KeepUI_Glow`), and stays an addon of its own (owner: "keep keepglow
seperate as well"). Data, Rules, Glow, Rings, Timers and Engine are the same files in both: edit them HERE, run the tests,
then `python ..\KeepUI\tools\sync_glow.py` and KeepUI's tests. Core, Look and Options are Keepglow's own.

## Why it exists
Forever's game data has no SpellActivationOverlay table (404 for builds 71427 and 71619; retail 12.1.7 has ~955 rows),
so the game almost certainly never sends the glow events that Bartender4ModernGlowEffects waits for.
The user asked for one addon doing that job plus Bartender4Enhancer's rings, and has since dropped both.

## How it works
Core (safe reads, buttons from LibActionButton), Data (made by tools\make_data.py), Rules (what lights),
Glow (four styles), Rings (a Cooldown frame behind the button), Timers (auras, or counting from the cast
when hidden), Engine (events, one look per 0.05 s), Look, Options.
- Never hidden in a fight: IsUsableAction, IsSpellUsable, GetSpellCooldown's isActive and isOnGCD.
- Hidden: auras, cooldown times (drawn through duration objects), a target's creature type (possibly).
- Unknown until seen: whether Cooldown Manager items' isActive can be read in a fight; whether a target's
  creature type is hidden there (then Exorcism and Holy Wrath stay dark).
- Tylesser - Proc Glow (installed as ProcGlow) only looks at Blizzard's own button names, so by its code
  it never draws on Bartender's buttons.
- Not taken from Enhancer: skin, flyouts, greying, spoken alerts, hiding the Cooldown Manager, ready ring.
