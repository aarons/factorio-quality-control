-- Loaded ONLY into the runner's temporary Quality Control copy. Reads existing
-- tracking state without registering entities or calling production processing.
-- luacheck: globals helpers
local notifications = require("scripts.notifications")
local upgrade_sounds = require("scripts.upgrade_sounds")

local function info(entity)
  return assert(storage.quality_control_entities[entity.unit_number], "QC_TEST FAIL: host not tracked")
end

remote.add_interface("qc-test", {
  cached_settings = function()
    return storage.config.settings_data
  end,
  quality_multiplier = function(quality)
    return storage.quality_multipliers[prototypes.quality[quality].level]
  end,
  set_map_setting = function(name, value)
    settings.global[name] = {value = value}
  end,
  validate_upgrade_sounds = function()
    local paths = {}
    local count = 0
    for _, value in ipairs(upgrade_sounds.values) do
      for note = 1, 48 do
        local path = upgrade_sounds.path(value, note)
        assert(helpers.is_valid_sound_path(path), "QC_TEST FAIL: invalid upgrade sound " .. tostring(path))
        if not paths[path] then
          paths[path] = true
          count = count + 1
        end
      end
    end
    return count
  end,
  snapshot = function(entity)
    local state = info(entity)
    local lines = {}
    notifications.test_append_module_info(lines, entity, state)
    return {
      failure_bonus = state.failure_bonus,
      damage_hours = state.last_damage_hours,
      uses_turret_damage = state.uses_turret_damage,
      bonuses = state.module_failure_bonuses,
      bookmark = state.module_last_seen_meter,
      host_bookmark = state.last_seen_meter,
      meter = storage.surface_meters[entity.surface_index] or 0,
      inspection = lines,
      batch_index = storage.batch_index,
      last_checked_tick = state.last_checked_tick,
      next_batch_tick = storage.next_batch_tick,
      queue = storage.entity_list,
    }
  end,
  seed_bonuses = function(entity, bonuses)
    info(entity).module_failure_bonuses = bonuses
  end,
  seed_legacy_chance = function(entity, bonus)
    local state = info(entity)
    state.chance_to_change = state.chance_to_change + bonus
  end,
  guarantee_host_upgrade = function(entity)
    -- Even one tick of work must guarantee the next roll.
    info(entity).failure_bonus = 1000000000
  end,
  prevent_first_upgrade = function(entity)
    info(entity).failure_bonus = -storage.config.settings_data.base_percentage_chance
  end,
  is_tracked = function(entity)
    return storage.quality_control_entities[entity.unit_number] ~= nil
  end,
  upgrade_count = function(name)
    return storage.aggregate_notifications.accumulated_changes[name] or 0
  end,
  set_limit = function(group, limit)
    settings.global["upgrade-limit-" .. group] = {value = limit}
  end,
  set_batch_size = function(size)
    -- Runtime settings may only be changed by their owning mod.
    settings.global["batch-entities-per-tick"] = {value = size}
  end,
})
