# SavedDungeons

![Tarnished Undermine Real](img/tarnished-undermine-real.png)

An addon for World of Warcraft Forever by
[TrueOsiris](https://github.com/TrueOsiris).

Which dungeons are right for your level, which bosses did you already kill
today, and where is a Tarnished Undermine Real still waiting for you?
SavedDungeons answers that when you move your mouse over its icon.

## Example

![Dungeon progress list](img/dungeon-progress.png)
![Boss progress for Stratholme: Living](img/boss-list.png)

## What you see

Move your mouse over the SavedDungeons icon, on the minimap or on Titan Panel.
A list of the dungeons for your level opens:

- **8/19** next to a dungeon means 8 of its 19 bosses are completed for you.
- Dungeon names are white with no known kills, yellow after a boss is killed,
  and grey when all counted bosses are complete.
- The coin next to it counts the Reals you collected there today, for example
  **5/11**. Dungeons without Reals have no coin.
- Both numbers are colored by Real progress: white for zero or one collected
  below 75%, yellow for more than one below 75%, orange from 75% to less than
  100%, and grey at 100%. Dungeons without Reals stay white.

Both dungeons and bosses are listed alphabetically. Move your mouse over a
dungeon and its bosses appear beside the list:

- **Orange with a skull:** you killed this boss today, or the game reports it
  completed in your current dungeon save.
- **Green:** no completed kill is known for this boss.
- **A coin:** this boss gives a Real, once a day. A number in front of the coin
  means it gives more than one.
- **A coin with a yellow tick:** you collected that Real today.

Rare and optional bosses are in the list but are not counted, so a dungeon can
be complete without them. Killing one still turns the dungeon name yellow.

Below the list you see how many Reals you carry, how many you collected today
and how long until the daily reset. The daily total counts every dungeon, also
the ones not listed for your level. When you carry the maximum, the addon tells
you, because any further Real would be lost. Your carried total is **green
below 100**, **yellow from 100 through 125**, and **red above 125**.

## Raids

At level 60, raids appear in their own **Raids** section below the dungeons:
Hyjal Summit, The Barrow Deeps and Onyxia's Lair. Their bosses come from the
game's raid saves and stay killed until the raid lockout ends, not just until
the daily reset.
Whether raid bosses give Reals is not known yet; if one does, the addon learns
it as soon as you pick one up.

## Broker bars

SavedDungeons publishes a LibDataBroker data source when a broker display
provides LibDataBroker. Displays such as Bazooka or ChocolateBar can show its
icon and today's completed-boss count for your level. Hover the item to open
the dungeon list; left-click also opens it.

## Good to know

- SavedDungeons keeps track by itself: it notices when a boss dies and when you
  pick up its Real. There is nothing to tick off or clear by hand.
- It also asks the game for your current dungeon saves when you log in or
  reload. Completed bosses reported in those saves appear automatically,
  including kills from before you installed the addon.
- On a Hardcore realm a dungeon stays locked for at least 24 hours. Bosses
  from such a save stay killed after the daily reset for as long as the game
  keeps the dungeon locked.
- A dungeon save does not say whether you actually picked up a boss's Real.
  Yellow coin ticks and the dungeon's coin count only include pickups the
  addon witnessed. Earlier coin pickups cannot be reconstructed from your
  carried total.
- Only recognizable bosses reported by the game can be imported. If a save
  has no individual boss information, it cannot fill in the boss list.
- Everything is kept per character. Dungeon progress starts over at the daily
  reset; raid progress follows the game's raid lockout.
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

## Options

Open **Options > AddOns > SavedDungeons** and tick or untick **Show minimap
icon**. It is on by default, and your choice is remembered. Titan Panel keeps
working when the minimap icon is hidden.

The reset command forgets the addon's records; it does not remove your game
saves. Those completed bosses return when the game next refreshes its saves.

## Installation

Put the addon in a folder named `SavedDungeons` inside your
`_forever_\Interface\AddOns` folder. If the game is running, type `/reload` in
chat. The installable ZIP is available on the
[GitHub releases page](https://github.com/TrueOsiris/wowf-saveddungeons/releases).

### Which release file should I use?

Starting with 1.1.22, the ZIP filenames identify their use. In the filenames
below, `x.y.z` is the release version (for example, `1.1.22`).

| Release file | Use |
|---|---|
| `SavedDungeons-x.y.z-curse.zip` | Upload this file to **CurseForge**, or use it for manual installation. |
| `SavedDungeons-vx.y.z-wowup-forever.zip` | **WowUp** installation and updates for WoW: Forever. Its contents are identical to the CurseForge ZIP. |
| `release.json` | Metadata that tells **WowUp** which ZIP to download. Keep it as a separate GitHub release asset; do not upload it to CurseForge or install it in the game. |
| `Source code (zip)` / `Source code (tar.gz)` | GitHub's automatic source archives, not the installable addon packages. |

For WowUp, select your WoW: Forever installation and use **Install from URL**
with `https://github.com/TrueOsiris/wowf-saveddungeons`. WowUp chooses the ZIP
automatically; you do not need to download the metadata yourself.

The `wowup` label is safe: the ZIP keeps the `-forever.zip` suffix for Forever
detection, and the generated `release.json` names the exact uploaded ZIP.
The `curse` label only changes the archive's filename, not the addon folder
or files inside it.

For version 1.1.21, use `SavedDungeons-1.1.21.zip` for CurseForge or manual
installation; `SavedDungeons-v1.1.21-forever.zip` is the WowUp asset.

## Patch notes

What changed in each version is in the [patch notes](patchnotes.md).

## For developers

Every change gets a new version: raise the last number of the version in
`SavedDungeons.toc` by one and describe the change in
[patchnotes.md](patchnotes.md). Tests can be run with Lua 5.1 from the addon
folder: `lua tests\SavedDungeons.spec.lua`. Each push to `main` builds and
tests an installable ZIP, available in the GitHub Actions run. When the version
changes, the tested ZIP is also published as a new release. Existing release
assets are not replaced. Each build also creates the same tested ZIP with a
`-wowup-forever.zip` filename and a WowUp `release.json`; these are included in the
Actions artifact and published alongside the standard ZIP when the version
changes.

## Credits

The boss lists and Real drops were checked against Dungeon Journal, Leatrix
Maps, Deadly Boss Mods and Method's Tarnished Undermine Real guide.
