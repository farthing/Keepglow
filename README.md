# Keepglow

A World of Warcraft: Forever addon for Bartender4. It makes a button glow when its ability is worth
pressing, and draws a timer ring round buttons for casts, debuffs, buffs and cooldowns.

- **Ready to use:** Execute, Overpower, Revenge, Hammer of Wrath, Riposte, Counterattack, Mongoose Bite.
- **Undead or demon target:** Exorcism, Holy Wrath.
- **Procs:** Infusion of Light, Shadow Trance, Decimation, Heating Up, Missile Barrage, Fingers of Frost,
  Maelstrom Weapon, Eclipse.
- Four glow styles, seven colours, speed and size. Every setting is each character's own.

`/keepglow` opens the options, `/keepglow test` lights every button for 8 seconds, `/keepglow report`
prints what it sees (for finding out why a button doesn't glow), `/keepglow size` resets the window size,
`/keepglow minimap` shows or hides the minimap button.

## Limits
In a fight Forever hides buffs and debuffs from addons. There the buff and debuff rings count from your
cast, so a resisted or early-ended effect still shows its full time, and they clear when you change target.
Procs are then seen by a shortened cast time or through the game's Cooldown Manager if you track the buff
in it; Missile Barrage, Fingers of Frost and Eclipse have only the second way.

It does not have Bartender4Enhancer's button skin, flyouts, cooldown greying or spoken alerts.

MIT licence. Credits in CREDITS.md.
