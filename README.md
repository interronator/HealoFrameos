# Healo Frameos

X-Perl style unit frames for World of Warcraft (Forever client).

## Features

- Player, pet, target, target-of-target and focus frames with health and power bars, portraits (flat or 3D), level and class badges.
- Party frames with optional pet and target mini frames, and raid frames in group columns. Tanks, then healers, then damage dealers.
- Buff and debuff icons with filters: only mine, stealable only, short buffs only, sort order.
- Debuff colour outline per debuff type on every frame.
- Incoming heal, absorb and heal-over-time bars on health bars.
- Movable player cast bar with latency zone, plus target and focus cast bars.
- Spell mana cost preview on the player power bar.
- Combo points on the target frame.
- Unit tooltip, floating combat text, action bar and stance bar layout.
- Every frame can be unlocked, dragged on a snap grid and scaled.

## Commands

| Command | What it does |
| --- | --- |
| `/muf` or `/healo` | Open the options window |
| `/muf unlock` | Unlock the frames so they can be dragged |
| `/muf lock` | Lock the frames again |
| `/muf reset` | Reset all settings for this profile |

## Installing by hand

Copy the `HealoFrameos` folder into `Interface/AddOns` of the game client and restart the game.

## Releasing

See [Docs/Releasing.md](Docs/Releasing.md).
