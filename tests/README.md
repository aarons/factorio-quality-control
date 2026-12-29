# Validation and in-game tests

## Notification clips and screenshots

Capture the halo, rainbow rings, spinning badge, and bubbles with the installed
graphical Factorio client:

```sh
python3 tests/capture_effects.py
python3 tests/capture_effects.py --sequence
python3 tests/capture_effects.py --stills-only
```

The default command produces one H.264 MP4 clip per effect plus selected PNG
stills. It requires FFmpeg with the `libx264` encoder on `PATH`; `--stills-only`
skips video and does not need FFmpeg. Clips use 15 fps, CRF 20, `yuv420p`, and
MP4 fast-start metadata for browser playback and linking from GitHub on the forums.

The script opens its own window, stages each effect separately, saves 640×640
PNGs, and closes its own process when every expected image has been written.
Its disposable mod copy enables the unfinished halo and rainbow rings for capture;
these settings remain hidden and disabled in the shipped mod.
The camera keeps the entity horizontally centered and 70% down from the top
(30% up from the bottom), leaving room above for bubbles and beside it for rings.
Zoom is 2.5 to keep the units prominent; expanding rings can extend past the crop.
It uses a temporary mod copy, configuration, and scenario; normal saves and mods
are untouched. A desktop session is required: Factorio's screenshot API does
nothing headless. This is a media capture tool, not part of validation.

Media is saved to a new dated folder under `assets/notifications/captures/`.
Use `--output /path/to/folder` to choose another parent directory.
Each run gets a unique directory, preserving earlier captures. The output has
`manifest.json`, `<effect>.mp4`, and `<effect>/stills/`. Each effect gets a baseline
(`0000.png`) before the upgrade and four candidate stills; filenames indicate ticks
since recording began. Each subject settles for three seconds before any images
are saved, allowing placement dust to clear. Each clip then starts with one second
of the settled previous quality, stages the upgrade, and triggers its notification
at recording tick 60. The remaining animation keeps its original duration, making
clips about six seconds long. The baseline PNG also shows the settled state.
`--sequence` additionally retains `<effect>/sequence/0000.png` through `0090.png`
at 15 fps, suitable for choosing other frames or re-encoding an animation.
The manifest describes each subject, framing, and encoding settings.
The printed temporary workspace retains the original images and `capture.log`
for diagnosis, including on failure; it can be removed when finished.
Raw capture folders, including their MP4s, are ignored by Git. Manually copy the
best clips or images to `assets/notifications/` to include them in Git.

The set shows a normal furnace becoming uncommon, a rare radar becoming epic,
an epic assembler becoming legendary, and an uncommon speed module becoming rare
inside a beacon that stays rare. Captures use alt-mode, with beacon module icons
enabled in the temporary client configuration so the module's quality change is
visible. Only the featured alert is enabled. The fixture passes
staged upgrade results to the production notification functions and lets the
normal celebration handler animate them; it does not wait for manufacturing
credits or random rolls. No hooks or effects are added to the shipped mod.

Floating text is intentionally excluded: the live effect did not appear in
the scripted PNGs during capture experiments. Chat, GPS, map alerts, and sound
are also outside this world-effect gallery.

`--factorio`, `--data`, `QC_FACTORIO`, and `QC_FACTORIO_DATA` work like the engine
runner. `--timeout` bounds the whole graphical launch (default 180 seconds).
`--prepare-only` creates the workspace and prints a command for manual launch;
in that mode the scenario pauses on completion and you close the window.
Case subjects, still timings, resolution, zoom, and entity placement are in
`tests/capture_effects.py`; lighting and stage layout are in `tests/capture/control.lua`.

## Validation

Run validation from the repository root:

```sh
./validate.sh
./validate.sh --in-game
./validate.sh --in-game --space-age
```

