--[[
control.lua

Main entry point for the Quality Control mod.
Handles initialization, event registration, configuration setup, and orchestrates core processing.
]]

local core = require("scripts.core")
local upgrade_settings = require("scripts.upgrade_settings")
local notifications = require("scripts.notifications")
local celebrations = require("scripts.celebrations")
local upgrade_music = require("scripts.upgrade_music")
local upgrade_chat = require("scripts.upgrade_chat")
local exclusions = require("scripts.exclusions")

-- Entity type to upgrade limit setting name mappings.
-- Each limit is a runtime-global dropdown of quality tier names, resolved to a
-- numeric quality level by get_upgrade_limit_level below.
local entity_to_setting_map = {
  -- Production entities (includes primary entities)
  ["assembling-machine"] = "upgrade-limit-assembly-machines",
  ["furnace"] = "upgrade-limit-furnaces",
  ["rocket-silo"] = "upgrade-limit-rocket-silos",
  ["agricultural-tower"] = "upgrade-limit-agricultural-towers",
  ["mining-drill"] = "upgrade-limit-mining-drills",

  -- Electrical infrastructure
  ["electric-pole"] = "upgrade-limit-poles",
  ["solar-panel"] = "upgrade-limit-solar-panels",
  ["accumulator"] = "upgrade-limit-accumulators",
  ["generator"] = "upgrade-limit-generators",
  ["burner-generator"] = "upgrade-limit-generators",
  ["reactor"] = "upgrade-limit-reactors",
  ["fusion-reactor"] = "upgrade-limit-reactors",
  ["fusion-generator"] = "upgrade-limit-generators",
  ["boiler"] = "upgrade-limit-boilers",
  ["heat-pipe"] = "upgrade-limit-heat-pipes",
  ["power-switch"] = "upgrade-limit-power-switches",
  ["lightning-attractor"] = "upgrade-limit-lightning-rods",

  -- Transport and storage
  ["transport-belt"] = "upgrade-limit-belts",
  ["underground-belt"] = "upgrade-limit-belts",
  ["splitter"] = "upgrade-limit-belts",
  ["lane-splitter"] = "upgrade-limit-belts",
  ["loader"] = "upgrade-limit-belts",
  ["loader-1x1"] = "upgrade-limit-belts",
  ["linked-belt"] = "upgrade-limit-belts",
  ["pipe"] = "upgrade-limit-pipes",
  ["pipe-to-ground"] = "upgrade-limit-pipes",
  ["valve"] = "upgrade-limit-pipes",
  ["storage-tank"] = "upgrade-limit-storage-tanks",
  ["container"] = "upgrade-limit-containers",
  ["logistic-container"] = "upgrade-limit-containers",
  ["linked-container"] = "upgrade-limit-containers",
  ["cargo-landing-pad"] = "upgrade-limit-cargo",
  ["cargo-bay"] = "upgrade-limit-cargo",
  ["train-stop"] = "upgrade-limit-train-stops-and-signals",
  ["rail-signal"] = "upgrade-limit-train-stops-and-signals",
  ["rail-chain-signal"] = "upgrade-limit-train-stops-and-signals",

  -- Defense entities
  ["turret"] = "upgrade-limit-turrets",
  ["ammo-turret"] = "upgrade-limit-turrets",
  ["electric-turret"] = "upgrade-limit-turrets",
  ["fluid-turret"] = "upgrade-limit-turrets",
  ["artillery-turret"] = "upgrade-limit-turrets",
  ["wall"] = "upgrade-limit-defense-walls-and-gates",
  ["gate"] = "upgrade-limit-defense-walls-and-gates",

  -- Space platform entities
  ["asteroid-collector"] = "upgrade-limit-asteroid-collectors",
  ["thruster"] = "upgrade-limit-thrusters",

  -- Other entities
  ["lamp"] = "upgrade-limit-lamps",
  ["arithmetic-combinator"] = "upgrade-limit-combinators-and-speakers",
  ["decider-combinator"] = "upgrade-limit-combinators-and-speakers",
  ["constant-combinator"] = "upgrade-limit-combinators-and-speakers",
  ["selector-combinator"] = "upgrade-limit-combinators-and-speakers",
  ["display-panel"] = "upgrade-limit-combinators-and-speakers",
  ["programmable-speaker"] = "upgrade-limit-combinators-and-speakers",
  ["lab"] = "upgrade-limit-labs",
  ["roboport"] = "upgrade-limit-roboports",
  ["beacon"] = "upgrade-limit-beacons",
  ["pump"] = "upgrade-limit-pumps",
  ["offshore-pump"] = "upgrade-limit-pumps",
  ["radar"] = "upgrade-limit-radar",
  ["inserter"] = "upgrade-limit-inserters"
}

