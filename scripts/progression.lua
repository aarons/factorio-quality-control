-- Sample production time and, when enabled, individual turret damage.
local progression = {}

local ticks_per_hour = 60 * 60 * 60
local config

function progression.initialize(settings_data)
  config = settings_data
end

-- Store only the earned bonus so a change to the hourly base takes effect
-- immediately for every entity and module slot, including dormant slots.
function progression.hourly_chance(bonus)
  return config.base_percentage_chance + bonus
end

function progression.failure_increase(hours)
  return config.base_percentage_chance * (config.accumulation_percentage / 100) * hours
end

-- Shared with inspection so looking at a machine never advances its clock.
function progression.machine_rate(entity)
  if entity.status ~= defines.entity_status.working then return 0 end

  local speed_scaling = config.crafting_speed_scaling
  if speed_scaling == "cube-root" then
    return entity.crafting_speed ^ (1 / 3)
  elseif speed_scaling == "square-root" then
    return math.sqrt(entity.crafting_speed)
  elseif speed_scaling == "linear" then
    return entity.crafting_speed
  end
  return 1
end

function progression.turret_hours(entity)
  return entity.damage_dealt / config.turret_damage_per_manufacturing_hour
end

function progression.sample_turret_hours(entity_info)
  local hours = progression.turret_hours(entity_info.entity)
  local previous = entity_info.last_damage_hours or hours
  entity_info.last_damage_hours = hours
  return math.max(0, hours - previous)
end

function progression.sample_machine_hours(entity_info, tick)
  -- The current status and speed represent the interval since this machine's
  -- last visit. Even an idle sample consumes its interval. Older saves with
  -- no timestamp start here, without claiming any time before this visit.
  local previous = entity_info.last_checked_tick or tick
  entity_info.last_checked_tick = tick
  if tick <= previous then return 0 end
  return (tick - previous) / ticks_per_hour * progression.machine_rate(entity_info.entity)
end

return progression
