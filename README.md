# Keepglow

A World of Warcraft: Forever addon for Bartender4. It makes a button glow when its ability is worth
pressing, flashes it when a spell comes off cooldown, and draws a timer ring round buttons for casts,
debuffs, buffs and cooldowns.

- **Ready to use:** Execute, Overpower, Revenge, Hammer of Wrath, Riposte, Counterattack, Mongoose Bite.
- **Undead or demon target:** Exorcism, Holy Wrath.
- **Procs:** Infusion of Light, Shadow Trance, Decimation, Missile Barrage, Fingers of Frost, Eclipse,
  Remorseless, Boot Knife, Ghostly Strike, Rapid Killing, Searing Light.
- **Stacks:** a paladin's other seals at 3 echoes (Unsealed Wrath), Maelstrom Weapon at 5, Heating Up at 3,
  Winter's Chill at 5 on the target.
- Four glow styles, seven colours, speed and size. Every setting is each character's own.

`/keepglow` opens the options, `/keepglow test` lights every button for 8 seconds, `/keepglow report`
prints what it sees (for finding out why a button doesn't glow), `/keepglow size` resets the window size,
`/keepglow minimap` shows or hides the minimap button.

## Limits
In a fight Forever hides buffs and debuffs from addons. There the game itself lights the procs and stacks,
always as the soft halo, and the buff and debuff rings count from your cast: a resisted or early-ended effect
still shows its full time, and they clear when you change target.

It works with Bartender4's buttons only. It does not have Bartender4Enhancer's button skin, flyouts, cooldown
greying or spoken alerts.

## Also by me

- [Keepnet](https://github.com/farthing/Keepnet): fishing with one key, a live panel and a history of every session.
- [Keepbag](https://github.com/farthing/Keepbag): all your bags in one window, with bank and guild bank windows you can look into anywhere.
- [KeepBug](https://github.com/farthing/KeepBug): catches the errors of your addons and lists them, ready to copy for a report.

MIT licence. Credits in CREDITS.md.