Ordinary validation runs lint, static checks, the mock-based Lua regressions,
and runner failure/cleanup checks. It does not need Factorio. `--in-game` also
runs the working mod in a real engine and fails if Factorio is missing. Both
suites contribute to the exit status; engine tests still run when a fast check
fails (including pending non-English translations).

## Engine setup

The runner prefers `/Applications/factorio.app/Contents/MacOS/factorio`, then
`factorio` on `PATH`. It needs a compatible Factorio 2.1 installation with the
quality expansion data. The migration test also needs Git and release commit
`6425569` (Quality Control 2.5.1) in the local repository.
No desktop, player, clicks, or account credentials are needed.

```sh
./validate.sh --in-game --factorio /path/to/factorio --data /path/to/data --timeout 120
```

`QC_FACTORIO` and `QC_FACTORIO_DATA` provide the same overrides. An explicit
missing executable or data directory fails instead of falling back to a different
installation. `--timeout` is the maximum wall-clock seconds **per launch**.

The runner copies runtime files into a new temporary workspace. By default it
enables only base, quality (and its recycler dependency when present), Quality
Control, and a fixture mod. `--space-age` also enables Space Age and Elevated
Rails to exercise attached cargo bays and landing pad logistics. Selector
combinators and the landing pad itself are tested in both configurations.

1. Creates a deterministic initial save.
2. Runs a server bound to `127.0.0.1` on an ephemeral port, with public/LAN
   visibility disabled and a random game password. It advances normal ticks
   without players, earns progression, and saves `qc-earned.zip`.
3. Waits for a complete, readable checkpoint, stops its server, and reloads the
   earned save for 1,200 benchmark ticks. This load must verify earned state and
   report all required success markers.
4. Temporarily removes the fixture's prototype overrides and creates a second
   new game with the same `mod-settings.dat` that Factorio wrote on the first
   launch. Checks that the selected Map defaults carry into the game.
5. Creates another isolated workspace in `migration/` using the 2.5.1 runtime
   files from `git archive`. Saves `qc-legacy.zip` with the old version, switches
   to the working copy and saves `qc-migrated.zip` after checking the converted
   settings and bonuses. Reloads that checkpoint for 500 benchmark ticks to
   check persistence and earn a new turret upgrade.

Sandboxed environments must permit the private loopback socket. The runner
does not read or modify normal saves, mods, or user configuration. Its own
configuration, mods, initial save, earned checkpoint, and `create.log`,
`progress.log`, and `reload.log` remain in the printed workspace for diagnosis.
Remove that directory when finished. Assertion errors, premature exits, missing
markers, and timeouts fail; the runner terminates its own processes on exit.

## Engine cases

