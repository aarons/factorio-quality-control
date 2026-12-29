# Preserve turret settings across the next release

**Proposal** — Put **Turret Upgrade Behavior** in **Mod settings → Map**.
Keep **Factory activity** as the default for new games. Select **Damage** once
for saves where turrets already earned upgrades by dealing damage. Show the
effective choice in the dropdown so players can change it later.

## What each save should get

| Save before the update | Behavior after the update |
| --- | --- |
| New game or Quality Control added to an existing map for the first time | Factory activity by default. Respect the initial Map selection. |
| Old save from before damage tracking | Factory activity, the closest match to the old shared production pool. |
| Damage tracking before the contribution toggle (2.1–2.3) | Damage |
| 2.4–2.6 with Turrets Contribute Credits off (default) | Damage |
| 2.4–2.6 with Turrets Contribute Credits on | Damage. Combat stops contributing to other entities. |
| Save already using the new Map setting | Keep the player's choice through reloads, rebuilds and future releases. |

The distinction is visible in `main` (`2251252`), before the changes in
`9fb4b20`. In `scripts/core.lua` every turret used its own damage.
`feeds_surface_meter` controlled whether that damage also helped other
entities and whether the turret counted in the surface average. Mapping
the old toggle's **off** value to **Factory activity** would change how
most existing turrets earn upgrades.

Two settings apply independently of this table.

- Preserve `upgrade-limit-turrets` exactly, including Common (disabled),
  Unlimited and Custom A/B/C with their referenced levels. A disabled
  turret stays disabled. If later enabled it uses the migrated mode.
- Keep `turret-damage-per-manufacturing-hour` as the same Startup setting
  with the same type, range and default (36,000). Read its active value.
  A custom value is valid even if the player never enabled contributions.

## Implementation

1. In `settings.lua`, change only the new `turret-upgrade-behavior` dropdown
   to `runtime-global`. Keep both existing values and the `factory-activity`
   default. [Factorio's settings API](https://lua-api.factorio.com/latest/classes/LuaSettings.html)
   makes Startup settings read-only during play. Map settings can be written
   per save. The dropdown is unreleased, so there is no published Startup
   selection to convert.
2. In `control.lua`, read the dropdown from `settings.global` in
   `build_and_store_config`. Leave `on_init` on the normal settings path.
   In `on_configuration_changed(event)`, inspect the previous
   `storage.config.settings_data` **before** any settings writes or rebuild.
   Require [a change to this mod with an old version](https://lua-api.factorio.com/latest/concepts/ModChangeData.html).
   Skip first installs and unrelated configuration changes.
3. Detect the old behavior from the saved fields. The damage threshold was
   cached even at its default, including in versions before the contribution
   toggle. Use the presence of the new mode as the one-time guard.

   ```lua
   local change = event.mod_changes[script.mod_name]
   local previous = storage.config and storage.config.settings_data
   local migrate_damage = change and change.old_version and previous
     and previous.turret_upgrade_behavior == nil
     and previous.turret_damage_per_manufacturing_hour ~= nil
   ```

   When this matches, assign
   `settings.global["turret-upgrade-behavior"] = {value = "damage"}`
   if needed. Otherwise leave the Map setting alone. No version string
   comparison, hidden override or separate migration flag is needed.
4. Keep the existing upgrade-limit import separate. For direct upgrades
   from before 2.2, prefer the saved `config.can_attempt_quality_change["ammo-turret"]`
   when present, including explicit `false`. All five turret types shared
   that switch. Fall back to the hidden `enable-turrets` setting only if
   the saved value is missing. The hidden default is now false, while
   2.1 shipped with true. Map enabled to Unlimited and disabled to Common.
   Retain the guard protecting saves with `upgrade_limit_levels` already set.
5. Run the existing configuration rebuild once after both imports. Let
   `core.get_entity_info` baseline current damage and reconstruct the usual
   failure bonus. Past damage must never trigger a fresh roll. Rebuild
   surface counts from production machines alone. Keep `on_load` read-only.
6. Handle [live Map changes](https://lua-api.factorio.com/latest/events.html#on_runtime_mod_setting_changed)
   separately from upgrade limits. Ignore a mode already applied or a
   migration write while the old config lacks a mode. For an actual switch,
   update the cached mode and rebase tracked turrets to current damage or
   the current surface meter, clearing the opposite bookmark. Preserve
   their earned chance and leave unrelated machines and modules untouched.
   Switching modes must never pay out damage or factory work retroactively.

## Compatibility limits and release notes

The committed design removes combat contributions and the secondary rate
multiplier. Neither turret mode reproduces those effects. A combat-only
outpost can still upgrade its guns in Damage mode, but combat can no longer
advance its inserters. A former secondary rate of 0% no longer pauses those
upgrades when production is active. Preserving those effects would require
retaining the corresponding mechanics. This plan keeps the committed removals.
The existing configuration rebuild also recalculates failure bonuses from
whole damage intervals, so fractional bonuses can change on upgrade.

Before shipping, bump `info.json` above 2.6.0 so Factorio sees an update.
Correct the existing-save guidance in `README.md`, the Startup path in
`mod-description.md` and the English tooltip in `locale/en/locale.cfg`.
Describe the exceptions above in `changelog.txt`.

## Verification before release

- Extend `configuration_rebuild` and `legacy_upgrade_limits` in
  `tests/lua/independent_modules.lua`. Capture init, configuration and Map
  callbacks. Exercise every table row, both old switch values, missing old
  data, disabled and custom limits, and a save with no limit migration flag.
- With 100,000 existing damage and a 50,000 threshold, expect a baseline
  of two hours and no roll until new damage. Check that a quiet gun gains
  nothing from production and combat never increases the surface meter.
- Switch to Factory activity, save, reload, change another setting, run a
  cache rebuild and simulate a later mod update. Verify the choice sticks.
  Toggle both ways without new work and check no bonus or roll is created.
- Use the isolated Factorio runner with a save created from `2251252` and
  a higher candidate version. Check the actual Map value and turret behavior
  after upgrade and a second load. The existing fresh-game fixtures alone
  cannot exercise that transition. Run `./validate.sh`, then
  `./validate.sh --in-game` and `./validate.sh --in-game --space-age`.
