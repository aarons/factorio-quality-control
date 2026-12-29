# Quality Control - Factorio Mod

Your factory has a chance to improve in quality as it works. The busier your factory is, the more opportunities it has to upgrade.

## How It Works

Quality Control periodically checks which assemblers are working. An assembler making gears starts with the same chance to upgrade as one making science packs. At the default rate of 3% per hour, about 3 in 100 working entities gain quality in the first hour.

Every failed attempt improves an entity's chances by default. A successful upgrade resets its chance to the base rate.

## Upgrade settings

Open **Settings → Mod settings → Map** while playing to adjust the current save. Changes take effect immediately. To set defaults for future games, open the same tab from the main menu.

| Setting | Default | Allowed values |
| --- | --- | --- |
| Upgrade Chance per Hour | 3% | 0.0000001%–360,000% |
| Bonus after failed attempts | Low (20%) | None (0%), Low (20%), Medium (50%), High (100%) |
| Upgrade Cost Scaling | None | None, Linear, Compounding |
| Upgrade Cost Increase | 50% | 10%, 20%, 50%, 100%, 200%, 500%, 1,000% |
| Crafting Speed Impact | None | None, Cube root, Square root, Linear |

### Upgrade Chance per Hour

This sets how often working entities gain quality. Each entity gets a chance to upgrade on every check. The longer it has worked since its last check, the higher the chance.

- **100%** averages one upgrade per hour of work. Most entities upgrade at least once in an hour. Some upgrade several times and some go the whole hour without an upgrade.
- **200%** averages two upgrades per hour, or one every 30 minutes.
- **1,000%** averages ten per hour, or one every six minutes.
- **360,000%** gives a guaranteed upgrade on a check covering one second of work.

These base rates describe entities working at normal speed before bonuses, upgrade cost scaling and quality limits. Each check can trigger at most one upgrade, so infrequent checks limit how fast entities can upgrade.

Changing the base chance preserves earned bonuses. Raise the base from 10% to 20% and an entity with a bonus of 2 percentage points goes from 12% to 22%.

### Bonus after failed attempts

Each failed attempt adds a bonus to the entity's hourly chance. The bonus grows as the entity works and resets when it upgrades. Here's how the chance changes for an entity starting at 10% over two hours without an upgrade.

- **None** keeps the current chance constant, including any bonus already earned. Upgrade attempts continue.
- **Low (20%, default)** adds 20% of 10%, or 2 percentage points per hour (10% → 12% → 14%).
- **Medium (50%)** adds 5 points per hour (10% → 15% → 20%).
- **High (100%)** adds 10 points per hour (10% → 20% → 30%).

```
Increase = Base chance × Accumulation rate × Hours of progress since last check
```

### Upgrade costs by quality level

**Upgrade Cost Scaling** controls how an entity's current quality affects the work it needs for its next upgrade. **Upgrade Cost Increase** sets the percentage. You can switch scaling to **None** without losing that percentage.

With **Upgrade Cost Increase** set to **50%**, compare how long assemblers at the same speed take to match 20 minutes of upgrade progress at Normal quality.

| Scaling | How it works | Normal | Uncommon | Rare |
| --- | --- | ---: | ---: | ---: |
| None (default) | Ignores Upgrade Cost Increase | 20 min | 20 min | 20 min |
| Linear | Adds 50% of the time at Normal for each level | 20 min | 30 min | 40 min |
| Compounding | Adds 50% of the previous level's time | 20 min | 30 min | 45 min |

The difference shows up at Rare. **Linear** adds another 10 minutes, half of 20. **Compounding** adds 15 minutes, half of 30. Upgrades still depend on chance.

Scaling applies directly to assemblers and to turrets that progress by dealing damage. Other entities and independent modules share the average progress of the assemblers on their surface.

### Crafting Speed Impact

Choose how crafting speed affects upgrades for assemblers. Late-game speed bonuses can make upgrades happen very quickly. Leave this on **None** for a consistent pace.

- **None (default)** ignores crafting speed.
- **Cube root** turns crafting speed 64 into 4× upgrade progress.
- **Square root** turns crafting speed 64 into 8× upgrade progress.
- **Linear** multiplies progress directly by crafting speed. At speed 64, upgrades progress 64× as fast.

The multiplier has no cap. With scaling enabled, crafting speeds below 1 slow progression. Speed scaling also affects upgrades for other entities on the same surface.

### How checks work

Each entity starts its clock when tracking begins. On each visit the mod checks Factorio's **Working** status. If the entity is working, the time since the last check counts toward an upgrade. If it's idle, that time doesn't count. Recipe changes, finished products and productivity bonuses have no direct effect.

```
Progress (hours) = (Elapsed ticks / 216,000) × Crafting speed multiplier / Upgrade cost multiplier
```