| Case | Engine boundary covered |
| --- | --- |
| `map_defaults` | Checks the new map and Quality Control's cache against saved choices for hourly chance, accumulation, Upgrade Cost Scaling, Upgrade Cost Increase, crafting speed, module upgrades, both hidden quality settings and turret damage. |
| `capped_host` | A working producer pays for a module in a capped uncommon beacon before its first craft finishes. Checks host identity, item count and recalculated speed effect. |
| `capacity` | Quality Control upgrades a fixture assembler through four → two → four slots. Per-slot bonuses, dormant history, inspection output, actual inventory capacity, and batch-budget accounting are checked. |
| `late_insert` | An empty capped host keeps receiving visits while its surface progresses. Later insertion keeps the slot bonus, earns nothing from already-observed empty intervals, and begins earning from new work without rebuilding tracking. |
| `turrets` | One of two guns shoots a biter while production is idle. In the base suite both guns wait for production. With Space Age the fixture selects damage mode and only the firing gun upgrades, even after production starts. |
| `earned_reload` | Reloading preserves the next scheduled batch, failed-roll bonus and meter bookmarks. Checks the 0–3 tick delay, zero idle credit and elapsed time when work resumes. With Upgrade Cost Increase set to 20%, the rare producer needs 1.44× the normal work in the base suite (compounding) and 1.4× in Space Age (linear). Only Space Age also scales progress by the square root of crafting speed. |
| `migration` | Checks conversion of 2.5.1 Startup settings to Map settings, including 350% rounded down to 200% with compounding, independent modules, hidden qualities, Damage mode and a custom damage threshold. Checks the turret limit and bonuses for a machine, a gun and occupied, empty and dormant module slots. Base converts 6% over two hours to 3% per hour. Space Age converts 0.0001% over 1,000 hours to 0.0000001% per hour. |
| `map_edits` | Changes Upgrade Cost Increase to 50% and then turns off Upgrade Cost Scaling. Verifies that rare machines go from 9× to 2.25× to 1× the normal work. Sets the hourly chance to 0.000000123456789%, changes hidden quality settings and toggles independent modules off and on. Checks precision and preserved bonuses. Lowers the turret damage threshold and waits a full batch to check that past damage earns no extra progress. The graphical settings dialog requires separate client testing. |
| `migrated_reload` | Checks the same settings and bonuses after another load. New damage must upgrade the gun without advancing production. |
| `upgrade_sounds` | Registers the vanilla speaker samples and validates all 385 selectable sound paths through the real engine, without requiring connected players. |
| `infrastructure` | Checks disabled defaults, runtime rescans, new builds, quality caps and replacement tracking. Checks underground belt catch-up from either end, alert counts, inventories, linked entities and pending orders. With Space Age, checks attached cargo bays and the last cargo slot. |
| `entity_settings` | Compares train stop names, color, limits, priority and circuit settings, static and conditional panel text and icons, map visibility, and descriptions and parameters for all eight selector operations. With Space Age, checks manual landing pad requests and an inactive named group with a multiplier and quality filters. |
| `circuit_connections` | Checks red and green wires at their exact connectors through replacement. Changes the train limit and priority, switches the panel message via a count selector and sends more rare copper through the pad's quality filter. |
| `circuit_requests` | With Space Age, upgrades the pad again with both bays left in place. Checks manual and circuit requests together, verifies the inventory and bay connections, then changes the requested quantity via a combinator. |
| `mixed_pipes` | Upgrades a filled pipe and one underground end. Checks fluid segment identity, water recovery at the far end, a fresh transfer and the contents of a separate tank. |
| `mixed_belts` | Compares alternating and uniform belts and runs a third route through paired undergrounds and a priority splitter. Checks both lanes, delivered item counts and qualities, internal line merging and disabling tracking again. |

### Checking the settings dialog in the graphical client

Use a disposable profile with the working mod and Space Age enabled. From the
main menu, set an hourly chance of 7.5% in **Settings → Mod settings → Map**.
Start a new game and check the same field. Then load a copy of the Space Age
runner's `migration/user/saves/qc-legacy.zip` without the test fixture mod.
Keep the current mods when prompted. On the Map tab, check that **Upgrade Cost
Scaling** is **Compounding** and **Upgrade Cost Increase** is **200%**. Change only
**Upgrade Cost Scaling** to **None** and apply. Reopen the dialog and check that
**Upgrade Cost Increase** is still **200%** and the hourly chance still represents 0.0000001%.
Edit the chance to 0.0000002%, apply, save and reload to check it again.
The headless cases exercise persistence and live changes independently of
the text field's formatting and input handling.

### Infrastructure fixtures

Infrastructure tests run after the reload checks because changing upgrade limits
rebuilds tracking. One working sample powers the first round of upgrades. Space
Age uses a second sample for the pad's uncommon-to-rare upgrade. The fixture sends
iron and uncommon copper before and after replacement. It waits for two straight
nine-tile runs to merge before starting and logs changes to `line_equals` on the
upgraded run. The uniform run must stay merged. The mixed run must merge again
by the delivery check, without requiring an exact merge tick. Both lanes must
deliver each plate on the same tick as the uniform run. These checks do not
estimate UPS on large saves.

