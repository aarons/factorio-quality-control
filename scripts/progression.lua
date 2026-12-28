-- Primary entities earn progression from sampled working time or turret damage.
local progression = {}

local ticks_per_hour = 60 * 60 * 60
local turret_damage_per_hour
local speed_scaling

function progression.initialize(settings_data)
  turret_damage_per_hour = settings_data.turret_damage_per_manufacturing_hour
  speed_scaling = settings_data.crafting_speed_scaling
end

-- Shared with inspection so looking at a machine never advances its clock.
function progression.machine_rate(entity)
  if entity.status ~= defines.entity_status.working then return 0 end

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
  return entity.damage_dealt / turret_damage_per_hour
end

function progression.sample_hours(entity_info, tick)
  local entity = entity_info.entity
  if entity_info.is_turret then
    local hours = progression.turret_hours(entity)
    local previous = entity_info.last_damage_hours or hours
    entity_info.last_damage_hours = hours
    return math.max(0, hours - previous)
  end

  -- The current status and speed represent the interval since this machine's
  -- last visit. Even an idle sample consumes its interval. Older saves with
  -- no timestamp start here, without claiming any time before this visit.
  local previous = entity_info.last_checked_tick or tick
  entity_info.last_checked_tick = tick
  if tick <= previous then return 0 end
  return (tick - previous) / ticks_per_hour * progression.machine_rate(entity)
end

return progression
