Your factory has a chance to improve in quality as it works. The busier your factory is, the more opportunities it has to upgrade.

Quality Control periodically checks which machines are working. By default, an assembler making iron gears has the same chance per hour as one making science packs.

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

**Upgrade chance per hour**
Machines can upgrade on any check. By default, the chance starts at 3% per hour and goes up a little with each failed attempt. After an hour without an upgrade it's 3.6%. After two hours it's 4.2%, and so on.

**Upgrade time multiplier**
The upgrade chance normally covers one hour. You can change that to anywhere from 3.6 seconds to 1000 hours. Set this to 2 to make upgrades take twice as long, or 0.5 to cut the time in half.

**Time increase per quality level**
You can make upgrades take longer at higher quality levels if you want to slow down progression at the top end.

**Module upgrades**
Should modules in an entity be able to upgrade? By default it's off, but there are several options for controlling how these behave.

**Crafting speed scaling**
Should faster assemblers, furnaces and rocket silos upgrade more quickly? By default this is off. At crafting speed 64, Cube root speeds up upgrades by 4×, Square root by 8× and Linear by 64×.

## Copy Paste Helper
---

The factory can end up with a lot of mixed quality entities scattered about. I made a companion mod that helps with copy pasting those elements.

[Quality Gardner](https://mods.factorio.com/mod/quality-gardener)

It will update ghosts to match items available in logistic storage. It can also automatically distribute upgraded buildings if there are higher quality ones in logistic storage just laying about.

## Turrets
---

By default, turrets upgrade from factory activity on their surface, just like inserters. They can upgrade without firing, but combat alone won't advance them.

In **Mod settings → Startup → Turret Upgrade Behavior**, choose **Turrets upgrade by dealing damage** to let each turret earn upgrades from its own damage even when production stops. **Damage per Upgrade Chance** defaults to 36,000 damage for one hour of progress. Half that damage gives half the chance.

In either mode, turrets have no effect on how quickly other buildings upgrade.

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

**Optional upgrades**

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