-- Numeric quality level for each limit dropdown value. Levels are 1-based tier
-- counts (normal = 1 ... legendary = 5); 255 is the engine maximum and acts
-- as "unlimited". A limit of 1 ("common") disables upgrades for that entity
-- type, since entities cannot upgrade past the first tier.
local limit_value_to_level = {
  ["common"] = 1,
  ["uncommon"] = 2,
  ["rare"] = 3,
  ["epic"] = 4,
  ["legendary"] = 5,
  ["unlimited"] = 255
}

-- The "custom a/b/c" dropdown values read their level from these settings.
local custom_level_setting_for_value = {
  ["custom-a"] = "custom-upgrade-limit-a",
  ["custom-b"] = "custom-upgrade-limit-b",
  ["custom-c"] = "custom-upgrade-limit-c"
}

-- Runtime changes also apply to groups introduced after the startup setting migration.
local upgrade_limit_settings = {}
for _, setting_name in pairs(entity_to_setting_map) do
  upgrade_limit_settings[setting_name] = true
end
for _, setting_name in pairs(custom_level_setting_for_value) do
  upgrade_limit_settings[setting_name] = true
end

--- Resolves an upgrade limit setting to its numeric quality level.
local function get_upgrade_limit_level(limit_setting_name)
  local value = settings.global[limit_setting_name].value
  local custom_setting = custom_level_setting_for_value[value]
  if custom_setting then
    return settings.global[custom_setting].value
  end
  return limit_value_to_level[value]
end

-- Lookup from setting name to entity group for the deprecated startup settings.
-- Used only for the one-time migration of old saves to the new runtime-global upgrade limits.
local limit_setting_migration_map = {
  ["upgrade-limit-accumulators"] = {old_bool = "enable-accumulators"},
  ["upgrade-limit-agricultural-towers"] = {old_bool = "enable-agricultural-towers"},
  ["upgrade-limit-assembly-machines"] = {old_bool = "enable-assembly-machines"},
  ["upgrade-limit-asteroid-collectors"] = {old_bool = "enable-asteroid-collectors", old_limit = "asteroid-collector-growth-level-limit"},
  ["upgrade-limit-beacons"] = {old_bool = "enable-beacons"},
  ["upgrade-limit-boilers"] = {old_bool = "enable-boilers"},
  ["upgrade-limit-combinators-and-speakers"] = {old_bool = "enable-combinators-and-speakers"},
  ["upgrade-limit-defense-walls-and-gates"] = {old_bool = "enable-defense-walls-and-gates"},
  ["upgrade-limit-furnaces"] = {old_bool = "enable-furnaces"},
  ["upgrade-limit-generators"] = {old_bool = "enable-generators"},
  ["upgrade-limit-heat-pipes"] = {old_bool = "enable-heat-pipes"},
  ["upgrade-limit-inserters"] = {old_bool = "enable-inserters"},
  ["upgrade-limit-labs"] = {old_bool = "enable-labs"},
  ["upgrade-limit-lamps"] = {old_bool = "enable-lamps"},
  ["upgrade-limit-lightning-rods"] = {old_bool = "enable-lightning-rods", old_limit = "lightning-attractor-growth-level-limit"},
  ["upgrade-limit-mining-drills"] = {old_bool = "enable-mining-drills"},
  ["upgrade-limit-poles"] = {old_bool = "enable-poles"},
  ["upgrade-limit-power-switches"] = {old_bool = "enable-power-switches"},
  ["upgrade-limit-pumps"] = {old_bool = "enable-pumps"},
  ["upgrade-limit-radar"] = {old_bool = "enable-radar", old_limit = "radar-growth-level-limit"},
  ["upgrade-limit-reactors"] = {old_bool = "enable-reactors"},
  ["upgrade-limit-rocket-silos"] = {old_bool = "enable-rocket-silos"},
  ["upgrade-limit-roboports"] = {old_bool = "enable-roboports"},
  ["upgrade-limit-solar-panels"] = {old_bool = "enable-solar-panels"},
  ["upgrade-limit-thrusters"] = {old_bool = "enable-thrusters", old_limit = "thruster-growth-level-limit"},
  ["upgrade-limit-turrets"] = {old_bool = "enable-turrets"}
}

