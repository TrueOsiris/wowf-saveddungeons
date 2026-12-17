# Patch notes

Every change to SavedDungeons gets its own version. The last number goes up by
one each time.

## 1.1.27

- Hovering the minimap icon opens the dungeon list again, without a click.
  Since 1.1.25 it only showed a small tooltip. Broker displays now open the
  list on hover too.

## 1.1.26

- Shaper's Terrace: **Cinder**, **Bolt**, **Snowtalon** and **Vitrix** now
  drop a Real too, so the dungeon counts 10 Reals instead of 6.

## 1.1.25

- Added LibDataBroker support for broker displays, with current-level boss
  progress, a tooltip and click-to-open dungeon list.

## 1.1.24

- Ready for WoW Forever 1.60.2: the addon is marked for both 1.60.1 and 1.60.2,
  so the game no longer calls it out of date after the update.
- The Barrow Deeps now lists its hidden ninth boss, **Umbrinoth**, and counts
  him toward the raid total.
- Bosses that the game's saves name differently are now recognised, so they
  are imported as killed: Ravus and Darlissa ("Torment of the Sayaad"),
  Magmatus ("Infurnus"), The Baron ("The Butcher"), Gelihast, Arcanic Enigma
  ("Mana Elemental"), Deathless Marrow ("Deathless Guardians"), Overlord Mugg
  and War Handler Ashka, Izha'Rel and Tor'Rel ("Ravasaur Hunters"), Kirtonos,
  Ras Frostwhisper and the Sunken Temple pairs.
- Hardcore realms lock a dungeon for at least 24 hours. When your dungeon save
  lasts past the daily reset, the addon reads it again right after the reset,
  so those bosses stay killed without a reload.

## 1.1.23

- Below the list, **Reals collected today** adds up the Reals you picked up
  today in every dungeon, also those outside your level range.
- Added a separate **Raids** section for Hyjal Summit, The Barrow Deeps and
  Onyxia's Lair at level 60. Their saved bosses are read from the game's raid
  saves, also under the game's encounter names such as "Priestess of the
  Eclipse", and stay until the raid lockout ends instead of the daily reset.
  A raid boss kill asks the game for the raid save right away.

## 1.1.22

- Release ZIP filenames now identify their use: `-curse.zip` for CurseForge
  and manual installation, and `-wowup-forever.zip` for WowUp.
- The README explains each release asset and how to install through WowUp.

## 1.1.21

- GitHub releases now include a WowUp `release.json` and a WoW: Forever ZIP.
  The standard install ZIP remains unchanged.

## 1.1.20

- Dungeon boss and Real counts now change color based on the percentage of
  Reals collected: white, yellow, orange from 75%, and grey when complete.

## 1.1.19

- Updated the README with a new dungeon progress screenshot.

## 1.1.18

- Every push builds an installable ZIP and tests it before a new version is
  published. The tested ZIP is also available from the GitHub Actions run.

## 1.1.17

- Added screenshots of the dungeon and boss lists to the README.

## 1.1.16

- Dungeon names turn yellow after a boss is killed and grey when all counted
  bosses are complete.
- Dungeon and boss lists are now alphabetical.

## 0.1.5

- Added automatic GitHub releases with an installable SavedDungeons ZIP when
  the version changes.

## 0.1.4

- Added **Show minimap icon** in the game's addon options, on by default.
  It shares your choice with the Titan menu and minimap command.
- The Reals you carry now show in green below 100, yellow from 100 through
  125, and red above 125.
- Current dungeon saves are read automatically after login or reload and when
  the game updates them. Recognized completed bosses no longer start at zero
  just because you installed the addon after the run.
- Saved boss progress expires at the dungeon's reset or the daily reset,
  whichever comes first. A removed save does not erase kills witnessed today.
- Coin ticks still mean a confirmed pickup: dungeon saves do not report which
  bosses' Reals you actually collected.

## 0.1.3

- The minimap button could fail to show up when a minimap addon such as SexyMap
  is used. It is now made the same way as other addons' minimap buttons, so it
  appears among them and follows the same rules, for example showing only
  while your mouse is over the minimap.
- The tick for a Real you already collected today is now yellow instead of
  green.

## 0.1.2

First version.

- A minimap button and a Titan Panel plugin, both with the Tarnished Undermine
  Real as their icon.
- Hovering the icon lists the dungeons for your level, with the bosses you
  killed today out of the total, and the Reals you collected there today.
- Hovering a dungeon shows its bosses: killed ones in orange with a skull,
  living ones in green, and which of them give a Real.
- Rare and optional bosses are listed but not counted.
- Kills and collected Reals are noticed automatically, kept per character and
  cleared at the daily reset.
- Shows the Reals you carry, warns when you carry the maximum, and shows the
  time until the daily reset.
