# Quality Control - Factorio Mod

A Factorio mod that adds a chance for machines to upgrade in quality as they work.

## How It Works

Quality Control periodically checks which machines are working. By default, an assembler making gears has the same chance to upgrade as one making science packs. Both start at 3% per hour.

Machines can upgrade on any check. If a machine runs for an hour without an upgrade, its chance goes up to 3.6% per hour. After another hour it's 4.2%, and so on.

## Key Features

### Entity Support

The mod tracks two categories of entities with different quality management approaches:

**Primary Entities** (control.lua):
- Assembling machines, furnaces and rocket silos progress while they're working.
- Turrets progress by dealing damage. By default, 36,000 damage counts as one hour. In startup settings you can let turrets help the rest of the factory upgrade too.

**Secondary Entities** (control.lua):
- Entities whose work the mod can't measure directly
- Infrastructure: mining drills, labs, inserters, pumps, radar, roboports
- Power: electric poles, solar panels, accumulators, generators, reactors
- Defense: walls, gates
- Logic: combinators, display panels, beacons, speakers
- Space Age: lightning rods, asteroid collectors, thrusters

Secondary entities keep pace with the average production machine on their surface. Building another thousand inserters won't slow down the ones you already have. See the Technical Details section below for how this works.

### Optional infrastructure upgrades

In **Mod settings → Map**, raise a group's upgrade limit above **Common** to enable it. The following groups start disabled and use the same secondary progression as inserters.

- Belts, including underground belts, splitters, linked belts and loaders
- Pipes, including underground pipes and valves
- Storage tanks
- Regular, logistic and linked chests
- Cargo landing pads, cargo bays and unloading bays
- Train stops and signals
- Combinators (including selectors), display panels and programmable speakers
- Burner generators added by mods

Either end of an underground belt can trigger an upgrade. Factorio upgrades both ends to the higher of the rolled quality and the other end's current quality. This lets a lower-quality end catch up even when its partner is already above the belt limit. Pending player orders take priority. Tiles, flooring, rail track and land mines stay outside the upgrade system.

Enabling belts or pipes can add many entities to the processing queue. In a small Factorio 2.1.17 test, items crossed mixed-quality belts and the straight belt merged back into one internal transport line per lane after replacement. Mixed-quality pipes shared one fluid segment. Large-base performance is untested. Feedback is welcome, especially with before-and-after UPS measurements.

### Working time and crafting speed

Each machine starts its clock when tracking begins. On each visit the mod checks Factorio's **Working** status. If the machine is working, the time since the last check counts toward an upgrade. If it's idle, that time doesn't count. Recipe changes, finished products and productivity bonuses have no direct effect.

By default, an hour in the game counts as an hour of progress. Set the **Upgrade Time Multiplier** to 2 to make upgrades take twice as long, or 0.5 to cut the time in half.

```
Progress (hours) = (Elapsed ticks / 216,000) × Crafting speed multiplier / Upgrade time multiplier
```

Choose **Mod settings → Startup → Crafting Speed Scaling** to change the crafting speed multiplier. This replaces the old checkbox. The new setting starts at **None** even if you previously enabled the checkbox.

| Setting | Speed 1 | Speed 4 | Speed 64 |
| --- | ---: | ---: | ---: |
| None (default) | 1× | 1× | 1× |
| Cube root | 1× | 1.59× | 4× |
| Square root | 1× | 2× | 8× |
| Linear | 1× | 4× | 64× |

The multiplier has no cap. With scaling enabled, crafting speeds below 1 slow progression. The same multiplier affects the machine's contribution to the surface meter.

Checks use the current status and speed for the whole interval. A short burst of activity can count for the entire interval or be missed altogether. More frequent checks give a finer estimate. An existing machine starts fresh when tracking is rebuilt, with no bonus for products made before the scan.

All surfaces share one processing queue. After each full pass, the mod adds a random 0–3 game ticks to the usual wait before the next batch. This helps checks land at different points in a repeating work cycle, even in a factory that never changes. The extra ticks count toward elapsed time.

### Upgrade Chance per Hour

On each check, a working machine gets one roll. The chance to upgrade depends on how much time has passed since the last check.

For example, at 3% per hour, a check after 15 minutes gives an assembler a 0.75% chance to upgrade. At crafting speed 4 with **Square root** scaling, the same 15 minutes count as half an hour, giving it a 1.5% chance.