Checks use the current status and speed for the whole interval. A short burst of activity can count for the entire interval or be missed altogether. More frequent checks give a finer estimate. When tracking is rebuilt, the clock restarts at the current time. Past production gives no extra roll.

All surfaces share one processing queue. After each full pass, the mod adds a random 0–3 game ticks to the usual wait before the next batch. This helps checks land at different points in a repeating work cycle, even in a factory that never changes. The extra ticks count toward elapsed time.

### Updating an existing save

Quality Control 3.0 moves all player-facing Startup settings to **Map**. This lets the mod save your choices with the map and carry them forward when options change. Your existing save keeps its module mode, hidden quality choices, turret damage threshold and upgrade limits.

Quality Control converts your previous settings automatically, once per save. It divides your old percentage by the number of hours it covered. The same calculation applies to bonuses on tracked entities and independent module slots, including empty and dormant slots.

For example, an entity set to 6% every two hours starts at 3% per hour. If it had reached 7.2%, it now has 3.6% per hour.

Old upgrade costs below 10% convert to **None**. Costs of 10% or more keep **Compounding** and round down to the nearest **Upgrade Cost Increase** preset. For example, 350% becomes **200%**. The old crafting speed checkbox becomes **Linear** if enabled or **None** if disabled.

For saves from before the checkbox, the mod matches how those versions counted work. Versions that counted finished recipes use **Linear**. The version that stored the interval in minutes uses **None** and converts that interval once during import. For example, 180 minutes counts as three hours. Very early saves without stored settings use the selected Map defaults.

Each existing player gets a one-time message about the new Map settings, including players who reconnect later. New games and first-time installations use your selected Map defaults.

## Key Features

### Entity Support

- Manufacturing: assemblers
- Infrastructure: mining drills, labs, inserters, pumps, radar, roboports
- Power: electric poles, solar panels, accumulators, generators (including fusion and modded burner generators), reactors
- Defense: turrets, walls, gates
- Logic: combinators, display panels, beacons, speakers
- Space Age: lightning rods, asteroid collectors, thrusters

Assemblers make progress while they're working. Entities like inserters and power poles upgrade as those assemblers work on the same surface. Building another thousand inserters won't slow down the ones you already have.

### Turrets

Choose **Mod settings → Map → Turret Upgrade Behavior** while playing.

- **Factory activity** is the default for new games. Turrets progress just like inserters, even when they aren't firing. If production stops on their surface, combat alone won't advance them.
- **Damage** lets each turret earn upgrades from its own damage, even when the factory is idle. **Damage per Upgrade Chance** is on the Map tab and defaults to 36,000 damage for one hour of progress. Changing the threshold only affects new damage.

Saves that used damage keep **Damage**, even if **Turrets Contribute Credits** was off. Switching modes keeps the earned bonus and counts only new activity. Existing turret upgrade limits and custom damage thresholds still apply.

Combat no longer advances other entities. The old **Secondary Progression Rate** setting is gone, so a previous value of 0% no longer pauses infrastructure upgrades when production is active.

### Optional upgrades

In **Mod settings → Map**, raise a group's upgrade limit above **Common** to enable it. The following groups start disabled and upgrade from factory activity just like inserters.

- Belts, including underground belts, splitters, linked belts and loaders
- Pipes, including underground pipes and valves
- Storage tanks
- Regular, logistic and linked chests
- Cargo landing pads, cargo bays and unloading bays
- Train stops and signals
- Combinators (including selectors), display panels and programmable speakers

Either end of an underground belt can trigger an upgrade. Factorio upgrades both ends to the higher of the rolled quality and the other end's current quality. This lets a lower-quality end catch up even when its partner is already above the belt limit. Pending player orders take priority. Tiles, flooring, rail track and land mines stay outside the upgrade system.

Enabling belts or pipes can add many entities to the processing queue. In a small Factorio 2.1.17 test, items crossed mixed-quality belts and the straight belt merged back into one internal transport line per lane after replacement. Mixed-quality pipes shared one fluid segment. Large-base performance is untested. Feedback is welcome, especially with before-and-after UPS measurements.

### Module Upgrading (Optional)

Modules keep their quality by default. Choose **Mod settings → Map → Module upgrades** to have them upgrade with their host or independently.

The `change-modules-with-entity` setting has four options:

**Disabled** (Default):
- Modules keep their original quality when entities change

**Enabled**:
- Modules below the new entity quality move up one tier when entities upgrade
- Modules at or equal to the target entity quality remain unchanged

**Extra Enabled**:
- Modules are upgraded to match their host when their host's quality upgrades
- Ensures modules stay at the same quality as their host after upgrades

