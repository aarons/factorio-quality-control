-- The Map settings used to calculate upgrade chances. Keep the same settings
-- and multiplier tables during play so the processing loop sees changes directly.
local upgrade_settings = {}

local accumulation_rates = {none = 0, low = 20, medium = 50, high = 100}

-- Keep the saved preset names even though the menu shows just percentages.
local cost_presets = {
  ["very-low"] = 0.1, low = 0.2, medium = 0.5,
  high = 1, ["very-high"] = 2, extreme = 5, maximum = 10,
}

-- These settings affect which entities and module slots need tracking.
local tracking_settings = {
  ["change-modules-with-entity"] = "change_modules_with_entity",
  ["quality_control_skip_hidden_qualities"] = "skip_hidden_qualities",
  ["quality_control_hidden_qualities_sticky"] = "sticky_hidden_qualities",
}

local function quality_multiplier(scaling, cost, level)
  if scaling == "linear" then
    return 1 + cost * level
  elseif scaling == "compounding" then
    return (1 + cost) ^ level
  end
  return 1
end

-- Read both settings together and update the table held by the processing loop.
local function read_quality_cost(config)
  local scaling = settings.global["quality-cost-scaling"].value
  local cost = cost_presets[settings.global["quality-increase-cost"].value]
  config.quality_cost_scaling = scaling
  config.quality_increase_cost = cost

  local quality = prototypes.quality["normal"]
  while quality do
    storage.quality_multipliers[quality.level] = quality_multiplier(scaling, cost, quality.level)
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
  ["crafting-speed-scaling"] = function(config, value)
    config.crafting_speed_scaling = value
  end,
}

function upgrade_settings.read_all(config)
  storage.quality_multipliers = {}
  read_quality_cost(config)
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
  if name == "quality-cost-scaling" or name == "quality-increase-cost" then
    read_quality_cost(storage.config.settings_data)
  elseif read then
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

-- Older saves always compounded. Round down to the nearest preset and
-- disable scaling if even the smallest increase would make the save harder.
function upgrade_settings.migrate_quality_cost(previous)
  if not previous or previous.quality_cost_scaling or not previous.quality_increase_cost then return end

  local choice
  for name, cost in pairs(cost_presets) do
    if cost <= previous.quality_increase_cost and (not choice or cost > cost_presets[choice]) then
      choice = name
    end
  end
  set_map_value("quality-cost-scaling", choice and "compounding" or "none")
  set_map_value("quality-increase-cost", choice)
end

-- Convert the old records before the single configuration rebuild. Only the
-- bonuses are carried forward. Historical time and meter readings are not.
function upgrade_settings.migrate(previous, entities)
  for name, field in pairs(tracking_settings) do
    set_map_value(name, previous[field])
  end
  set_map_value("turret-damage-per-manufacturing-hour", previous.turret_damage_per_manufacturing_hour)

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