In Factorio 2.1.17 the wired panel text was blank and the quality selector
output was zero on the replacement tick. Both inputs stayed steady. The test
checks the wires on every tick during replacement, logs either interruption
and requires both outputs to recover by the next tick. Circuits that react to
a single zero can therefore be affected even when all settings survive.

The capacity fixture uses `quality_affects_module_slots` and
`module_slots_quality_bonus = {normal = 2, uncommon = 0, rare = 2, ...}` on a
two-slot assembler. These are real engine inventory changes during production
`order_upgrade` / `apply_upgrade`, not resized Lua tables. A terminal-quality
module is inserted in a restored slot to verify its capacity without resetting
the retained bonus.

The fresh-game fixture uses short recipes, a 1,000% hourly chance, and
zero quality-chain skip probabilities. Setup hooks seed distinct slot bonuses
and guarantee selected host/module successes. Failure accumulation is earned
by observing a real failed roll, without relying on an exact RNG sequence.
Both tick deadlines and process timeouts bound the run.

`hooks.lua` is loaded only into the temporary Quality Control copy. It reads
tracking state, seeds setup bonuses/chances, sets runtime limits and batch size,
and exposes the existing module inspection formatter. It never invokes or replaces the production processing
loop, engine API objects, RNG, or `on_load` handler. No test interface is shipped
in the mod; `package.sh` already excludes `tests/`.

Add engine tests for uncovered engine boundaries or concrete regressions.
Keep probability permutations and artificial failures in the cheap Lua suite;
large-save profiling belongs in a separate benchmark. The runner is adapted
from the sibling Auto-Loader project's `tests/run_factorio.py`.

## Fast checks

The `test_*.py` files check metadata, changelogs, localization, whitespace,
Lua syntax, require placement, global usage, and restricted `on_load` access.
`test_independent_modules.py` runs the production Lua modules against the small API
doubles in `tests/lua/independent_modules.lua`.
The same batch tests cover all crafting speed modes, uneven visit intervals,
idle and suspended samples, machine inspection and surface moves.
Both turret modes are checked during idle periods, combat and simultaneous
production and combat. Tests verify inspection, fractional damage chances and
the progress of inserters and independent modules on the same surface.
Configuration tests load the shipped settings and check each cost scaling mode,
extra work percentages, rounding between presets, hidden quality changes and paused bonuses on capped
module hosts. They check that rebuilding tracking preserves custom damage
values and upgrade limits on existing saves.
They also check a half-idle machine on a repeating cycle and a queue with
interleaved surfaces, including partial and exact final batches.
`test_celebrations.py` checks each alert toggle alone, combined machine/module
delivery, recipient and surface selection, modded qualities, bursts, and drawing
cleanup after expiry, setting changes, disconnects, force changes, and invalid
render objects. Reload coverage retains storage while reloading the Lua module;
it does not substitute for engine serialization or client-side visual/audio review.
`test_upgrade_music.py` checks all instrument/root/scale/range combinations,
staircase turns, wandering step sizes, independent player sequences, reload
continuity, and nonmusical sound compatibility. The notification suite also
checks that muted, off-surface, and other-force upgrades do not advance music.
The headless engine suite has no connected players and does not exercise alert
presentation. For a client playtest, enable each new setting separately and then
together, upgrade machines and independent modules, and check remote view and
different surfaces. Verify a second same-force player sees only their chosen
effects, and save/load while rings or badges are active.
For music, audition each behavior on piano and a shorter instrument, including
a root near the top of the range. Check scale and range changes, ascending and
descending staircase turns, and continuation after quiet periods and save/load.
`test_factorio_runner.py` checks discovery overrides, workspace isolation,
required markers, assertion failures, process exits, timeouts, and cleanup
using small subprocesses without requiring Factorio.

Add new regressions to the relevant existing suite, and run `./validate.sh`.
Production static checks deliberately exclude fixture files under `tests/`;
luacheck still checks the Lua fixtures. Do not loosen production checks to
accommodate test hooks.
