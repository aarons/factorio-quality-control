-- The Map settings used to calculate upgrade chances. Keep the same settings
-- and multiplier tables during play so the processing loop sees changes directly.
local upgrade_settings = {}

local accumulation_rates = {none = 0, low = 20, medium = 50, high = 100}

-- Extra work per quality level, stored as a fraction in both old and new saves.
local difficulty_costs = {
  none = 0, ["very-low"] = 0.1, low = 0.2, medium = 0.5,
  high = 1, ["very-high"] = 2, extreme = 5, maximum = 10,
}

-- These settings affect which entities and module slots need tracking.
local tracking_settings = {
  ["change-modules-with-entity"] = "change_modules_with_entity",
  ["quality_control_skip_hidden_qualities"] = "skip_hidden_qualities",
  ["quality_control_hidden_qualities_sticky"] = "sticky_hidden_qualities",
}

local function update_quality_multipliers(cost)
  local quality = prototypes.quality["normal"]
  while quality do
    storage.quality_multipliers[quality.level] = (1 + cost) ^ quality.level
    quality = quality.next
  end
end

local readers = {
  ["percentage-chance-of-change"] = function(config, value)
    config.base_percentage_chance = value
  end,
  ["quality-chance-accumulation-rate"] = function(config, value)
    config.accumulation_percentage = accumulation_rates[value]
  end,
  ["quality-increase-cost"] = function(config, value)
    local cost = difficulty_costs[value]
    if config.quality_increase_cost ~= cost then
      config.quality_increase_cost = cost
      update_quality_multipliers(cost)
    end
  end,
  ["crafting-speed-scaling"] = function(config, value)
    config.crafting_speed_scaling = value
  end,
}

function upgrade_settings.read_all(config)
  storage.quality_multipliers = {}
  for name, field in pairs(tracking_settings) do
    config[field] = settings.global[name].value
  end
  for name, read in pairs(readers) do
    read(config, settings.global[name].value)
  end
end

function upgrade_settings.tracking_changed(name)
  local field = tracking_settings[name]
  return field and storage.config.settings_data[field] ~= settings.global[name].value
end

function upgrade_settings.on_setting_changed(name)
  local read = readers[name]
  if read then
    read(storage.config.settings_data, settings.global[name].value)
  end
end

local function set_map_value(name, value)
  if value ~= nil and settings.global[name].value ~= value then
    settings.global[name] = {value = value}
  end
end

-- Before the checkbox existed, the minutes version divided out crafting
-- speed. The hours versions counted completed recipes at their full value.
local function previous_speed_scaling(previous)
  if previous.crafting_speed_scaling then
    return previous.crafting_speed_scaling
  end
  if previous.crafting_speed_affects_progression ~= nil then
    return previous.crafting_speed_affects_progression and "linear" or "none"
  end
  return previous.manufacturing_minutes_for_change and "none" or "linear"
end

-- Pick the highest preset that won't make the save harder.
local function difficulty_preset(previous_cost)
  local choice = "none"
  for name, cost in pairs(difficulty_costs) do
    if cost <= previous_cost and cost > difficulty_costs[choice] then
      choice = name
    end
  end
  return choice
end

-- Convert the old records before the single configuration rebuild. Only the
-- bonuses are carried forward. Historical time and meter readings are not.
function upgrade_settings.migrate(previous, entities)
  for name, field in pairs(tracking_settings) do
    set_map_value(name, previous[field])
  end
  set_map_value("turret-damage-per-manufacturing-hour", previous.turret_damage_per_manufacturing_hour)
  if previous.quality_increase_cost then
    set_map_value("quality-increase-cost", difficulty_preset(previous.quality_increase_cost))
  end

  -- Before the mode selector, turrets always used their own damage, even
  -- when the separate switch for contributing to other buildings was off.
  if previous.turret_upgrade_behavior then
    set_map_value("turret-upgrade-behavior", previous.turret_upgrade_behavior)
  elseif previous.turret_damage_per_manufacturing_hour ~= nil then
    set_map_value("turret-upgrade-behavior", "damage")
  end

  local hours = previous.manufacturing_hours_for_change
  if not hours and previous.manufacturing_minutes_for_change then
    hours = previous.manufacturing_minutes_for_change / 60
  end
  local base = previous.base_percentage_chance
  if storage.hourly_settings_migrated or not hours or hours <= 0 or not base then
    return false
  end

  set_map_value("percentage-chance-of-change", base / hours)
  for name, rate in pairs(accumulation_rates) do
    if previous.accumulation_percentage == rate then
      set_map_value("quality-chance-accumulation-rate", name)
    end
  end
  set_map_value("crafting-speed-scaling", previous_speed_scaling(previous))

  for _, info in pairs(entities) do
    if info.chance_to_change then
      info.failure_bonus = math.max(0, info.chance_to_change - base) / hours
    end
    -- Slots can be empty or beyond the host's current inventory size.
    if info.module_failure_bonuses then
      for slot, bonus in pairs(info.module_failure_bonuses) do
        info.module_failure_bonuses[slot] = bonus / hours
      end
    end
  end
  return true
end

return upgrade_settings
