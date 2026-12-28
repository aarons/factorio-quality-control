# Quality Control - Factorio Mod

A Factorio mod that adds a chance for machines to upgrade in quality as they work. The harder they work, the more opportunities they get to change quality levels.

## How It Works

Quality Control periodically checks which machines are working. By default, an assembler making gears and one making science packs earn upgrade credits at the same rate while working. Each credit gives a base 3% chance to upgrade, and even a fraction of a credit gives a chance.

## Key Features

### Entity Support

The mod tracks two categories of entities with different quality management approaches:

**Primary Entities** (control.lua):
- Assembling machines, furnaces and rocket silos earn credits from sampled working time.
- Turrets earn credits from damage dealt. They contribute to surface progression only if enabled in startup settings.

**Secondary Entities** (control.lua):
- Entities that don't have a way to measure amount of work completed
- Infrastructure: mining drills, labs, inserters, pumps, radar, roboports
- Power: electric poles, solar panels, accumulators, generators, reactors
- Defense: walls, gates
- Logic: combinators, display panels, beacons, speakers
- Space Age: lightning rods, asteroid collectors, thrusters

Secondary entities advance via a per-surface progression meter: each surface keeps a running total of the upgrade credits the average primary entity there has earned, and every secondary entity earns whatever the meter added since its last visit. This keeps infrastructure upgrading at the same pace as the production machines around it, no matter how many secondary entities exist. See the Technical Details section below for how the meter works.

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

Each machine starts its clock when tracking begins. On each visit the mod checks Factorio's **Working** status. A working machine earns credit for the game ticks since its previous visit. An idle machine earns zero, and both start a new interval. Recipe changes, finished products and productivity bonuses have no direct effect.

```
Credits = (Elapsed ticks / 216,000) × Speed multiplier / Work hours per credit
```

Choose **Mod settings → Startup → Crafting Speed Scaling** to change the multiplier. This replaces the old checkbox. The new setting starts at **None** even if you previously enabled the checkbox.

| Setting | Speed 1 | Speed 4 | Speed 64 |
| --- | ---: | ---: | ---: |
| None (default) | 1× | 1× | 1× |
| Cube root | 1× | 1.59× | 4× |
| Square root | 1× | 2× | 8× |
| Linear | 1× | 4× | 64× |

The multiplier has no cap. With scaling enabled, crafting speeds below 1 slow progression. The same multiplier affects the machine's contribution to the surface meter.

Checks sample the current status and speed for the whole interval. This can miss short bursts of activity or give a brief burst credit for an entire interval. More frequent checks give a finer estimate. An existing machine starts fresh when tracking is rebuilt, with no bonus for products made before the scan.

All surfaces share one processing queue. After each full pass, the mod adds a random 0–3 game ticks to the usual wait before the next batch. This helps checks land at different points in a repeating work cycle, even in a factory that never changes. The extra ticks count toward elapsed time.

### Chance-Based Changes

Each eligible machine gets one roll per visit with positive credits. The chance is its current percentage multiplied by the credits earned on that visit. For example, at 3% per credit and one work hour per credit, a 15-minute interval gives a working speed-4 assembler a 0.75% chance with **None** or 1.5% with **Square root**.

A roll at 100% or higher always succeeds. Changing the interval preserves total credits for steady work at a constant speed. One large roll and several smaller rolls can still have different overall odds, especially at high rates.

### Chance Accumulation

Optional system to ensure fairness over time (scripts/core.lua):

After each failed quality upgrade attempt, the chance increases by:
```
New Chance = Current Chance + (Base Chance × Accumulation Rate × Credits spent)
```

Accumulation rates:
- **None (0%)**: Pure randomness, no accumulation
- **Low (20%, default)** adds 20% of the base chance per failed credit
- **Medium (50%)** adds 50% of the base chance per failed credit
- **High (100%)** adds the full base chance per failed credit

With 10% base chance, Medium accumulation and one credit per visit, the chances are
- Attempt 1: 10% chance
- Attempt 2: 15% chance (10% + 5%)
- Attempt 3: 20% chance (15% + 5%)

### Cost Scaling

The optional cost increase raises the work hours per credit at higher qualities.

```
Required Hours = Base Hours × (1 + Cost Scaling Factor)^Quality Level
```

For a 50% cost increase and 10 base hours, the costs are
- Normal → Uncommon: 10 hours
- Uncommon → Rare: 15 hours (10 × 1.5)
- Rare → Epic: 22.5 hours (10 × 1.5²)
- Epic → Legendary: 33.75 hours (10 × 1.5³)

This creates a natural progression curve where reaching legendary quality requires significant investment.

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
- Ordinary machine replacements (including upgrade planners), configuration rebuilds, and the reset command may reset bonuses. Save/load preserves them. Suspended machines retain bonuses but discard surface credits observed while marked for upgrade or deconstruction.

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
- Current chance per credit, including any failure bonus
- Current credits per game hour for assemblers, furnaces and rocket silos, including those at their upgrade limit
- Credits waiting on the surface meter for eligible secondary entities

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

All settings are configurable at game startup:

- **Work Hours per Upgrade Credit** sets the base hours per credit (0.001–1000 hours)
- **Crafting Speed Scaling** chooses None, Cube root, Square root or Linear
- **Percentage Chance of Change** sets the base chance per credit (0.0001%–100%)
- **Cost Increases per Quality Level**: Compounds the hour requirement at higher quality levels
- **Chance Accumulation Rate**: How much the chance increases after failed attempts (None/Low/Medium/High)
- **Secondary Progression Rate**: Percentage of the average primary entity's pace that secondary entities receive; changeable mid-game (0% - 100,000%)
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

Each surface has a cumulative progression meter that records the total upgrade credits the *average* primary entity on that surface has earned, ever. When a primary entity is processed, its newly earned credits divided by the surface's primary count are added to the meter. Each secondary entity remembers the meter reading from its last visit, and it works like an electricity meter: the entity earns the difference between the current reading and its last one, then updates its bookmark. Reading the meter more or less often never changes the total earned.

If four assemblers each earn 0.20 credits over an hour, each contributes 0.05 to the average. The surface meter rises from 5.00 to 5.20. An inserter visited once that hour receives 0.20 credits. An inserter visited four times receives the same total, whether the surface has ten inserters or ten thousand.

A few consequences of this design:

- Primary entities at max quality keep earning and depositing credits, so late-game infrastructure keeps progressing.
- Mostly-idle primary entities lower the surface average, slowing secondary progression - a busy factory advances its infrastructure faster than a stalled one.
- A surface with no primary entities has a frozen meter, so its secondary entities never advance: nothing is manufacturing there, so nothing improves there.
- A secondary entity placed (or first tracked) later starts its bookmark at the current meter reading, so it earns credits only from that point forward - adding the mod to a mature save doesn't trigger a burst of upgrades.

The Secondary Progression Rate runtime setting scales how much of the meter delta secondary entities receive: 100% (the default) matches the average primary entity's pace, 0% halts secondary progression, and higher values accelerate infrastructure past parity.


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