A roll at 100% or higher always succeeds. For a machine running steadily, changing how often it's checked leaves total progress unchanged. One large roll and several smaller rolls can still have different overall odds, especially at high rates.

### Chance Increase After Failed Attempts

The longer a machine runs without an upgrade, the better its chances get. Each failed roll increases the chance per hour in proportion to the time counted for that roll.

```
Increase = Base chance × Accumulation rate × Hours of progress since last check
```

- **None (0%)** keeps the chance constant
- **Low (20%, default)** adds 20% of the base chance per hour
- **Medium (50%)** adds 50% of the base chance per hour
- **High (100%)** adds the full base chance per hour

With the default settings, the chance goes from 3% to 3.15% per hour after 15 minutes without an upgrade. A full hour brings it to 3.6%.

### Time Increase per Quality Level

You can slow down upgrades at higher qualities by increasing the time multiplier at each level. The default of 0% keeps it the same at all levels.

```
Upgrade time multiplier = Base multiplier × (1 + Time increase)^Quality level
```

With a 50% increase, the default multiplier of 1 becomes 1.5 at uncommon and 2.25 at rare.

### Module Upgrading (Optional)

By default, only the entity itself upgrades; modules inside retain their quality. The **Module upgrades** startup setting can upgrade modules along with their host or independently.

The `change-modules-with-entity` setting has four options:

**Disabled** (Default):
- Modules keep their original quality when entities change

**Enabled**:
- Modules below the new entity quality move up one tier when entities upgrade
- Modules at or equal to the target entity quality remain unchanged

**Extra Enabled**:
- Modules are upgraded to match their host when their host's quality upgrades
- Ensures modules stay at the same quality as their host machine after upgrades

**Independent**:
- Each occupied module slot gets its own roll using the surface's secondary progression, including in production machines. Host quality and host success do not determine module chances.
- Each slot retains its own failure bonus when emptied or refilled. Empty slots earn no new progress. Modules moved between machines inherit the destination slot's bonus.
- Capped machines remain tracked so modules inserted later can upgrade. A Common machine limit disables both machine and module upgrades; other machine limits apply only to the machine.
- Secondary Progression Rate controls module progression too; zero pauses it.
- The batch budget counts the machine and every current module slot, including empty or capped slots. Each machine and all its slots finish together, so the final group can exceed the budget.
- When Quality Control upgrades a machine, bonuses survive by slot index. Only current inventory slots are processed or shown by inspection; bonuses for lost slots remain dormant and resume if those slots return. Newly gained indices start at zero.
- Ordinary machine replacements (including upgrade planners), configuration rebuilds, and the reset command may reset bonuses. Save/load preserves them. Module slots keep their bonuses but skip any progress recorded while the machine is marked for upgrade or deconstruction.

### In-Game Notifications

Every alert style has an independent per-player runtime setting. Enable any
combination, or turn them all off. Machine and independent module upgrades use
the same styles; module effects appear at the host machine.

| Style | Effect | Default |
| --- | --- | --- |
| Map Alert Icons | Map alert with the upgraded machine or module icon | On |
| Aggregate Console Alerts | Accumulated upgrade counts, reported at most every five minutes | Off |
| Colorful Upgrade Chat | Localized upgrade messages with icons and randomized rainbow-colored letters | Off |
| GPS Location Links | A clickable location link in chat that triggers a GPS map ping | Off |
| Floating Upgrade Text | Rising machine/module name and resulting quality | Off |
| Spinning Upgrade Badge | A growing quality icon that rises and continuously spins through its fade-out over 4.5 seconds | Off |
| Upgrade Bubbles | A stream of small quality icons that float upward like bubbles | On |
| Upgrade Sound | A chosen built-in sound for upgrades on the surface currently being viewed | Off |

New styles use existing game assets and drawing primitives. They fire
for every upgrade, without grouping or rate limiting. GPS alone prints only the
location link; enabling both chat and GPS adds the link to one colorful upgrade
message. Click the link to revisit the upgrade location. Factorio's native GPS
ping requires printing the link in chat.