--- One-time migration from the old startup bool/limit settings to the new
--- runtime-global upgrade limits. Guarded by a storage flag so it runs
--- exactly once and can't overwrite later changes on subsequent updates.
local function migrate_upgrade_limits_to_runtime_settings(previous_config)
  if storage.upgrade_limits_migrated then
    return
  end
  storage.upgrade_limits_migrated = true

  -- Games started with runtime limits can already have custom values even
  -- if they have never run this migration. Only import pre-2.2 settings.
  if previous_config.upgrade_limit_levels then
    return
  end

  local level_to_limit_value = {"common", "uncommon", "rare", "epic", "legendary"}
  -- Old numeric limits above legendary have no named tier, so they are
  -- preserved by assigning them to the custom a/b/c slots. There are four old
  -- limit settings and three slots; any value that doesn't fit falls back to
  -- unlimited.
  local free_custom_values = {"custom-a", "custom-b", "custom-c"}
  local custom_value_for_level = {}

  -- The hidden Startup switches now default to false. Prefer the values the
  -- save actually used, including explicit false. Each group shared a switch.
  local saved_switches = {}
  for entity_type, enabled in pairs(previous_config.can_attempt_quality_change or {}) do
    local group = entity_to_setting_map[entity_type]
    if group and (group ~= "upgrade-limit-turrets" or entity_type == "ammo-turret") then
      saved_switches[group] = enabled
    end
  end
  local saved_settings = previous_config.settings_data or {}
  for limit_setting, old in pairs(limit_setting_migration_map) do
    local value
    local enabled = saved_switches[limit_setting]
    if enabled == nil then enabled = settings.startup[old.old_bool].value end
    if not enabled then
      -- Old bool off means the entity type was disabled; a "common" limit
      -- preserves that by blocking upgrades past the first tier
      value = "common"
    elseif old.old_limit then
      local saved_key = old.old_limit:gsub("-", "_")
      local level = saved_settings[saved_key] or settings.startup[old.old_limit].value
      value = level_to_limit_value[level] or custom_value_for_level[level]
      if not value then
        value = table.remove(free_custom_values, 1) or "unlimited"
        if value ~= "unlimited" then
          custom_value_for_level[level] = value
          settings.global[custom_level_setting_for_value[value]] = {value = level}
        end
      end
    else
      value = "unlimited"
    end
    settings.global[limit_setting] = {value = value}
  end
end

local function build_and_store_config()
  local config = {
    all_tracked_types = {},
    is_tracked_type = {},
    can_attempt_quality_change = {},
    upgrade_limit_levels = {}
  }
  for entity_type, setting_name in pairs(entity_to_setting_map) do
    local limit = get_upgrade_limit_level(setting_name)
    config.upgrade_limit_levels[entity_type] = limit
    config.can_attempt_quality_change[entity_type] = limit > 1
    -- Production machines drive surface progression even with upgrades disabled.
    if limit > 1 or core.is_primary_type(entity_type) then
      table.insert(config.all_tracked_types, entity_type)
      config.is_tracked_type[entity_type] = true
    end
  end

  local settings_data = {
    turret_upgrade_behavior = settings.global["turret-upgrade-behavior"].value,
    turret_damage_per_manufacturing_hour = settings.global["turret-damage-per-manufacturing-hour"].value,
  }
  upgrade_settings.read_all(settings_data)
  config.settings_data = settings_data

  local quality_limit = prototypes.quality["normal"]
  while quality_limit.next do
    quality_limit = quality_limit.next
  end
  config.quality_limit = quality_limit
  storage.config = config
