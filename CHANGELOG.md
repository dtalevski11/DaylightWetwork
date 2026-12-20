# Changelog

## 1.0.1

- The poison bench button works again. The stock window's drag strip covers the
  header, and the bench sat under it, so every click went to the strip instead
  of the button. It is lifted above the strip now, and has its own hover
  outline.
- The bench casts by name against your own spellbook, so a server that gives
  the poison skill its own spell is followed rather than the client's spell of
  the same name.
- Pick Lock is found in the spellbook too, instead of a hardcoded id, and keeps
  its icon when it is found that way.
- Turning off Pick Lock or Thistle Tea no longer leaves an empty button frame
  on the bar: the skin is a separate frame and was not being hidden with its
  button.
- The threat line moves freely up and down instead of sitting above or below,
  and can be set to any thickness. Zero really is flush with the buttons now;
  a gap used to be added behind the setting. Far enough down it runs through
  the middle of the icons, and it draws over them rather than behind.
- Settings and Bench both close what they opened on a second click.
- `/ww bench` reports what the bench button is armed with and what your
  spellbook holds.

## 1.0.0

First release.

- Four coating buttons: a stone and a poison per weapon, mirrored.
- Left click re-applies the last pick; right click opens a picker that applies
  on click.
- The icon shows what is on the weapon, never an unapplied pick.
- Time left under each button, bag count top left, charges bottom right.
- Fades when the weapon is bare and the bags are empty; pulses when a coating
  is low on time or charges.
- Stock window: poisons by best learned rank, every grade of stone, the rogue
  tools, eleven reagents and unopened junkboxes, with what the reagents would
  make. Collapsible sections, remembered per character.
- A threat line across the bar, growing from the middle outwards, green through
  yellow to red, full red once something has pulled. Off by default.
- A single warning tone as a hostile mob crosses into range, with trilaterated
  distance and per-creature learning, stealth kept separate. Off by default.
  Neutral mobs are ignored.
- Thistle Tea and Pick Lock buttons on the bar, both optional.
- The poison bench opens from the stock window.
- Keybindings for each hand, both poisons, both stones, tea, lockpicking and
  the stock window.
- Drag to move, with a padlock in the stock window. Positions save per
  character.
- Follows Daylight's movers and fade.
