Your factory has a chance to improve in quality as it works. The busier your factory is, the more opportunities it has to upgrade.

Quality Control periodically checks which assemblers are working. By default, an assembler making iron gears has the same chance per hour as one making science packs.

The mod is highly configurable and comes with sensible defaults.

## Works with the whole factory
---
Nearly all entity types are supported:

- Manufacturing: assemblers
- Producers: mining drills, agriculture towers, water pumps
- Power: electric poles, solar panels, accumulators, generators (including fusion and modded burner generators), reactors, boilers, heat pipes, power switches, lightning rods
- Combat: turrets, artillery turrets, walls, gates, radar
- Logistics: inserters, beacons, roboports
- Space Age: asteroid collectors, thrusters
- Other: labs, combinators, display panels, programmable speakers, lamps, fluid pumps

## Upgrade settings
---
Open **Settings → Mod settings → Map** while playing to change upgrade rates immediately. To set defaults for new games, open the same tab from the main menu.

**Upgrade Chance per Hour** sets how often working entities gain quality. At the default of 3%, about 3 in 100 working entities upgrade in an hour. At 100%, most upgrade at least once. Some get several upgrades and others get none.

Higher rates shorten the average wait. At 200% an entity averages one upgrade every 30 minutes of work. At 1,000% it's one every six minutes. At the maximum of 360,000%, one second of work in a single check guarantees an upgrade. Each entity can upgrade once per check until it reaches its limit.

**Bonus after failed attempts** increases an entity's chance with each failed attempt. At a base rate of 10%, **Low (20%, default)** adds 2 percentage points per hour without an upgrade (10% → 12% → 14%). **Medium (50%)** adds 5 points and **High (100%)** adds 10. **None** keeps the chance constant and the entity keeps trying. An upgrade resets the chance to the base rate.

**Upgrade Cost Scaling** controls how quality affects the work needed for the next upgrade. **Upgrade Cost Increase** sets the size of the increase, from 10% to 1,000%.

With **Upgrade Cost Increase** set to **50%**, compare the time needed to match 20 minutes of work at Normal quality, assuming equal crafting speeds.

- **None (default)** keeps every level at 20 minutes.
- **Linear** adds 10 minutes per level. Uncommon takes 30 minutes and Rare takes 40.
- **Compounding** adds half of the previous level's time. Uncommon takes 30 minutes and Rare takes 45.

**Crafting Speed Impact** lets faster assemblers earn upgrades sooner. Leave it on **None (default)** for a consistent pace, especially late in the game. At crafting speed 64, **Cube root** gives 4× progress, **Square root** gives 8× and **Linear** gives 64×.

**Module upgrades** lets modules upgrade with their host or independently. Modules keep their quality by default.

## Updating an existing save
---
Quality Control 3.0 moves all Startup options to the **Map** tab. Saving these choices with each map makes it easier to preserve them when options change. Existing saves keep their module mode, hidden quality choices, turret settings and upgrade limits.

The mod automatically converts your old chance and earned bonuses to hourly rates. For example, 6% over two hours becomes 3% per hour. Independent module slots keep their converted bonuses too.

Old upgrade costs below 10% convert to **None**. Costs of 10% or more keep **Compounding** and round down to the nearest **Upgrade Cost Increase** preset. For example, 350% becomes **200%**. The old crafting speed checkbox becomes **Linear** when enabled and **None** when disabled.

## Copy Paste Helper
---

The factory can end up with a lot of mixed quality entities scattered about. I made a companion mod that helps with copy pasting those elements.

[Quality Gardner](https://mods.factorio.com/mod/quality-gardener)

It will update ghosts to match items available in logistic storage. It can also automatically distribute upgraded buildings if there are higher quality ones in logistic storage just laying about.

## Turrets
---

In **Mod settings → Map → Turret Upgrade Behavior**, choose **Factory activity** or **Damage**. New games default to **Factory activity**, so turrets can upgrade without firing as assemblers work on the same surface.

Saves that used damage keep **Damage**, so each turret earns upgrades from its own damage even when production stops. Set **Damage per Upgrade Chance** in the Map tab. The default is 36,000 damage for one hour of progress. Changes apply to new damage.

Combat no longer advances other entities, even if **Turrets Contribute Credits** was enabled. The old **Secondary Progression Rate** setting is gone, so a previous value of 0% no longer pauses infrastructure upgrades while the factory is working.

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

Designed to run smoothly on massive bases. The mod processes a few entities each tick to avoid lag spikes, and includes settings (under the map tab) to tune the performance further.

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

Belts, pipes, storage tanks, chests, cargo landing pads and bays, train stops and signals, combinators, display panels and programmable speakers start disabled. Selector combinators and display panels share the existing combinator upgrade limit. In Mod settings → Map, raise a group's upgrade limit above Common to try it. Factorio upgrades both ends of a connected underground belt together.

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

