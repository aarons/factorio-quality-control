This mod adds a chance for machines to upgrade in quality as they work.

Quality Control checks which machines are working and awards upgrade credits based on elapsed game time. By default, an assembler making iron gears for an hour earns the same credits as one making science packs for an hour.

The mod is highly configurable and comes with sensible defaults.

## Works with the whole factory
---
Nearly all entity types are supported:

- Manufacturing: assembling machines, furnaces, rocket silos
- Producers: mining drills, agriculture towers, water pumps
- Power: electric poles, solar panels, accumulators, generators, reactors, boilers, heat pipes, power switches, lightning rods
- Combat: turrets, artillery turrets, walls, gates, radar
- Logistics: inserters, beacons, roboports
- Space Age: asteroid collectors, thrusters
- Other: labs, combinators, display panels, programmable speakers, lamps, fluid pumps

## Customization options
---
Almost all settings can be enabled/disabled or min/maxed to extreme levels. Here are the main concepts:

**Work hours per upgrade credit**
By default a working machine earns one credit per game hour. You can set the time per credit anywhere from 3.6 seconds to 1000 hours. Each check uses the machine's current status for the interval since the previous check, so short bursts can be missed or overcounted.

**Upgrade chance**
The default chance starts at 3% per credit. A quarter of a credit gives a quarter of the current chance. By default each full credit spent on failed rolls adds 0.6 percentage points to the chance per credit.

**Difficulty scaling**
Higher quality levels can optionally require more work, if you want to slow down progression at the top end.

**Module upgrades**
Should modules in an entity be able to upgrade? By default it's off, but there are several options for controlling how these behave.

**Crafting Speed Scaling**
Choose how crafting speed affects assemblers, furnaces and rocket silos in startup settings. At crafting speed 64, None (default) earns the usual rate, Cube root earns 4×, Square root earns 8× and Linear earns 64×. Scaling has no upper limit. Productivity has no direct effect.

## Copy Paste Helper
---

The factory can end up with a lot of mixed quality entities scattered about. I made a companion mod that helps with copy pasting those elements.

[Quality Gardner](https://mods.factorio.com/mod/quality-gardener)

It will update ghosts to match items available in logistic storage. It can also automatically distribute upgraded buildings if there are higher quality ones in logistic storage just laying about.

## Turrets
---

New for version 2.1.0 - turrets generate upgrades by dealing damage. The default value is calculated as 36,000 damage, the equivalent of an hour of piercing ammo production at crafting speed 1.

## Notifications
---

These are unobtrusive by default, but you can enable more bling and whimsy courtesy of a feature suggestion from Lady_Lucina - thank you for the idea!!

Default settings that are turned on:
- A silent map ping
- Quality bubbles

Other notification options:
- Instrumental and Musical notes
- An aggregated summary report
- Spinning quality badge
- and more

Examples:

![bubbles](https://github.com/aarons/factorio-quality-control/blob/main/assets/notifications/bubbles.mp4?raw=true)

![badge](https://github.com/aarons/factorio-quality-control/blob/main/assets/notifications/badge.mp4?raw=true)


## Optimized performance
---

Designed to run smoothly on massive bases. The mod processes a few machines each tick to avoid lag spikes, and includes settings (under the map tab) to tune the performance further.

Adding the mod to an existing save game may cause an initial lag spike as it scans everything. Once all the entities are scanned it will go back to normal.


## Compatibility
---

**Supported**

This works well with mods that add extra quality tiers.

**Unsupported - but still fine to use alongside**

Some modded entities don't do well with quality changes. This mod is generally safe to use along side them, but their entities are filtered out to prevent issues. There may be some that are not discovered yet.

- [Warp Drive Machine](https://mods.factorio.com/mod/Warp-Drive-Machine)
- [Quality Condenser](https://mods.factorio.com/mod/quality-condenser)
- [Realistic Reactors Reborn](https://mods.factorio.com/mod/RealisticReactorsReborn)
- [Circuit-Controlled Routers](https://mods.factorio.com/mod/router)
- [Bulk Rail Loader 2.0 Temporary Patch](https://mods.factorio.com/mod/railloader2-patch)
- [Miniloader Redux](https://mods.factorio.com/mod/miniloader-redux)

In general, this mod avoids altering hidden or indestructible entities in the game.

**Optional infrastructure upgrades**

Belts, pipes, storage tanks, chests, cargo landing pads and bays, train stops and signals, combinators, display panels, programmable speakers and burner generators start disabled. Selector combinators and display panels share the existing combinator upgrade limit. In Mod settings → Map, raise a group's upgrade limit above Common to try it. Factorio upgrades both ends of a connected underground belt together.

Mixed-quality belts and pipes haven't been tested on large bases. Tracking all those segments can increase the time between checks. Feedback is welcome!

Tiles, flooring, rail track and land mines are excluded.

## Localization
---
The localizations are AI generated. Corrections are very welcome!

Supported languages: Belarusian, Catalan, Chinese (Simplified), Chinese (Traditional), Czech, Dutch, Finnish, French, Georgian, German, Greek, Hungarian, Italian, Japanese, Kazakh, Korean, Latvian, Norwegian, Polish, Portuguese (Brazil), Portuguese (Portugal), Romanian, Russian, Spanish (Latin America), Spanish (Spain), Swedish, Thai, Turkish, Ukrainian, Vietnamese.

## Inspiration
___

This mod was inspired by a few others:

[Factory Levels](https://mods.factorio.com/mod/factory-levels)
[Experience for Buildings](https://mods.factorio.com/mod/xp-for-buildings)
[Level Up](https://mods.factorio.com/mod/levelup)
[Upgradeable Quality](https://mods.factorio.com/mod/upgradeable-quality)