end

local function reset_tracking()
  storage.quality_control_entities = {}
  storage.entity_list = {}
  storage.entity_list_index = {}
  storage.batch_index = 1
  storage.primary_entity_count = 0
  storage.secondary_entity_count = 0
  storage.surface_meters = {}
  storage.surface_primary_counts = {}
  storage.aggregate_notifications = storage.aggregate_notifications or {
    accumulated_changes = {},
    last_notification_tick = 0,
  }
end

-- Populate excluded_surfaces cache for all existing surfaces
local function populate_excluded_surfaces_cache()
  storage.excluded_surfaces = {}
  for _, surface in pairs(game.surfaces) do
    storage.excluded_surfaces[surface.index] = exclusions.should_exclude_surface(surface)
  end
end

local function reset_batch_schedule()
  storage.ticks_between_batches = settings.global["batch-ticks-between-processing"].value
  storage.next_batch_tick = game.tick + storage.ticks_between_batches
end

local function reinitialize_quality_control_storage(command)
  if command and command.player_index then
    local player = game.get_player(command.player_index)
    if player then
      player.print("Quality Control: Rebuilding cache, scanning entities...")
    end
  end

  local previous_entities = storage.quality_control_entities
  reset_tracking()
  build_and_store_config()
  populate_excluded_surfaces_cache()
  core.initialize()
  core.scan_and_populate_entities(previous_entities)
  reset_batch_schedule()

  if command and command.player_index then
    local player = game.get_player(command.player_index)
    if player then
      player.print("Quality Control: Cache rebuild complete. All entities have been scanned.")
    end
  end
end


-- Setting writes during an import can raise events before the new config exists.
local importing_settings = false

local function on_setting_changed(event)
  if importing_settings then return end
  local name = event.setting
  if name == "batch-ticks-between-processing" then
    reset_batch_schedule()
  elseif name == "turret-upgrade-behavior" or name == "turret-damage-per-manufacturing-hour" then
    core.set_turret_settings(settings.global["turret-upgrade-behavior"].value,
      settings.global["turret-damage-per-manufacturing-hour"].value)
  elseif upgrade_settings.tracking_changed(name) then
    reinitialize_quality_control_storage()
  elseif upgrade_limit_settings[name] then
    -- Ignore delayed events for limits the configuration rebuild already read.
    for entity_type, setting_name in pairs(entity_to_setting_map) do
      if storage.config.upgrade_limit_levels[entity_type] ~= get_upgrade_limit_level(setting_name) then
        reinitialize_quality_control_storage()
        break
      end
    end
  else
    upgrade_settings.on_setting_changed(name)
  end
end

-- A server may have migrated the save while a player was offline. Resuming
-- it in single-player has no join event. In multiplayer, only the shared
-- migration tick can deliver here, never a joining client's local on_load.
local function first_tick_with_pending_notifications(event)
  if storage.notify_settings_on_tick or not game.is_multiplayer() then
    notifications.notify_connected_players()
    storage.notify_settings_on_tick = nil
  end
  script.on_event(defines.events.on_tick, celebrations.on_tick)
  celebrations.on_tick(event)
end

