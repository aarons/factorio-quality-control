-- One fixture spans the released mod, the first candidate load and a saved
-- candidate reload. Only the Quality Control mod changes between launches.
local loaded_checkpoint = false
local slow = script.active_mods["space-age"] ~= nil
local hours = slow and 1000 or 2
local migrated_chance = (slow and 0.0001 or 6) / hours
local edited_chance = 0.000000123456789

-- Rare is two levels above normal. Each edit changes just one setting.
local migrated_cost = {scaling = "compounding", preset = "very-high", extra = 2, rare = 9}
local reduced_cost = {scaling = "compounding", preset = "medium", extra = 0.5, rare = 2.25}
local unscaled_cost = {scaling = "none", preset = "medium", extra = 0.5, rare = 1}

local function check(condition, message)
  assert(condition, "QC_TEST FAIL: migration: " .. message)
end

local function near(actual, expected, message)
  check(actual and math.abs(actual - expected) <= math.abs(expected) * 1e-12,
    message .. ": expected " .. expected .. ", got " .. tostring(actual))
end

local function target()
  return assert(storage.surface.create_entity{name = "small-biter", position = {0, -10}, force = "enemy"})
end

script.on_init(function()
  check(script.active_mods["quality-control"] == "2.5.1", "expected the previous release")
  storage.phase = "legacy"
  local surface = game.create_surface("qc-migration", {width = 64, height = 64,
    autoplace_settings = {entity = {treat_missing_as_default = false},
      tile = {treat_missing_as_default = false}, decorative = {treat_missing_as_default = false}}})
  surface.request_to_generate_chunks({0, 0}, 1)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -10, 10 do
    for y = -12, 12 do tiles[#tiles + 1] = {name = "grass-1", position = {x, y}} end
  end
  surface.set_tiles(tiles)
  storage.surface = surface
  storage.host = assert(surface.create_entity{
    name = "assembling-machine-2", position = {0, 6}, force = "player", raise_built = true})
  local inventory = storage.host.get_module_inventory()
  check(#inventory == 2 and inventory[1].set_stack{name = "speed-module", count = 1}, "module setup failed")
  storage.gun = assert(surface.create_entity{
    name = "gun-turret", position = {0, 0}, force = "player", raise_built = true})
  check(storage.gun.insert{name = "firearm-magazine", count = 2} == 2, "could not load turret")
end)

script.on_load(function()
  loaded_checkpoint = storage.phase == "checkpoint"
end)

script.on_configuration_changed(function(event)
  local change = event.mod_changes["quality-control"]
  check(change and change.old_version == "2.5.1" and change.new_version ~= change.old_version,
    "missing release upgrade")
  check(storage.phase == "saved", "unexpected configuration change")
  storage.phase = "migrated"
  storage.upgrade_tick = game.tick
end)

local function legacy_tick()
  if game.tick == 1 then
    remote.call("qc-test", "set_limit", "turrets", "custom-b")
  elseif game.tick == 10 then
    storage.target = target()
  elseif game.tick == 120 then
    check(not storage.target.valid and storage.gun.damage_dealt >= 10, "expected historical damage")
    remote.call("qc-test", "seed_legacy_chance", storage.host, 1.2)
    remote.call("qc-test", "seed_legacy_chance", storage.gun, 1.7)
    remote.call("qc-test", "seed_bonuses", storage.host, {1.5, 2.5, 3.5})
    storage.phase = "saved"
    game.server_save("qc-legacy")
    log("QC_TEST CHECKPOINT 2.5.1 with accumulated bonuses")
  end
end

local function verify_tracking(module_mode, skip_hidden, sticky_hidden, threshold)
  local cached = remote.call("qc-test", "cached_settings")
  check(settings.global["change-modules-with-entity"].value == module_mode
    and cached.change_modules_with_entity == module_mode, "wrong module mode")
  check(settings.global["quality_control_skip_hidden_qualities"].value == skip_hidden
    and cached.skip_hidden_qualities == skip_hidden, "wrong skip hidden setting")
  check(settings.global["quality_control_hidden_qualities_sticky"].value == sticky_hidden
    and cached.sticky_hidden_qualities == sticky_hidden, "wrong sticky hidden setting")
  check(settings.global["turret-damage-per-manufacturing-hour"].value == threshold
    and cached.turret_damage_per_manufacturing_hour == threshold, "wrong damage threshold")
  local host = remote.call("qc-test", "snapshot", storage.host)
  check(#host.inspection == (module_mode == "independent" and 2 or 0), "wrong module inspection mode")
  near(host.failure_bonus, 1.2 / hours, "machine bonus")
  near(host.bonuses[1], 1.5 / hours, "occupied slot")
  near(host.bonuses[2], 2.5 / hours, "empty slot")
  near(host.bonuses[3], 3.5 / hours, "dormant slot")
  check(host.last_checked_tick >= storage.upgrade_tick, "old production clock")
  check(host.meter == 0 and host.bookmark == 0, "historical credit")
  local gun = remote.call("qc-test", "snapshot", storage.gun)
  check(gun.uses_turret_damage, "turret is not tracking damage")
  near(gun.damage_hours, storage.gun.damage_dealt / threshold, "damage baseline")
  near(gun.failure_bonus, 1.7 / hours, "turret bonus")
end

local function verify_migration(expected_chance, cost)
  local chance = settings.global["percentage-chance-of-change"].value
  check(chance == expected_chance, "hourly chance lost precision")
  check(settings.global["quality-chance-accumulation-rate"].value == "medium", "accumulation changed")
  check(settings.global["quality-cost-scaling"].value == cost.scaling, "wrong upgrade cost scaling")
  check(settings.global["quality-increase-cost"].value == cost.preset, "wrong extra work")
  check(settings.global["crafting-speed-scaling"].value == (slow and "none" or "linear"), "speed changed")
  check(settings.global["turret-upgrade-behavior"].value == "damage", "lost damage mode")
  check(settings.global["upgrade-limit-turrets"].value == "custom-b", "lost custom turret limit")
  local cached = remote.call("qc-test", "cached_settings")
  check(cached.base_percentage_chance == chance and cached.quality_cost_scaling == cost.scaling
    and cached.quality_increase_cost == cost.extra,
    "cached settings differ from the Map settings")
  near(remote.call("qc-test", "quality_multiplier", "rare"), cost.rare, "rare work multiplier")
  verify_tracking("independent", true, false, 5)
  log("QC_TEST hourly chance " .. chance .. "%, scaling " .. cost.scaling .. ", extra work " .. (cost.extra * 100) .. "%")
end

script.on_event(defines.events.on_tick, function()
  if storage.phase == "legacy" then
    legacy_tick()
  elseif storage.phase == "migrated" and game.tick >= storage.upgrade_tick + 210 then
    -- Check after the first processing pass to catch payouts from old work.
    -- The former 350% setting rounds down to the 200% preset.
    verify_migration(migrated_chance, migrated_cost)
    log("QC_TEST PASS migration")
    storage.phase = "checkpoint"
    game.server_save("qc-migrated")
    log("QC_TEST CHECKPOINT migrated Map preferences")
  elseif storage.phase == "checkpoint" and loaded_checkpoint then
    verify_migration(migrated_chance, migrated_cost)
    remote.call("qc-test", "set_map_setting", "quality-increase-cost", "medium")
    storage.phase = "changed_cost"
  elseif storage.phase == "changed_cost" then
    verify_migration(migrated_chance, reduced_cost)
    remote.call("qc-test", "set_map_setting", "quality-cost-scaling", "none")
    storage.phase = "changed_scaling"
  elseif storage.phase == "changed_scaling" then
    verify_migration(migrated_chance, unscaled_cost)
    remote.call("qc-test", "set_map_setting", "percentage-chance-of-change", edited_chance)
    storage.phase = "changed_chance"
  elseif storage.phase == "changed_chance" then
    verify_migration(edited_chance, unscaled_cost)
    remote.call("qc-test", "set_map_setting", "change-modules-with-entity", "disabled")
    remote.call("qc-test", "set_map_setting", "quality_control_skip_hidden_qualities", false)
    remote.call("qc-test", "set_map_setting", "quality_control_hidden_qualities_sticky", true)
    storage.phase = "changed_tracking"
  elseif storage.phase == "changed_tracking" then
    verify_tracking("disabled", false, true, 5)
    remote.call("qc-test", "set_map_setting", "change-modules-with-entity", "independent")
    storage.phase = "resumed_modules"
  elseif storage.phase == "resumed_modules" then
    verify_tracking("independent", false, true, 5)
    -- Lowering the threshold must never count old damage a second time.
    remote.call("qc-test", "set_map_setting", "turret-damage-per-manufacturing-hour", 2)
    storage.check_damage_tick = game.tick + 210
    storage.phase = "changed_damage"
  elseif storage.phase == "changed_damage" and game.tick >= storage.check_damage_tick then
    verify_tracking("independent", false, true, 2)
    log("QC_TEST PASS map_edits")
    remote.call("qc-test", "guarantee_host_upgrade", storage.gun)
    storage.target = target()
    storage.phase = "new_combat"
  elseif storage.phase == "new_combat" and not storage.gun.valid then
    local replacement = storage.surface.find_entities_filtered{name = "gun-turret", position = {0, 0}}[1]
    check(replacement and replacement.quality.name ~= "normal", "new damage did not upgrade the gun")
    check(remote.call("qc-test", "snapshot", storage.host).meter == 0, "combat advanced production")
    log("QC_TEST PASS migrated_reload")
    storage.phase = "done"
  end
end)
