# Wetwork

A rogue's poisons and stones, on four buttons.

A plugin for [Daylight UI](https://daylightui.com). Wetwork does one job: keep
your weapons coated without making you dig through your bags mid-pull.

## What it does

**The bar**, read from the middle out:

```
[tea] [MH stone] [MH poison]  =  [OH poison] [OH stone] [pick]
```

The four coating buttons and the middle button are fixed. The tea and the
lockpick can be switched off, and the row stays balanced either way.

- **Left click** re-applies what you last chose for that slot.
- **Right click** opens a picker. Clicking an entry applies it there and then.
- The icon always shows **what is on the weapon**, never what you merely picked.
  A pick waiting to go on appears as a small corner inset.

**Under each button**, the time left. **On the icon**, how many you are
carrying (top left) and the charges left (bottom right, poisons only). A button
fades when the weapon is bare *and* your bags are empty of it; it pulses when a
coating is low on time or charges.

**A stock window** (`/ww stock`, or the middle button) showing what is
in your bags and what those reagents would make: poisons, every grade of stone,
Blinding Powder, Flash Powder, Thistle Tea, Thieves' Tools, reagents, and
unopened junkboxes. Read only. It buys nothing and crafts nothing.

**A threat line and a warning** (both off by default): a line above the bar
that grows from the middle outwards as something hostile closes on you, and a
single tone as it crosses into range. See below.

## The threat line and the warning

The client will not tell an addon how far away a hostile unit is. It will say
where *you* are, and answer yes or no to "is this mob within N yards". Wetwork
puts those together: each range check draws a ring around the spot you stood
on, and as you move the rings cross. Where they all agree is where the mob is,
and the distance from there is a number rather than a band.

The scale is the one Aggro Gauge measured on this server: red is the mob's
aggro radius, yellow a five yard buffer past it, green one more radius beyond
that. A same-level mob is taken to pull at about 15 yards, a yard either way
per level of difference. The line fills from the middle outwards and turns
full red once something has actually pulled.

The sound speaks once, as a mob crosses into yellow. Not once per step: the
point is "this one can see you now", which is a single fact. Backing off into
green arms it again.

It also learns. When a mob pulls you, your distance at that instant *is* its
aggro radius, so that is filed against the creature. Stealthed and unstealthed
are learned separately, because they are nothing like each other. Only pinned
distances are recorded: a guess would be worse than no figure at all.

Neutral mobs are ignored. They can be attacked but they will not start it.

`/ww range` shows what your client answers and what has been learned so far.

## Commands

| Command | Does |
|---|---|
| `/ww` | settings |
| `/ww stock` | the bag and crafting window |
| `/ww range` | what the range checks answer right now |
| `/ww forget` | forget every learned pull range |
| `/ww scan` | find coatings the catalog does not know about |
| `/ww spells` | which rogue spells were resolved |
| `/ww perf` | what the close-range warning costs per sweep |
| `/ww sounds` | play every warning sound, flagging any the client refuses |
| `/ww debug` | what each button is armed with |

## Moving things

Unlock with the padlock in the stock window header, then drag the bar by its
middle button and the window by its top. Lock it again when you are done.
Positions are saved per character.

## Keybindings

Under **Wetwork**: each hand's poison and stone, both poisons at once, both
stones at once, Thistle Tea, Pick Lock, and the stock window.

## Requirements

Daylight UI. Rogue. Everything but the settings page switches itself off on any
other class.

## Credits

Built by KillaBunny. The poison and stone data is sourced from Wowhead,
Warcraft Wiki and the WoW Forever databases; item IDs are hardcoded but icons
are read from your own client, since Forever ships different art for a few of
them.