**Independent**:
- Each occupied module slot gets its own roll based on factory activity on the same surface. This also applies to modules in assemblers. Host quality and host success do not determine module chances.
- Each slot retains its own failure bonus when emptied or refilled. Empty slots earn no new progress. Modules moved between entities inherit the destination slot's bonus.
- Capped entities remain tracked so modules inserted later can upgrade. Setting the entity’s limit to Common disables upgrades for both the entity and its modules. Other limits apply only to the entity.
- The batch budget counts the entity and every current module slot, including empty or capped slots. Each entity and all its slots finish together, so the final group can exceed the budget.
- When Quality Control upgrades an entity, bonuses survive by slot index. Only current inventory slots are processed or shown by inspection; bonuses for lost slots remain dormant and resume if those slots return. Newly gained indices start at zero.
- Turning Independent mode off pauses slot bonuses, even on entities at their quality limit. Turning it back on resumes those bonuses and counts only new work.
- Saving, loading and configuration changes preserve bonuses on entities that stay tracked. Replacing an entity with an upgrade planner can reset them. Module slots keep their bonuses but skip any progress recorded while the entity is marked for upgrade or deconstruction.

### In-Game Notifications

Every alert style has an independent per-player runtime setting. Enable any
combination, or turn them all off. Entity and independent module upgrades use
the same styles; module effects appear at the host.

| Style | Effect | Default |
| --- | --- | --- |
| Map Alert Icons | Map alert with the upgraded entity or module icon | On |
| Aggregate Console Alerts | Accumulated upgrade counts, reported at most every five minutes | Off |
| Colorful Upgrade Chat | Localized upgrade messages with icons and randomized rainbow-colored letters | Off |
| GPS Location Links | A clickable location link in chat that triggers a GPS map ping | Off |
| Floating Upgrade Text | Rising entity/module name and resulting quality | Off |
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

Alerts go to connected players on the upgraded entity's force. World effects
are private to each recipient and appear on the upgrade's surface in world view
(including remote view), lasting 1.5 seconds; they are not deferred until seen.
Animated drawings stop when their setting is disabled or the recipient disconnects
or changes force. Flying text expires naturally and disappears on save/load.
The five-minute summary retains its existing cadence and is checked when upgrades
occur; tracking and summary totals currently cover the player force only.

### Inspection Tools

Hover over a tracked entity and press **Ctrl+Shift+Q** to inspect it.

- Current quality level and entity name
- Hourly upgrade rate for the entity and any independent modules, including rates above 100%
- Bonus from failed upgrades in percentage points
- Current upgrade speed for assemblers, including those at their upgrade limit
- Progress since the last check for buildings that upgrade from factory activity, including turrets in the default mode
- Progress from damage for turrets set to upgrade by dealing damage

Progress is shown in hours. At 2× speed, an assembler makes half an hour of progress in 15 minutes.

Use the console command `/quality-control-init` to rebuild the tracking cache if entities are missing after a mod update or changes made while the mod was disabled. Entities that stay tracked keep their bonuses, including independent module slot bonuses.

The mod also automatically reinitializes if it detects corruption in the tracking data.

### Other settings

Under **Map**, adjust the number of entities processed per batch and the ticks between batches. Customize upgrade alerts in your player settings.

For mods that add hidden tiers such as shiny variants, **Skip hidden qualities** excludes these tiers from upgrade results. **Hidden qualities are sticky** keeps entities that already have a hidden quality at that tier. Both options are on the Map tab.

## Performance

A late game base doing 1,000 spm can have ~100,000 units. At the default rate of 10 units per tick, it would take about 3 minutes to check everything. Each entity uses the actual game time between its own visits, even when the queue size or batch settings change.

Some test results on an m2 mac:

- A base with 2,000spm (vanilla, not yet at promethium science) with 130,000 units was totally fine, UPS stayed steady at 60 UPS

- A base with 30,000spm (modded) was also fine: UPS stayed at about 60 (it was already fluctuating a bit before the mod, and adding it seemed about the same)

- Average milliseconds used over 100 ticks on my largest base fluctuated between 0.3ms to 0.7ms. Over those 100 ticks there was a max value of ~3ms, but I didn't notice lag spikes, and the average didn't change. I'm not sure where that small spike came from. For reference, 1 tick in the game is 16.67ms, and all game and mods share that; so the less used the better.

- Bumping up to 100 units per 1 tick had no noticeable impact.

- Bumping up to 1000 units introduced some noticeable lag, and higher values did even more so. Spreading out the units processed into large groups created lag spikes, which causes the game to stutter. So I wouldn't recommend something like 100k every 60 ticks. It's better to do fewer units more frequently.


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
│   ├── upgrade_settings.lua # Live progression settings and legacy rate conversion
│   ├── progression.lua      # Working time, damage and hourly chances
│   ├── module_upgrades.lua  # Independent module slot progression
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