Upgrade Sound Choice offers 58 choices: notification effects,
every vanilla speaker alarm and drum sound, and nine musical
instruments: piano, bass, lead, sawtooth, square, celesta, vibraphone, plucked
strings, and steel drum. Upgrade Instrument Note selects a note by number,
matching the programmable speaker: 1–48 for piano, 1–36 for other instruments.
Higher numbers use the instrument's highest note. The default is Piano, note 23
(D#5); the note setting does not affect alarms, drums, or other effects. All 384 vanilla speaker samples
are available, plus the confirmation sound. Existing game files are reused.

Sound must be enabled separately and only plays for upgrades on the surface you
are currently viewing, including remote view. Upgrades on the character's physical
surface are silent while you view a different surface.

Alerts go to connected players on the upgraded machine's force. World effects
are private to each recipient and appear on the upgrade's surface in world view
(including remote view), lasting 1.5 seconds; they are not deferred until seen.
Animated drawings stop when their setting is disabled or the recipient disconnects
or changes force. Flying text expires naturally and disappears on save/load.
The five-minute summary retains its existing cadence and is checked when upgrades
occur; tracking and summary totals currently cover the player force only.

### Inspection Tools

**Hotkey Inspection** (Ctrl+Shift+Q) (scripts/core.lua):
Select any tracked entity and press the hotkey to see:
- Current quality level and entity name
- Upgrade chance per hour, including any increase from failed attempts
- Time counted toward that increase
- Current upgrade speed for assemblers, furnaces and rocket silos, including those at their upgrade limit
- Progress since the last check for eligible secondary entities

Progress is shown in hours. At 2× speed, a machine makes half an hour of progress in 15 minutes.

**Console Command** (control.lua):
```
/quality-control-init
```
Rebuilds the entire tracking cache from scratch. Useful if:
- Entities aren't being tracked properly after mod updates
- You've made significant factory changes while the mod was disabled
- Debugging tracking issues

The mod also automatically reinitializes if it detects corruption in the tracking data.

## Mod Settings

- **Upgrade Time Multiplier** sets how much time the upgrade chance covers (0.001–1000 hours)
- **Upgrade Chance per Hour** sets the starting chance (0.0001%–100%)
- **Crafting Speed Scaling** chooses None, Cube root, Square root or Linear
- **Time Increase per Quality Level** slows down upgrades at higher qualities
- **Chance Increase After Failed Attempts** sets how quickly the chance goes up (None/Low/Medium/High)
- **Secondary Progression Rate** sets the pace of infrastructure upgrades relative to production machines on the same surface (0%–100,000%, changeable mid-game)
- **Batch settings** control the number of entities processed and the ticks between batches
- **Alert Settings**: Toggle console messages and/or map pings for quality changes

## Performance

A late game base doing 1,000 spm can have ~100,000 units. At the default rate of 10 units per tick, it would take about 3 minutes to check everything. Each machine uses the actual game time between its own visits, even when the queue size or batch settings change.

Some test results on an m2 mac:

- A base with 2,000spm (vanilla, not yet at promethium science) with 130,000 units was totally fine, UPS stayed steady at 60 UPS

- A base with 30,000spm (modded) was also fine: UPS stayed at about 60 (it was already fluctuating a bit before the mod, and adding it seemed about the same)

- Average milliseconds used over 100 ticks on my largest base fluctuated between 0.3ms to 0.7ms. Over those 100 ticks there was a max value of ~3ms, but I didn't notice lag spikes, and the average didn't change. I'm not sure where that small spike came from. For reference, 1 tick in the game is 16.67ms, and all game and mods share that; so the less used the better.

- Bumping up to 100 units per 1 tick had no noticeable impact.

- Bumping up to 1000 units introduced some noticeable lag, and higher values did even more so. Spreading out the units processed into large groups created lag spikes, which causes the game to stutter. So I wouldn't recommend something like 100k every 60 ticks. It's better to do fewer units more frequently.


## Technical Details: Secondary-Entity Upgrade Algorithm

This may be interesting to only a few, but here is how the upgrade system works.

The mod tracks two types of entities: primary entities (assemblers, furnaces, rocket silos, turrets) that have a way to measure their work, and secondary entities (like inserters, power poles, etc.) that don't. The goal is to keep secondary entities upgrading at about the same rate as the machines around them, so that if all assemblers work their way up to legendary then other entities will also achieve legendary at about the same time.

Each surface has a meter that tracks the progress of the *average* primary entity there. Each time the mod checks a primary entity, it divides that entity's progress since the last check by the number of contributing primary entities and adds the result to the meter. Turrets only count if **Turrets Contribute to Other Factory Upgrades** is enabled.

It works like an electricity meter. Each secondary entity remembers its last reading and uses the difference the next time it's checked.

Say you have four assemblers and only one runs for an hour. The meter advances by a quarter of an hour, so each inserter makes 15 minutes of progress. An inserter checked once that hour makes just as much progress as one checked four times, whether you have ten inserters or ten thousand.

A few consequences of this design:

- Primary entities at max quality keep contributing to the meter, so late-game infrastructure keeps progressing.
- Mostly-idle primary entities lower the surface average, slowing secondary progression - a busy factory advances its infrastructure faster than a stalled one.
- A surface with no primary entities has a frozen meter, so its secondary entities never advance: nothing is manufacturing there, so nothing improves there.
- A new secondary entity starts at the current meter reading. Adding the mod to a mature save doesn't trigger a burst of upgrades.

You can change **Secondary Progression Rate** mid-game. At 100% (the default), secondary entities keep pace with the average primary entity. Set it to 0% to pause their progress or 200% to double their speed.


## Developer Workflow

### Prerequisites

- Factorio installed on your system
- `jq` command-line tool (for parsing JSON)
- `rsync` (usually pre-installed on macOS/Linux)
- Basic shell environment (bash/zsh)

### Building and Testing

The mod includes a convenient packaging script that handles the entire build and deployment process:

```bash
./package.sh
```

This script will:
1. Read the mod name and version from `info.json`
2. Create a properly formatted zip file (`quality-control_<version>.zip`)
3. Exclude development files (.git, .DS_Store, AGENTS.md, CLAUDE.md, etc.)
4. Attempt to find your Factorio mods folder based on your OS
5. Copy the packaged mod to your mods folder (if found)

### Manual Installation

If the script can't auto-detect your mods folder, it will leave the zipped file in this mods directory. These are the folders it checks for:
- **macOS**: `~/Library/Application Support/factorio/mods/`
- **Linux**: `~/.factorio/mods/` or `~/.local/share/factorio/mods/`
- **Windows**: `%APPDATA%\Factorio\mods\`

Copy the generated zip file to the factorio mods folder to test any changes.

### Development Tips

0. Run `./validate.sh` to ensure there are no Lua issues
1. After making changes, run `./package.sh` to build and deploy
2. Restart Factorio to load the updated mod
3. Use Ctrl+Shift+Q in-game to inspect entity quality metrics

### Updating translations

The locale updater defaults to Codex CLI. Sign in with `codex login` using
ChatGPT to use your subscription, or select Claude Code after signing into it.

```bash
./update-locales.sh --dry-run          # Preview changed keys; no model calls
./update-locales.sh de fr              # Translate selected languages with Codex
./update-locales.sh --backend claude-code de fr
./update-locales.sh --backend codex --model MODEL de
```

Omit language codes to process all languages. The CLI's configured model is used
unless overridden. Copy `locale-config.example.json` to `locale-config.json`
for backend-specific models, concurrency, timeouts, or direct API access.
Explicit CLI options override configuration. Legacy `api_format` and `model`
settings remain supported; an old unscoped `sonnet` model stays associated with
Claude Code when switching to Codex. Direct APIs use separate credentials and
billing; the updater does not automatically fall back to another backend.

Both CLI backends return schema-constrained JSON. Python checks placeholders,
rich-text tags, escaped newlines, and URLs before atomically replacing each
language file. Invalid translations are retried; persistent errors leave that
language's file unchanged and make the command exit unsuccessfully. Other
languages can still succeed. Different translations of identical English text
produce review advisories without forcing rewrites. Different English strings
sharing a translation are not flagged. Direct API endpoints retain their existing JSON
prompt protocol with the same local validation.

Progress tracking still uses the last commit touching each language file.
Use `--full` to retranslate all keys or `--context "..."` to explain a change.
Review `git diff` and run `./validate.sh` after updating translations.

### Project Structure

```
quality-control/
├── control.lua          # Main entry point, event handlers, and configuration
├── data.lua             # Data stage definitions and prototypes
├── settings.lua         # Mod settings definitions
├── info.json            # Mod metadata and dependencies
├── scripts/             # Core mod logic (modular architecture)
│   ├── core.lua             # Entity tracking, quality upgrade management, and batch processing
│   ├── notifications.lua    # Notification and UI systems
│   ├── quality_selector.lua # Quality level selection logic
│   └── exclusions.lua       # Entity and surface exclusion rules
├── locale/
│   └── en/
│       └── locale.cfg  # English localization strings
├── migrations/          # Database migration scripts for version updates
├── changelog.txt       # Version history
├── package.sh          # Build and deployment script
└── README.md           # This file
```