local function register_event_handlers()
  local on_tick = storage.pending_settings_notifications and first_tick_with_pending_notifications or celebrations.on_tick
  script.on_event(defines.events.on_tick, on_tick)
  script.on_event(defines.events.on_player_joined_game, notifications.on_player_joined_game)
  -- Keep upgrades in their usual event phase, after on_tick handlers have
  -- read circuit values. Check every tick so a pass can shift by just one.
  script.on_nth_tick(1, core.process_due_batch)
  script.on_event(defines.events.on_string_translated, upgrade_chat.on_string_translated)
  script.on_event(defines.events.on_player_left_game, upgrade_chat.clear_player)
  script.on_event(defines.events.on_player_removed, function(event)
    notifications.on_player_removed(event)
    upgrade_music.on_player_removed(event)
    upgrade_chat.clear_player(event)
  end)
  -- Entity creation events (with player force filters for the events that support it)
  script.on_event(defines.events.on_built_entity, core.on_entity_created, {{filter = "force", force = "player"}})
  script.on_event(defines.events.on_robot_built_entity, core.on_robot_built_entity, {{filter = "force", force = "player"}})
  script.on_event(defines.events.on_space_platform_built_entity, core.on_entity_created, {{filter = "force", force = "player"}})
  script.on_event(defines.events.script_raised_built, core.on_entity_created)
  script.on_event(defines.events.script_raised_revive, core.on_entity_created)
  script.on_event(defines.events.on_entity_cloned, core.on_entity_cloned)

  -- Entity destruction events (with player force filters for the events that support it)
  script.on_event(defines.events.on_player_mined_entity, core.on_entity_destroyed)
  script.on_event(defines.events.on_robot_mined_entity, core.on_entity_destroyed)
  script.on_event(defines.events.on_space_platform_mined_entity, core.on_entity_destroyed)
  script.on_event(defines.events.on_entity_died, core.on_entity_destroyed, {{filter = "force", force = "player"}})
  script.on_event(defines.events.script_raised_destroy, core.on_entity_destroyed)

  -- Quality control inspect shortcut
  script.on_event("quality-control-inspect-entity", function(event)
    local player = game.get_player(event.player_index)
    if player then
      notifications.show_entity_quality_info(
        player,
        core.get_entity_info
      )
    end
  end)

  -- Surface lifecycle events for exclusion cache
  script.on_event(defines.events.on_surface_created, exclusions.on_surface_created)
  script.on_event(defines.events.on_surface_deleted, function(event)
    exclusions.on_surface_deleted(event)
    core.on_surface_deleted(event)
  end)
  script.on_event(defines.events.on_surface_renamed, exclusions.on_surface_renamed)
  script.on_event(defines.events.on_surface_imported, exclusions.on_surface_imported)

  script.on_event(defines.events.on_runtime_mod_setting_changed, on_setting_changed)
end

-- Register console command
commands.add_command("quality-control-init", "Reinitialize Quality Control storage and rescan all machines", reinitialize_quality_control_storage)

-- New games and first installations use the player's chosen Map defaults.
script.on_init(function()
  reinitialize_quality_control_storage()
  register_event_handlers()
end)

script.on_configuration_changed(function(event)
  local change = event.mod_changes and event.mod_changes[script.mod_name]
  local previous = storage.config
  local migrated = false
  if previous then
    importing_settings = true
    -- Early 3.0 builds already stored the percentage, but had no scaling mode.
    upgrade_settings.migrate_quality_cost(previous.settings_data)
    if change and change.old_version then
      migrate_upgrade_limits_to_runtime_settings(previous)
      -- Only pre-3.0 saves need Startup values imported into Map settings.
      if previous.settings_data and tonumber(change.old_version:match("^%d+")) < 3 then
        migrated = upgrade_settings.migrate(previous.settings_data, storage.quality_control_entities or {})
      end
    end
    importing_settings = false
  end

  reinitialize_quality_control_storage()
  if migrated then
    storage.hourly_settings_migrated = true
    notifications.schedule_settings_notification()
  end
  register_event_handlers()
end)

-- Handle save game loading (on_load())
-- It gives the mod the opportunity to rectify potential differences in local state introduced by the save/load cycle.
-- Access to the game object is not available.
-- The storage table can be accessed and is safe to read from, but not write to, as doing so will lead to an error.
-- The only legitimate uses of this step are these:
-- - Re-setup metatables not registered with LuaBootstrap::register_metatable, as they are not persisted through the save/load cycle.
-- - Re-setup conditional event handlers, meaning subscribing to an event only when some condition is met to save processing time.
-- - Create local references to data stored in the storage table.
-- For all other purposes, LuaBootstrap::on_init, LuaBootstrap::on_configuration_changed, or migrations should be used instead.
-- no events will be raised for a mod it has finished on_init() or on_load()
-- storage is persisted between loaded games, but local variables that hook into storage need to be setup here
script.on_load(function()
  -- Very early releases had no stored config. The rebuild creates it.
  if storage.config and storage.config.settings_data then core.initialize() end
  register_event_handlers()
end)
