# Keepglow devlog

## RESUME HERE
0.5.1 (2026-12-30): what fuzzing found (tests\fuzz.py; each find in tests\test_fuzz_finds.lua). On GitHub and CurseForge the same day (PUBLISHING.md). Not tried
in the game. New event ADDON_RESTRICTION_STATE_CHANGED, registered in a pcall. Synced to KeepUI_Glow (KeepUI 0.16.3).

2026-12-26: 0.5.0 is on CurseForge ("push keepglow as a standalone to curse. keepui needs more work"), project 1904463, waiting for a
moderator; the GitHub repo is public. How and what: PUBLISHING.md. Three pictures are up. KeepUI stays private.
Seen in the game: the test button on Bartender4's own buttons (mage, 0.5.0). Not tried: every other class's real procs.

0.5.0 (2026-12-26): every buff rule uses the game's counting in a fight (Glow.Stacks), and new rules. Offline tests only; each
class's rules need someone playing that class.
- Out of a fight: read as before, the chosen style. In a fight (Timers.Hidden): the soft halo by the game. The cast time and
  Cooldown Manager ways remain only for when the containers can't be made (Glow.stackProblem).
- A spell can have several rules now: ns.RulesFor(id) gives a list (Ambush: Remorseless and Ghostly Strike).
- rule.unit = "target": your debuff there (Winter's Chill 12579); the container is told to look again at a target change.
- Buff IDs from Forever's SpellName/SpellEffect tables and the game's cache; which talents exist from talentsforever.com.
  Searing Light's buff is 1284536, "Holy Purpose". Rapid Killing's and Boot Knife's spells were read from the class masks:
  Boot Knife cheapens every finishing move (only the two damage ones light), and whether Rapid Killing counts for Sniper Shot is unknown.
- Weighed and left out: Arcane Blast (no clear button), Clearcasting (half the bar), debuffs to keep up (Lacerate, Improved
  Scorch, Shadow Weaving, Sunder Armor, Deadly Poison: a "full" mark would suit them), Vengeance, Reckoning, Flurry, shields (nothing to press).

0.4.0 (2026-12-26): seal stacks (Rules "Seal stacks", Glow.Stacks, Engine's WatchStacks). The owner tried it in the game the same day: "glow works real well" (which seals, and whether in a fight, wasn't said).
- Talent Unsealed Wrath 1310735: each melee hit stores an echo of the active seal ON THE PLAYER, 15 s, up to 3; a hit with
  another seal spends them. Echo IDs, read from the game's own Cache\ADB\enUS\DBCache.bin (names with their record IDs; no web
  page had them): Fury 1311701, Command 1311703, Righteousness 1311704, Justice 1311705, Light 1328198, Wisdom 1328206.
- In a fight: an AuraContainer slot per button with those IDs (minus the seal's own), and a status bar given to the game with
  SetApplicationBar(minApplications = 3). The game shows the bar, our halo is its child. We never know whether it is lit.
- Nothing under the aura button may be touched while auras are hidden: so no OnShow script (the flip book styles need one),
  only the soft halo, breathing started by AddAuraAssignedAnimation. If the halo shows but doesn't breathe, look there first.
- Not sure: whether an echo at 3 lights when it should in a fight; whether two echoes can be up at once (one slot shows one).
- /keepglow report says which seal buttons are watching, and why if the container couldn't be made.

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
