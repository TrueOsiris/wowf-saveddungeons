# SavedDungeons

![Tarnished Undermine Real](img/tarnished-undermine-real.png)

An addon for World of Warcraft Forever by
[TrueOsiris](https://github.com/TrueOsiris).

Which dungeons are right for your level, which bosses did you already kill
today, and where is a Tarnished Undermine Real still waiting for you?
SavedDungeons answers that when you move your mouse over its icon.

## What you see

Move your mouse over the SavedDungeons icon, on the minimap or on Titan Panel.
A list of the dungeons for your level opens:

- **8/19** next to a dungeon means you killed 8 of its 19 bosses today.
- The coin next to it counts the Reals you collected there today, for example
  **5/11**. Dungeons without Reals have no coin.

Move your mouse over a dungeon and its bosses appear beside the list:

- **Orange with a skull:** you killed this boss today.
- **Green:** this boss is still alive for you today.
- **A coin:** this boss gives a Real, once a day. A number in front of the coin
  means it gives more than one.
- **A coin with a yellow tick:** you collected that Real today.

Rare and optional bosses are in the list but are not counted, so a dungeon can
be complete without them.

Below the list you see how many Reals you carry and how long until the daily
reset. When you carry the maximum, the addon tells you, because any further
Real would be lost.

## Good to know

- SavedDungeons keeps track by itself: it notices when a boss dies and when you
  pick up its Real. There is nothing to tick off or clear by hand.
- It can only know about what happens while it is running. The game does not
  tell addons what you did earlier, so bosses you killed before installing it
  show as alive until the next daily reset.
- Everything is kept per character and starts over at the daily reset.
- If a boss gives a Real the addon did not know about, it remembers that from
  then on.

## Titan Panel

With Titan Panel installed, SavedDungeons is also a Titan plugin. Right-click
an empty spot on a Titan bar, choose **Information** and tick
**SavedDungeons**. Right-click the plugin to hide its icon or its title, or to
turn the minimap button off.

## Commands

| Command | What it does |
|---|---|
| `/saveddungeons minimap` | Shows or hides the minimap button. |
| `/saveddungeons reset` | Forgets today's kills and Reals for this character. |

You can drag the minimap button around the minimap. If a minimap addon such as
SexyMap only shows addon buttons while your mouse is over the minimap, the
SavedDungeons button does the same.

## Installation

Put the addon in a folder named `SavedDungeons` inside your
`_forever_\Interface\AddOns` folder. If the game is running, type `/reload` in
chat.

## Patch notes

What changed in each version is in the [patch notes](patchnotes.md).

## For developers

Every change gets a new version: raise the last number of the version in
`SavedDungeons.toc` by one and describe the change in
[patchnotes.md](patchnotes.md). Tests can be run with Lua 5.1 from the addon
folder: `lua tests\SavedDungeons.spec.lua`.

## Credits

The boss lists and Real drops were checked against Dungeon Journal, Leatrix
Maps, Deadly Boss Mods and Method's Tarnished Undermine Real guide.
