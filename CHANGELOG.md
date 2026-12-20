# Changelog

## 1.0.3

### Fixed

- A weapon carrying both a stone and a poison showed each on the other's
  button. The tooltip and the client's own enchant list name coatings in
  different orders, and the two were being paired off by position. Each
  coating is now identified on its own, by its enchant icon, which belongs to
  one item and needs no list order to be right.
- Stones no longer pulse as though they were spent. A stone reports zero
  charges, which means "not counted" rather than "run out", so a zero is
  neither drawn nor warned about.

### Changed

- A button fades whenever that weapon is bare, rather than only when your bags
  are empty of the coating as well. A bright button now means a coated weapon
  and nothing else.

## 1.0.2

### Added

- **Weapon check on a pull.** A word when a fight opens on a weapon that is
  bare, nearly out of time, or nearly out of charges. It uses the same two
  thresholds the buttons use, says nothing about a coating you have no
  replacement for, and keeps quiet for twenty seconds afterwards so pulling
  three packs in a row is not three warnings about the same dagger. On by
  default, with an option to restrict it to instances and an optional tone.
- **`/ww check`** asks the same question without waiting for a fight.

### Fixed

- The in-game icon is white on a clear background, as Daylight UI expects, so
  it is tinted with the plugin colour rather than painted green on green. The
  colour icon moved to the addon list, where nothing tints it.

## 1.0.1

First public release.

### The bar

- Four coating buttons: a stone and a poison for each weapon, mirrored around
  the middle.
- Left click re-applies what you chose last for that slot. Right click opens a
  picker, and clicking an entry applies it there and then.
- The icon shows what is on the weapon. Not what you picked, not what you
  started applying and called off.
- Time left under each button, how many you are carrying on the icon, charges
  remaining beside it.
- A button pulses when its coating is nearly gone on time or on charges, and
  fades only when the weapon is bare and your bags are empty of it.
- Optional Thistle Tea and Pick Lock buttons at the ends.
- Button size, the gap inside a hand, the split between hands, and which hand
  sits on the left.

### The stock window

- Poisons by the best rank you have learned, every grade of stone paired edge
  and blunt, the rogue tools, eleven reagents and your unopened junkboxes.
- What your reagents would make, with each recipe on hover and the ingredient
  that is holding you up named.
- Sections fold away, and stay that way per character.
- Read only. It buys nothing and crafts nothing; the Bench button opens your
  poison crafting when you want to act on what you see.

### The threat line

- A line across the bar that grows from the middle outwards as something
  hostile closes on you, green through yellow to red, and full red the moment
  something pulls.
- Sits anywhere above or below the buttons, at any thickness, and can be run
  straight through the middle of the icons.
- An optional single tone as a mob crosses into range.
- Distances are measured by crossing range checks from different spots rather
  than guessed, and each creature's pull range is learned from the distance you
  were standing at when it pulled. Stealthed and unstealthed are learned apart.
- Neutral mobs are ignored.
- Both the line and the tone are off until you turn them on.

### Everything else

- Keybindings for each hand, both poisons at once, both stones at once, tea,
  lockpicking and the stock window.
- Drag to move, with a padlock in the stock window. Positions save per
  character.
- Follows your Daylight UI accent, font, movers and fade.
- Switches itself off entirely on any class but a rogue.
- Spells are read from your own spellbook rather than hardcoded, so a server
  that gives the poison skill or Pick Lock its own spell is followed.

### Commands

- `/ww` settings, `/ww stock` the stock window, `/ww check` are my weapons
  ready, `/ww range` what the range checks answer now, `/ww forget` drop every
  learned pull range, `/ww scan` find coatings the catalog does not know,
  `/ww bench` what the bench button is armed with.
