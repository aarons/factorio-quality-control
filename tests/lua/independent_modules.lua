-- Engine globals and randomness are replaced only in this isolated test process.
-- luacheck: globals game math defines data script commands
local core = require("scripts.core")
local module_upgrades = require("scripts.module_upgrades")
local notifications = require("scripts.notifications")

local tests = {}
local next_id = 0
local random_calls = 0
local roll = 0.99
local alerts = {}
local printed = {}
local ticks_per_hour = 60 * 60 * 60
defines = {entity_status = {working = 1, no_power = 2, full_output = 3}}

local function equal(actual, expected)
  assert(actual == expected, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function near(actual, expected)
  assert(math.abs(actual - expected) < 1e-9, "expected " .. expected .. ", got " .. actual)
end

local function reset(mode)
  next_id, random_calls, roll = 0, 0, 0.99
  alerts, printed = {}, {}
  prototypes = {quality = {}, item = {["speed-module"] = {localised_name = "Speed module"}}, get_history = function() return nil end}
  local previous
  for level, name in ipairs({"normal", "uncommon", "rare", "epic", "legendary"}) do
    local quality = {name = name, level = level - 1, localised_name = name, chain_probability = 0.1, color = {r = 1, g = 1, b = 1}}
    prototypes.quality[name] = quality
    if previous then previous.next = quality end
    previous = quality
  end
  local config = {
    change_modules_with_entity = mode or "independent", base_percentage_chance = 1,
    accumulation_percentage = 100, turret_upgrade_behavior = "factory-activity",
    crafting_speed_scaling = "none", turret_damage_per_manufacturing_hour = 36000,
    skip_hidden_qualities = false, sticky_hidden_qualities = true,
  }
  storage = {
    quality_control_entities = {}, entity_list = {}, entity_list_index = {}, batch_index = 1,
    surface_meters = {}, surface_primary_counts = {}, excluded_surfaces = {},
    primary_entity_count = 0, secondary_entity_count = 0,
    aggregate_notifications = {accumulated_changes = {}, last_notification_tick = 0},
    quality_multipliers = {[0] = 1, 1, 1, 1, 1},
    config = {settings_data = config, is_tracked_type = {}, can_attempt_quality_change = {}, upgrade_limit_levels = {}},
  }
  for _, kind in ipairs({"beacon", "lab", "assembling-machine", "furnace", "rocket-silo", "ammo-turret", "inserter", "electric-pole"}) do
    storage.config.is_tracked_type[kind] = true
    storage.config.can_attempt_quality_change[kind] = true
    storage.config.upgrade_limit_levels[kind] = 999
  end
  settings = {
    global = {["batch-entities-per-tick"] = {value = 10}},
    get_player_settings = function()
      local preferences = {["quality-change-entity-alerts-enabled"] = {value = true}, ["quality-change-aggregate-alerts-enabled"] = {value = true}}
      for _, style in ipairs({"chat", "gps", "floating-text", "halo", "rainbow", "badge", "bubbles", "sound"}) do
        preferences["quality-change-" .. style .. "-enabled"] = {value = false}
      end
      return preferences
    end,
  }
  game = {forces = {player = {}}, players = {{
    print = function(message) printed[#printed + 1] = message end,
    add_custom_alert = function(entity, icon, message) alerts[#alerts + 1] = {entity = entity, icon = icon, message = message} end,
  }}, tick = 0}
  game.players[1].force = game.forces.player
  game.connected_players = game.players
  math.random = function(low)
    if low then return 1 end
    random_calls = random_calls + 1
    return type(roll) == "function" and roll(random_calls) or roll
  end
  core.initialize()
end

local function stack(quality, count)
  if not quality then return {valid_for_read = false} end
  local item = {
    valid_for_read = true, is_module = true, name = "speed-module", count = count or 1,
    quality = prototypes.quality[quality], health = 0.7, spoil_percent = 0.3,
    prototype = {localised_name = "Speed module", get_spoil_ticks = function() return 100 end},
  }
  item.can_set_stack = function() return not item.reject end
  item.set_stack = function(definition)
    if item.fail then return false end
    item.name, item.count, item.quality = definition.name, definition.count, prototypes.quality[definition.quality]
    item.health, item.spoil_percent = definition.health, definition.spoil_percent
    return true
  end
  item.clear = function() item.valid_for_read = false end
  return item
end

local function host(kind, quality, slots)
  next_id = next_id + 1
  local entity = {
    unit_number = next_id, valid = true, type = kind or "beacon", name = kind or "beacon",
    quality = prototypes.quality[quality or "legendary"], force = game.forces.player,
    surface_index = 1, surface = {index = 1, valid = true}, destructible = true,
    prototype = {selectable_in_game = true, items_to_place_this = {{name = "beacon"}}, name = kind or "beacon"},
    inventory = slots, energy = 0, status = defines.entity_status.working, crafting_speed = 1,
  }
  if kind == "ammo-turret" then
    entity.status, entity.crafting_speed, entity.damage_dealt = nil, nil, 0
  end
  entity.get_module_inventory = function() return entity.inventory end
  entity.to_be_deconstructed = function() return entity.suspended end
  entity.to_be_upgraded = function() return false end
  entity.order_upgrade = function(order) entity.target_quality = order.target.quality; return true end
  entity.apply_upgrade = function()
    -- Match synchronous engine destruction/build callbacks, with a changed slot count.
    local inventory = entity.replacement_inventory or entity.inventory
    if entity.replacement_inventory == false then inventory = nil end
    local replacement = host(entity.type, entity.target_quality, inventory)
    replacement.surface_index, replacement.surface = entity.surface_index, entity.surface
    core.on_entity_destroyed({entity = entity})
    entity.valid = false
    core.on_entity_created({entity = replacement})
    entity.replacement = replacement
    return replacement
  end
  if slots then
    slots.insert = function(definition)
      for i = 1, #slots do
        if not slots[i].valid_for_read then slots[i] = stack(definition.quality, definition.count); return definition.count end
      end
      return 0
    end
  end
  return entity
end

local function track(entity)
  local info = core.get_entity_info(entity)
  assert(type(info) == "table", tostring(info))
  return info
end

local function visit(info, meter, suspended)
  storage.surface_meters[info.surface_index] = meter
  local changes = {}
  local count = module_upgrades.process(info, info.entity.inventory, suspended, changes)
  return changes, count
end

function tests.slot_progression()
  reset()
  local entity = host(nil, nil, {stack("normal"), stack("normal", 3)})
  local info = track(entity)
  visit(info, 2)
  equal(info.module_failure_bonuses[1], 2)
  equal(info.module_failure_bonuses[2], 2)
  roll = function(call) return call == 3 and 0 or 0.99 end
  local changes = visit(info, 3)
  equal(info.module_failure_bonuses[1], 0)
  equal(info.module_failure_bonuses[2], 3)
  equal(changes["speed-module"], 1)
  equal(entity.inventory[1].quality.name, "uncommon")
  roll = 0
  visit(info, 4)
  equal(entity.inventory[2].count, 3)
  equal(entity.inventory[2].health, 0.7)
  equal(entity.inventory[2].spoil_percent, 0.3)
end

function tests.empty_and_resized_slots()
  reset()
  local entity = host(nil, nil, {stack("normal"), stack("normal"), stack("normal"), stack("normal")})
  local info = track(entity)
  info.module_failure_bonuses = {1, 2, 3, 4}
  entity.inventory = {stack(), stack("normal")}
  local _, count = visit(info, 1)
  equal(count, 2)
  equal(#info.module_failure_bonuses, 4)
  equal(info.module_failure_bonuses[1], 1)
  equal(info.module_failure_bonuses[2], 3)
  equal(info.module_failure_bonuses[4], 4)
  entity.inventory = nil
  visit(info, 10)
  entity.inventory = {stack("normal"), stack(), stack("normal"), stack("normal"), stack("normal")}
  visit(info, 11)
  equal(info.module_failure_bonuses[1], 2)
  equal(info.module_failure_bonuses[3], 4)
  equal(info.module_failure_bonuses[4], 5)
  equal(info.module_failure_bonuses[5], 1)
  entity.inventory[1] = stack("rare")
  visit(info, 12)
  equal(info.module_failure_bonuses[1], 3)
end

function tests.meter_rules()
  reset()
  storage.surface_meters[1] = 100
  local info = track(host(nil, nil, {stack("normal")}))
  visit(info, 100)
  equal(random_calls, 0)
  visit(info, 101)
  equal(info.module_failure_bonuses[1], 1)
  visit(info, 150, true)
  visit(info, 151)
  equal(info.module_failure_bonuses[1], 2)
  info.entity.surface_index, info.entity.surface = 2, {index = 2, valid = true}
  storage.surface_meters[2] = 1000
  core.batch_process_entities()
  equal(info.module_failure_bonuses[1], 2)
  equal(info.module_last_seen_meter, 1000)
  storage.surface_meters[2] = 1001
  core.batch_process_entities()
  equal(info.module_failure_bonuses[1], 3)
end

function tests.quality_paths()
  reset()
  prototypes.quality.uncommon.hidden = true
  storage.config.settings_data.skip_hidden_qualities = true
  core.initialize()
  local entity = host(nil, nil, {stack("normal"), stack("uncommon"), stack("legendary")})
  local info = track(entity)
  roll = 0
  visit(info, 1)
  equal(entity.inventory[1].quality.name, "rare")
  equal(entity.inventory[2].quality.name, "uncommon")
  equal(random_calls, 1)
  equal(info.module_failure_bonuses[2], 0)
  equal(info.module_failure_bonuses[3], 0)
end

function tests.technical_failure()
  reset()
  local item = stack("normal", 2)
  local info = track(host(nil, nil, {item}))
  info.module_failure_bonuses = {5}
  roll = 0
  item.reject = true
  equal(next((visit(info, 1))), nil)
  item.reject, item.fail = false, true
  equal(next((visit(info, 2))), nil)
  equal(info.module_failure_bonuses[1], 5)
  equal(item.count, 2)
  equal(item.quality.name, "normal")
  equal(#alerts, 0)
end

function tests.batch_budget()
  for _, case in ipairs({{1, 4, 1}, {10, 4, 2}, {10, 3, 3}}) do
    reset()
    settings.global["batch-entities-per-tick"].value = case[1]
    local infos = {}
    for i = 1, 5 do
      local slots = {}
      for j = 1, case[2] do slots[j] = stack(j % 2 == 0 and "legendary" or nil) end
      infos[i] = track(host(nil, nil, slots))
    end
    storage.surface_meters[1] = 1
    core.batch_process_entities()
    for i = 1, 5 do equal(infos[i].module_last_seen_meter, i <= case[3] and 1 or 0) end
  end
  reset()
  local info = track(host(nil, nil, {stack("normal")}))
  storage.surface_meters[1] = 1
  core.batch_process_entities()
  equal(random_calls, 1)
  equal(storage.batch_index, 1)
  equal(info.module_failure_bonuses[1], 1)
end

function tests.batch_schedule()
  -- Interleave surfaces, ending the pass with either a partial or exact batch.
  for _, count in ipairs({3, 4}) do
    reset()
    settings.global["batch-entities-per-tick"].value = 2
    storage.ticks_between_batches = 10
    storage.next_batch_tick = 10
    local draws = 0
    math.random = function(low, high)
      equal(low, 0)
      equal(high, 3)
      draws = draws + 1
      return draws == 1 and 3 or 0
    end
    local function visit_tick(tick)
      game.tick = tick
      core.process_due_batch({tick = tick})
    end
    visit_tick(10) -- Empty queues don't choose delays.
    equal(draws, 0)
    local machines = {}
    for i = 1, count do
      local entity = host("assembling-machine", "legendary")
      entity.surface_index = i % 2 + 1
      machines[i] = track(entity)
    end
    visit_tick(11)
    equal(storage.batch_index, 3)
    equal(storage.next_batch_tick, 21)
    equal(draws, 0)
    visit_tick(21)
    equal(storage.batch_index, 1)
    equal(storage.next_batch_tick, 34)
    equal(draws, 1)
    core.initialize() -- Reload midway through a pending delay.
    for tick = 22, 33 do visit_tick(tick) end
    equal(machines[1].last_checked_tick, 11)
    equal(machines[3].last_checked_tick, 21)
    visit_tick(34)
    equal(machines[1].last_checked_tick, 34)
    equal(storage.next_batch_tick, 44)
    visit_tick(44)
    equal(draws, 2)
    equal(storage.next_batch_tick, 54)
    -- On surface 2 the machines have worked from tick 10 to ticks 34 and 44.
    near(storage.surface_meters[2], (24 + 34) / 2 / ticks_per_hour)
  end
end

function tests.periodic_machine()
  reset()
  local machine = host("assembling-machine", "legendary")
  local info = track(machine)
  storage.ticks_between_batches = 60
  storage.next_batch_tick = 58
  -- The first two visits see idle tick 58. A two-tick delay shifts the third
  -- visit to working tick 0 in the next cycle.
  local delays = {0, 2, 1}
  local draws = 0
  math.random = function(low, high)
    equal(low, 0)
    equal(high, 3)
    draws = draws + 1
    return delays[draws]
  end
  for tick = 1, 180 do
    game.tick = tick
    machine.status = tick % 60 < 30 and defines.entity_status.working or defines.entity_status.full_output
    core.process_due_batch({tick = tick})
    if tick < 180 then equal(storage.surface_meters[1], nil) end
  end
  equal(draws, 3)
  equal(info.last_checked_tick, 180)
  equal(storage.next_batch_tick, 241)
  near(storage.surface_meters[1], 62 / ticks_per_hour)
end

function tests.capped_and_disabled_hosts()
  reset()
  storage.config.upgrade_limit_levels.beacon = 3
  local entity = host(nil, "rare", {stack("epic")})
  track(entity)
  local empty = track(host(nil, "legendary", {stack()}))
  local unrelated = host("electric-pole", "rare")
  track(unrelated)
  storage.surface_meters[1] = 1
  roll = 0
  core.batch_process_entities()
  equal(entity.inventory[1].quality.name, "legendary")
  equal(storage.quality_control_entities[empty.entity.unit_number], empty)
  storage.config.upgrade_limit_levels["electric-pole"] = 3
  core.batch_process_entities()
  equal(storage.quality_control_entities[unrelated.unit_number], nil)
  storage.config.can_attempt_quality_change.beacon = false
  storage.config.upgrade_limit_levels.beacon = 1
  storage.surface_meters[1] = 2
  core.batch_process_entities()
  equal(storage.quality_control_entities[entity.unit_number], nil)
end

function tests.primary_secondary_credits()
  reset()
  local primary = host("assembling-machine", "legendary", {stack("normal")})
  local primary_info = track(primary)
  local secondary = track(host(nil, nil, {stack("normal")}))
  game.tick = 2 * ticks_per_hour
  core.batch_process_entities()
  equal(primary_info.module_failure_bonuses[1], 2)
  equal(secondary.module_failure_bonuses[1], 2)
  equal(storage.surface_primary_counts[1], 1)
  equal(storage.surface_meters[1], 2)
  storage.config.can_attempt_quality_change["assembling-machine"] = false
  storage.config.upgrade_limit_levels["assembling-machine"] = 1
  game.tick = 3 * ticks_per_hour
  core.batch_process_entities()
  equal(primary_info.module_failure_bonuses[1], 2)
  equal(storage.surface_meters[1], 3)
end

function tests.working_samples()
  reset()
  game.tick = 100 * ticks_per_hour
  local machine = host("assembling-machine", "normal")
  machine.crafting_speed = 64
  local info = track(machine)
  core.batch_process_entities() -- No elapsed time, even on an old map.
  for _, status in ipairs({defines.entity_status.no_power, defines.entity_status.full_output}) do
    machine.status = status
    game.tick = game.tick + ticks_per_hour
    core.batch_process_entities()
  end
  machine.status = defines.entity_status.working
  machine.suspended = true
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  equal(random_calls, 0)
  equal(storage.surface_meters[1], nil)
  equal(info.failure_bonus, 0)

  machine.suspended = false
  game.tick = game.tick + ticks_per_hour / 4
  core.initialize() -- Reload with a partially elapsed interval.
  core.batch_process_entities()
  core.batch_process_entities() -- A second visit on the same tick pays nothing.
  equal(random_calls, 1)
  equal(info.failure_bonus, 0.25)
  equal(storage.surface_meters[1], 0.25)

  -- Moving to a new surface rebases the clock, as does a pre-update save
  -- without a sampling timestamp.
  machine.surface_index, machine.surface = 2, {index = 2, valid = true}
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  equal(storage.surface_primary_counts[1], 0)
  equal(storage.surface_primary_counts[2], 1)
  info.last_checked_tick = nil
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  equal(storage.surface_meters[2], nil)
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  equal(storage.surface_meters[2], 1)
end

function tests.speed_scaling()
  for _, case in ipairs({
    {"none", 64, 1}, {"cube-root", 64, 4}, {"square-root", 64, 8}, {"linear", 64, 64},
    {"none", 0.25, 1}, {"cube-root", 0.125, 0.5}, {"square-root", 0.25, 0.5}, {"linear", 0.25, 0.25},
    {"square-root", 65536, 256}, {"linear", 65536, 65536},
  }) do
    local scaling, speed, multiplier = table.unpack(case)
    reset()
    storage.config.settings_data.crafting_speed_scaling = scaling
    storage.quality_multipliers[1] = 2
    core.initialize()
    local machine = host("furnace", "uncommon")
    machine.crafting_speed = speed
    track(machine)
    -- An idle primary belongs in the divisor even while it contributes zero.
    local idle = host("rocket-silo", "normal")
    idle.status = defines.entity_status.no_power
    track(idle)
    game.tick = ticks_per_hour
    core.batch_process_entities()
    local credits = multiplier / storage.quality_multipliers[1]
    near(storage.surface_meters[1], credits / 2)
    equal(random_calls, 1)
    equal(machine.replacement ~= nil, roll < credits * 0.01)
  end
end

function tests.elapsed_time()
  -- Changing the batch interval must not change total work or failure bonuses.
  for _, intervals in ipairs({{216000}, {1, 107999, 108000}}) do
    reset()
    storage.config.settings_data.crafting_speed_scaling = "square-root"
    core.initialize()
    local silo = host("rocket-silo", "normal", {stack("normal")})
    silo.crafting_speed = 9
    local info = track(silo)
    local secondary = track(host("beacon", "normal"))
    for _, ticks in ipairs(intervals) do
      game.tick = game.tick + ticks
      core.batch_process_entities()
    end
    near(storage.surface_meters[1], 3)
    near(info.failure_bonus, 3)
    near(secondary.failure_bonus, 3)
    near(info.module_failure_bonuses[1], 3)
  end

  -- A quarter hour at speed 9 earns 0.75 credits and rolls at 0.75%.
  for _, sample in ipairs({0.0074, 0.0076}) do
    reset()
    storage.config.settings_data.crafting_speed_scaling = "square-root"
    core.initialize()
    local entity = host("assembling-machine", "normal")
    entity.crafting_speed = 9
    track(entity)
    roll = sample
    game.tick = ticks_per_hour / 4
    core.batch_process_entities()
    equal(entity.replacement ~= nil, sample < 0.0075)
  end
end

function tests.machine_inspection()
  reset()
  storage.config.settings_data.crafting_speed_scaling = "square-root"
  storage.quality_multipliers[4] = 2
  core.initialize()
  local machine = host("furnace", "legendary")
  machine.crafting_speed = 16
  track(machine)
  game.players[1].selected = machine
  game.tick = ticks_per_hour / 2
  notifications.show_entity_quality_info(game.players[1], core.get_entity_info)
  equal(printed[#printed][1], "quality-control.machine-credit-rate")
  equal(printed[#printed][2], "2")
  game.tick = ticks_per_hour
  core.batch_process_entities()
  equal(storage.surface_meters[1], 2)
  machine.status = defines.entity_status.full_output
  notifications.show_entity_quality_info(game.players[1], core.get_entity_info)
  equal(printed[#printed][2], "0")
end

local function check_turret_progression(behavior)
  reset()
  storage.config.settings_data.turret_upgrade_behavior = behavior
  core.initialize()
  local damage_mode = behavior == "damage"
  local machine = host("assembling-machine", "legendary", {stack("normal")})
  machine.status = defines.entity_status.no_power
  local machine_info = track(machine)
  local turret = host("ammo-turret", "normal")
  turret.damage_dealt = 72000
  local firing = track(turret)
  local quiet = track(host("ammo-turret", "normal"))
  local inserter = track(host("inserter", "normal"))

  -- Existing damage can increase the starting chance but never pays for a roll.
  game.tick = ticks_per_hour
  core.batch_process_entities()
  equal(random_calls, 0)
  equal(firing.failure_bonus, damage_mode and 2 or 0)
  equal(storage.surface_primary_counts[1], 1)

  -- Combat alone can only benefit the turret dealing the damage.
  turret.damage_dealt = 90000
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  equal(random_calls, damage_mode and 1 or 0)
  equal(firing.failure_bonus, damage_mode and 2.5 or 0)
  equal(quiet.failure_bonus, 0)
  equal(storage.surface_meters[1], nil)

  -- Half an hour of production overlaps a quarter hour of combat progress.
  machine.status = defines.entity_status.working
  turret.damage_dealt = 99000
  game.tick = game.tick + ticks_per_hour / 2
  core.batch_process_entities()
  equal(firing.failure_bonus, damage_mode and 2.75 or 0.5)
  equal(quiet.failure_bonus, damage_mode and 0 or 0.5)
  equal(storage.surface_meters[1], 0.5)
  equal(inserter.failure_bonus, 0.5)
  equal(machine_info.module_failure_bonuses[1], 0.5)

  -- A moved turret can't claim work from another surface or its new home's past.
  turret.surface_index, turret.surface = 2, {index = 2, valid = true}
  storage.surface_meters[2] = 20
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  equal(storage.surface_primary_counts[1], 1)
  equal(storage.surface_primary_counts[2] or 0, 0)
  equal(firing.failure_bonus, damage_mode and 2.75 or 0.5)
  core.on_entity_destroyed({entity = turret})
  core.on_entity_destroyed({entity = quiet.entity})
  equal(storage.surface_primary_counts[1], 1)
end

function tests.turret_factory_activity()
  check_turret_progression("factory-activity")
end

function tests.turret_damage()
  check_turret_progression("damage")
end

function tests.turret_damage_chance()
  -- At uncommon, 18,000 damage earns 0.25 hours, giving a 0.25% chance.
  for _, sample in ipairs({0.0024, 0.0026}) do
    reset()
    storage.config.settings_data.turret_upgrade_behavior = "damage"
    storage.config.settings_data.crafting_speed_scaling = "linear"
    storage.quality_multipliers[1] = 2
    core.initialize()
    local turret = host("ammo-turret", "uncommon")
    local info = track(turret)
    turret.damage_dealt = 18000
    roll = sample
    core.batch_process_entities()
    equal(turret.replacement ~= nil, sample < 0.0025)
    if not turret.replacement then equal(info.failure_bonus, 0.25) end
    equal(storage.surface_meters[1], nil)
  end
end

local function inspection_values(entity)
  printed = {}
  game.players[1].selected = entity
  notifications.show_entity_quality_info(game.players[1], core.get_entity_info)
  local values = {}
  for _, message in ipairs(printed) do values[message[1]] = message[2] end
  return values
end

function tests.turret_inspection()
  for _, behavior in ipairs({"factory-activity", "damage"}) do
    reset()
    storage.config.settings_data.turret_upgrade_behavior = behavior
    core.initialize()
    storage.surface_meters[1] = 5
    local turret = track(host("ammo-turret", "normal"))
    local inserter = track(host("inserter", "normal"))
    storage.surface_meters[1] = 5.75
    turret.entity.damage_dealt = 18000
    local values = inspection_values(turret.entity)
    equal(values["quality-control.credits-available"], behavior == "factory-activity" and "0.75" or nil)
    equal(values["quality-control.credits-earned"], behavior == "damage" and "0.50" or nil)
    equal(values["quality-control.machine-credit-rate"], nil)
    equal(inspection_values(inserter.entity)["quality-control.credits-available"], "0.75")
    -- Inspection doesn't spend the progress it displays.
    core.batch_process_entities()
    equal(turret.failure_bonus, behavior == "damage" and 0.5 or 0.75)
    equal(inserter.failure_bonus, 0.75)
  end
end

-- Load the shipped settings and capture the same callbacks Factorio calls when
-- opening a save after a mod update or changing a Map setting.
local function configuration_fixture()
  reset()
  settings.startup, settings.global = {}, {}
  local definitions = {}
  data = {extend = function(_, entries)
    for _, entry in ipairs(entries) do
      definitions[entry.name] = entry
      if entry.setting_type == "startup" then
        settings.startup[entry.name] = {value = entry.default_value}
      elseif entry.setting_type == "runtime-global" then
        settings.global[entry.name] = {value = entry.default_value}
      end
    end
  end}
  dofile("settings.lua")

  local callbacks = {entities = {}, scans = 0}
  defines.events = setmetatable({}, {__index = function(_, name) return name end})
  commands = {add_command = function(name, _, handler) callbacks[name] = handler end}
  script = {
    mod_name = "quality-control",
    on_init = function(handler) callbacks.init = handler end,
    on_load = function(handler)
      callbacks.load = function()
        local active_game = game
        game = nil -- Factorio makes game unavailable in on_load.
        handler()
        game = active_game
      end
    end,
    on_configuration_changed = function(handler) callbacks.rebuild = handler end,
    on_event = function(event, handler) callbacks[event] = handler end,
    on_nth_tick = function() end,
  }
  dofile("control.lua")
  game.players[1].index, game.players[1].connected, game.players[1].valid = 1, true, true
  game.connected_players = {game.players[1]}
  game.get_player = function(index) return game.players[index] end
  game.is_multiplayer = function() return #game.players > 1 end
  game.surfaces = {{
    index = 1, name = "nauvis", valid = true, planet = {},
    find_entities_filtered = function()
      callbacks.scans = callbacks.scans + 1
      return callbacks.entities
    end,
  }}
  callbacks.upgrade = function(old_version)
    callbacks.load()
    local new_version = old_version == "3.0.0" and "3.0.1" or "3.0.0"
    callbacks.rebuild({mod_changes = {[script.mod_name] = {old_version = old_version, new_version = new_version}}})
  end
  -- Simulate setting events raised by a mod's own writes during migration.
  local map_values = settings.global
  settings.global = setmetatable({}, {
    __index = map_values,
    __newindex = function(_, name, setting)
      map_values[name] = setting
      callbacks.on_runtime_mod_setting_changed({setting = name, setting_type = "runtime-global"})
    end,
  })
  callbacks.change = function(name, value)
    settings.global[name] = {value = value}
  end
  return callbacks, definitions
end

local function legacy_settings(chance, hours)
  local previous = storage.config.settings_data
  previous.base_percentage_chance = chance
  previous.manufacturing_hours_for_change = hours
  previous.accumulation_percentage = 20
  previous.quality_increase_cost = 0
  previous.crafting_speed_scaling = nil
  previous.crafting_speed_affects_progression = false
  previous.turret_upgrade_behavior = nil
  previous.turrets_contribute_credits = false
  return previous
end

local rate_setting = "percentage-chance-of-change"
local accumulation_setting = "quality-chance-accumulation-rate"
local cost_scaling_setting = "quality-cost-scaling"
local cost_setting = "quality-increase-cost"
local speed_setting = "crafting-speed-scaling"
local turret_setting = "turret-upgrade-behavior"

function tests.progression_settings()
  local callbacks, definitions = configuration_fixture()
  local map_settings = {}
  for _, definition in pairs(definitions) do
    if definition.setting_type == "runtime-global" then
      table.insert(map_settings, definition)
    end
  end
  table.sort(map_settings, function(a, b) return a.order < b.order end)
  for index, name in ipairs({rate_setting, accumulation_setting, cost_scaling_setting, cost_setting, speed_setting}) do
    equal(map_settings[index].name, name)
  end
  equal(definitions["manufacturing-hours-for-change"], nil)
  equal(definitions[rate_setting].min_value, 0.0000001)
  equal(definitions[rate_setting].max_value, 360000)
  equal(definitions[cost_scaling_setting].type, "string-setting")
  equal(definitions[cost_setting].type, "string-setting")
  for _, definition in pairs(definitions) do
    if definition.setting_type == "startup" then equal(definition.hidden, true) end
  end
  equal(table.concat(definitions[accumulation_setting].allowed_values, ","), "none,low,medium,high")
  equal(table.concat(definitions[cost_scaling_setting].allowed_values, ","), "none,linear,compounding")
  equal(table.concat(definitions[speed_setting].allowed_values, ","), "linear,square-root,cube-root,none")

  storage = {}
  settings.global["change-modules-with-entity"].value = "independent"
  local machine = host("assembling-machine", "uncommon", {stack("normal")})
  machine.crafting_speed = 64
  callbacks.entities = {machine}
  callbacks.init()
  equal(settings.global[rate_setting].value, 3)
  equal(settings.global[accumulation_setting].value, "low")
  equal(settings.global[cost_scaling_setting].value, "none")
  equal(settings.global[cost_setting].value, "medium")
  equal(storage.config.settings_data.quality_cost_scaling, "none")
  equal(storage.config.settings_data.quality_increase_cost, 0.5)
  equal(settings.global[speed_setting].value, "none")
  -- A 3.5% roll fails after the first hour, then succeeds at 3.6%.
  roll = 0.035
  game.tick = ticks_per_hour
  core.batch_process_entities()
  local info = storage.quality_control_entities[machine.unit_number]
  near(info.failure_bonus, 0.6)
  near(info.module_failure_bonuses[1], 0.6)
  equal(storage.surface_meters[1], 1)
  game.tick = 2 * ticks_per_hour
  core.batch_process_entities()
  equal(machine.replacement.quality.name, "rare")
  equal(machine.replacement.inventory[1].quality.name, "uncommon")
  equal(storage.quality_control_entities[machine.replacement.unit_number].failure_bonus, 0)
end

function tests.difficulty_presets()
  local callbacks, definitions = configuration_fixture()
  local values = definitions[cost_setting].allowed_values
  local percentages = {10, 20, 50, 100, 200, 500, 1000}
  equal(table.concat(values, ","), "very-low,low,medium,high,very-high,extreme,maximum")
  callbacks.init()
  callbacks.change(cost_scaling_setting, "compounding")
  for index, name in ipairs(values) do
    callbacks.change(cost_setting, name)
    local cost = percentages[index] / 100
    equal(storage.config.settings_data.quality_increase_cost, cost)
    equal(storage.quality_multipliers[0], 1)
    near(storage.quality_multipliers[2], (1 + cost) ^ 2)
  end
  equal(callbacks.scans, 1)
end

function tests.quality_cost_scaling()
  local callbacks = configuration_fixture()
  settings.global[turret_setting].value = "damage"
  local machine = host("furnace", "rare")
  local turret = host("ammo-turret", "rare")
  callbacks.entities = {machine, turret}
  callbacks.init()

  -- At 50%, Linear and Compounding first differ at rare. Change one setting
  -- at a time, including the percentage while scaling is turned off.
  for step, case in ipairs({
    -- Setting, choice, percentage, uncommon, rare, epic
    {cost_scaling_setting, "linear", 50, 1.5, 2, 2.5},
    {cost_scaling_setting, "compounding", 50, 1.5, 2.25, 3.375},
    {cost_setting, "high", 100, 2, 4, 8},
    {cost_scaling_setting, "none", 100, 1, 1, 1},
    {cost_setting, "very-high", 200, 1, 1, 1},
    {cost_scaling_setting, "linear", 200, 3, 5, 7},
  }) do
    local setting, choice, percentage, uncommon, rare, epic = table.unpack(case)
    callbacks.change(setting, choice)
    equal(storage.config.settings_data.quality_cost_scaling, settings.global[cost_scaling_setting].value)
    equal(storage.config.settings_data.quality_increase_cost, percentage / 100)
    equal(storage.quality_multipliers[0], 1)
    equal(storage.quality_multipliers[1], uncommon)
    equal(storage.quality_multipliers[2], rare)
    equal(storage.quality_multipliers[3], epic)
    equal(inspection_values(machine)["quality-control.machine-credit-rate"], string.format("%.4g", 1 / rare))

    -- Give both entities exactly one hour of progress at the new cost.
    game.tick = game.tick + ticks_per_hour * rare
    turret.damage_dealt = turret.damage_dealt + 36000 * rare
    core.batch_process_entities()
    near(storage.surface_meters[1], step)
    near(track(machine).failure_bonus, 0.6 * step)
    near(track(turret).failure_bonus, 0.6 * step)
  end
  equal(callbacks.scans, 1)
end

function tests.quality_cost_migration()
  -- Old saves used a continuous percentage. Keep exact matches and round
  -- down between presets, including values outside the new nonzero range.
  for _, case in ipairs({
    {0, "medium"}, {9.99, "medium"}, {10, "very-low"}, {19.99, "very-low"},
    {20, "low"}, {50, "medium"}, {100, "high"}, {200, "very-high"},
    {350, "very-high"}, {500, "extreme"}, {999.99, "extreme"},
    {1000, "maximum"}, {100000, "maximum"},
  }) do
    local callbacks = configuration_fixture()
    settings.global[cost_scaling_setting].value = "linear"
    local previous = legacy_settings(3, 1)
    previous.quality_increase_cost = case[1] / 100
    callbacks.upgrade("2.5.1")
    equal(settings.global[cost_scaling_setting].value, case[1] < 10 and "none" or "compounding")
    equal(settings.global[cost_setting].value, case[2])
    equal(callbacks.scans, 1)
  end

  -- Earlier 3.0 saves already had Map presets but no separate scaling mode.
  for _, case in ipairs({{0, "medium", "none", 1}, {0.2, "low", "compounding", 1.44}}) do
    local callbacks = configuration_fixture()
    storage.config.settings_data.quality_increase_cost = case[1]
    settings.global[cost_setting].value = case[2]
    callbacks.load()
    callbacks.rebuild({mod_changes = {}})
    equal(settings.global[cost_scaling_setting].value, case[3])
    equal(settings.global[cost_setting].value, case[2])
    near(storage.quality_multipliers[2], case[4])
    equal(storage.hourly_settings_migrated, nil)

    -- A disabled mode with a saved percentage must stay disabled.
    callbacks.change(cost_scaling_setting, "none")
    callbacks.upgrade("3.0.0")
    equal(settings.global[cost_scaling_setting].value, "none")
    equal(settings.global[cost_setting].value, case[2])
    equal(storage.quality_multipliers[2], 1)
  end
end

function tests.map_tracking_settings()
  local callbacks = configuration_fixture()
  local previous = legacy_settings(3, 1)
  previous.change_modules_with_entity = "extra-enabled"
  previous.skip_hidden_qualities = true
  previous.sticky_hidden_qualities = false
  prototypes.quality.uncommon.hidden = true
  local hidden = host("beacon", "uncommon")
  local capped = host("beacon", "legendary", {stack("normal")})
  local machine = host("assembling-machine", "normal")
  callbacks.entities = {machine, hidden, capped}
  callbacks.upgrade("2.5.1")
  equal(settings.global["change-modules-with-entity"].value, "extra-enabled")
  equal(settings.global["quality_control_skip_hidden_qualities"].value, true)
  equal(settings.global["quality_control_hidden_qualities_sticky"].value, false)
  equal(callbacks.scans, 1)
  equal(storage.quality_control_entities[capped.unit_number], nil)
  equal(storage.quality_control_entities[hidden.unit_number].entity, hidden)
  storage.quality_control_entities[machine.unit_number].failure_bonus = 7

  callbacks.change("quality_control_hidden_qualities_sticky", true)
  equal(storage.quality_control_entities[hidden.unit_number], nil)
  callbacks.change("change-modules-with-entity", "independent")
  local info = storage.quality_control_entities[capped.unit_number]
  equal(type(info.module_failure_bonuses), "table")
  info.module_failure_bonuses[1] = 12
  callbacks.change("change-modules-with-entity", "independent")
  equal(callbacks.scans, 3) -- No extra scan for a delayed event.
  callbacks.change("quality_control_skip_hidden_qualities", false)
  equal(storage.quality_control_entities[capped.unit_number].module_failure_bonuses[1], 12)
  equal(storage.quality_control_entities[machine.unit_number].failure_bonus, 7)

  -- A capped beacon has no other reason to stay tracked. Turning off
  -- independent rolls must pause its bonus, even across a processing pass.
  callbacks.change("change-modules-with-entity", "disabled")
  storage.surface_meters[1] = 1
  core.batch_process_entities()
  callbacks.change("change-modules-with-entity", "independent")
  core.batch_process_entities()
  equal(storage.quality_control_entities[capped.unit_number].module_failure_bonuses[1], 12)
  equal(random_calls, 0)

  -- Rebuilds must refresh the quality selector as well as the tracked hosts.
  game.tick = ticks_per_hour
  roll = 0
  core.batch_process_entities()
  equal(machine.replacement.quality.name, "uncommon")
  equal(capped.inventory[1].quality.name, "uncommon")
end

local function displayed_number(value)
  return tonumber((value:gsub(",", "")))
end

function tests.hourly_rate_extremes()
  local callbacks = configuration_fixture()
  storage = {}
  settings.global["change-modules-with-entity"].value = "independent"
  local machine = host("furnace", "normal", {stack("normal")})
  callbacks.entities = {machine}
  callbacks.init()
  for _, rate in ipairs({0.0000001, 360000}) do
    callbacks.change(rate_setting, rate)
    local values = inspection_values(machine)
    equal(displayed_number(values["quality-control.next-chance-to-change"]), rate)
    local slot = printed[#printed]
    equal(slot[1], "quality-control.module-slot")
    equal(slot[6][1], "quality-control.module-next-chance")
    equal(displayed_number(slot[6][2]), rate)
  end
  game.tick = 60 -- One second of production at the maximum rate.
  core.batch_process_entities()
  equal(machine.replacement.quality.name, "uncommon")
  equal(machine.replacement.inventory[1].quality.name, "uncommon")
end

function tests.hourly_migration()
  -- Legacy percentages, hours, failure accumulation and speed control.
  for _, case in ipairs({
    {3, 1, 20, "low", false, "none"},
    {1, 3, 50, "medium", true, "linear"},
    {6, 2, 0, "none", "none", "none"},
    {3, 0.5, 100, "high", "cube-root", "cube-root"},
    {100, 0.001, 20, "low", "square-root", "square-root"},
    {0.0001, 1000, 20, "low", "linear", "linear"},
  }) do
    local callbacks = configuration_fixture()
    local chance, hours, percentage, accumulation, speed, expected_speed = table.unpack(case)
    local previous = legacy_settings(chance, hours)
    previous.quality_increase_cost = 0.125
    previous.accumulation_percentage = percentage
    if type(speed) == "boolean" then
      previous.crafting_speed_affects_progression = speed
    else
      previous.crafting_speed_affects_progression = nil
      previous.crafting_speed_scaling = speed
    end
    callbacks.upgrade("2.5.1")
    equal(callbacks.scans, 1)
    equal(settings.global[rate_setting].value, chance / hours)
    equal(settings.global[accumulation_setting].value, accumulation)
    equal(settings.global[cost_scaling_setting].value, "compounding")
    equal(settings.global[cost_setting].value, "very-low")
    equal(settings.global[speed_setting].value, expected_speed)
    local config = storage.config.settings_data
    equal(config.base_percentage_chance, chance / hours)
    equal(config.accumulation_percentage, percentage)
    equal(config.crafting_speed_scaling, expected_speed)
    equal(storage.quality_multipliers[0], 1)
    near(storage.quality_multipliers[2], 1.1 ^ 2)
    equal(storage.hourly_settings_migrated, true)
  end

  local callbacks = configuration_fixture()
  local previous = legacy_settings(1, nil)
  previous.manufacturing_minutes_for_change = 180
  previous.crafting_speed_affects_progression = nil
  previous.turret_damage_per_manufacturing_hour = nil
  storage.config.upgrade_limit_levels = nil
  settings.startup["enable-furnaces"].value = true
  local machine = host("furnace", "normal")
  callbacks.entities = {machine}
  storage.quality_control_entities[machine.unit_number] = {entity = machine, chance_to_change = 1.6}
  callbacks.upgrade("2.0.0")
  equal(settings.global[rate_setting].value, 1 / 3)
  equal(settings.global[speed_setting].value, "none")
  equal(settings.global[turret_setting].value, "factory-activity")
  near(storage.quality_control_entities[machine.unit_number].failure_bonus, 0.2)

  -- Saves with an explicit mode keep that choice over the Map default.
  for _, mode in ipairs({"factory-activity", "damage"}) do
    callbacks = configuration_fixture()
    settings.global[turret_setting].value = mode == "damage" and "factory-activity" or "damage"
    previous = legacy_settings(3, 1)
    previous.turret_upgrade_behavior = mode
    callbacks.upgrade("2.5.1")
    equal(settings.global[turret_setting].value, mode)
  end
end

function tests.migrated_bonus_growth()
  -- Equivalent chance/time pairs should all give 3% per hour with Low unchanged.
  for _, hours in ipairs({0.5, 1, 2}) do
    local callbacks = configuration_fixture()
    legacy_settings(3 * hours, hours)
    local machine = host("assembling-machine", "normal", {stack("normal")})
    callbacks.entities = {machine}
    callbacks.upgrade("2.5.1")
    equal(settings.global[rate_setting].value, 3)
    equal(settings.global[accumulation_setting].value, "low")
    equal(storage.config.settings_data.accumulation_percentage, 20)

    game.tick = ticks_per_hour
    core.batch_process_entities()
    local info = storage.quality_control_entities[machine.unit_number]
    near(info.failure_bonus, 0.6)
    near(info.module_failure_bonuses[1], 0.6)
  end
end

function tests.migrated_progress()
  local callbacks = configuration_fixture()
  local previous = legacy_settings(6, 2)
  previous.change_modules_with_entity = "independent"
  game.tick = 200 * ticks_per_hour
  storage.surface_meters[1] = 90
  local machine = host("assembling-machine", "uncommon", {stack("normal"), stack()})
  machine.crafting_speed = 16
  local dormant = host("beacon", "legendary")
  local inserter = host("inserter", "normal")
  local fresh = host("inserter", "normal")
  callbacks.entities = {machine, fresh, inserter, dormant}
  storage.quality_control_entities = {
    [inserter.unit_number] = {entity = inserter, chance_to_change = 9, last_seen_meter = 80},
    [dormant.unit_number] = {entity = dormant, module_failure_bonuses = {8}, module_last_seen_meter = 85},
    [machine.unit_number] = {
      entity = machine, chance_to_change = 7.2, manufacturing_hours = 12, last_checked_tick = 1,
      module_failure_bonuses = {2.4, 3.6, 4.8}, module_last_seen_meter = 75,
    },
  }
  callbacks.upgrade("2.5.1")
  local tracked = storage.quality_control_entities
  local info = tracked[machine.unit_number]
  equal(info.last_checked_tick, game.tick)
  equal(info.module_last_seen_meter, 0)
  equal(tracked[inserter.unit_number].last_seen_meter, 0)
  near(tracked[inserter.unit_number].failure_bonus, 1.5)
  equal(tracked[fresh.unit_number].failure_bonus, 0)
  core.batch_process_entities()
  equal(random_calls, 0)
  near(info.failure_bonus, 0.6)
  near(info.module_failure_bonuses[1], 1.2)
  near(info.module_failure_bonuses[2], 1.8) -- Empty slot.
  near(info.module_failure_bonuses[3], 2.4) -- Beyond the current inventory.
  near(tracked[dormant.unit_number].module_failure_bonuses[1], 4)
  near(displayed_number(inspection_values(machine)["quality-control.next-chance-to-change"]), 3.6)

  callbacks.change(rate_setting, 6)
  callbacks.change(accumulation_setting, "none")
  callbacks.change(cost_scaling_setting, "compounding")
  callbacks.change(cost_setting, "high")
  callbacks.change(speed_setting, "square-root")
  local values = inspection_values(machine)
  near(displayed_number(values["quality-control.next-chance-to-change"]), 6.6)
  near(displayed_number(values["quality-control.failure-bonus"]), 0.6)
  equal(values["quality-control.credits-used"], nil)
  near(displayed_number(printed[#printed - 1][6][2]), 7.2)
  equal(storage.quality_multipliers[2], 4)
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  near(storage.surface_meters[1], 2) -- sqrt(16) / uncommon multiplier of 2.
  near(info.failure_bonus, 0.6)
  near(info.module_failure_bonuses[1], 1.2)
  callbacks.change(accumulation_setting, "medium")
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  near(info.failure_bonus, 6.6)
  near(info.module_failure_bonuses[1], 7.2)
  equal(callbacks.scans, 1)

  callbacks.rebuild({mod_changes = {}})
  callbacks.upgrade("3.0.0")
  info = storage.quality_control_entities[machine.unit_number]
  near(info.failure_bonus, 6.6)
  near(info.module_failure_bonuses[1], 7.2)
  near(info.module_failure_bonuses[2], 1.8)
  near(info.module_failure_bonuses[3], 2.4)
  equal(settings.global[rate_setting].value, 6)
  equal(settings.global[accumulation_setting].value, "medium")
  equal(settings.global[cost_scaling_setting].value, "compounding")
  equal(settings.global[cost_setting].value, "high")
  equal(settings.global[speed_setting].value, "square-root")

  -- A later update must read the Map values even if the cache is stale.
  settings.global[cost_scaling_setting].value = "linear"
  settings.global[cost_setting].value = "maximum"
  settings.global["change-modules-with-entity"].value = "enabled"
  callbacks.upgrade("3.0.0")
  equal(storage.config.settings_data.quality_cost_scaling, "linear")
  equal(storage.config.settings_data.quality_increase_cost, 10)
  equal(storage.quality_multipliers[2], 21)
  equal(storage.config.settings_data.change_modules_with_entity, "enabled")
end

function tests.fresh_map_settings()
  for _, first_install in ipairs({false, true}) do
    local callbacks = configuration_fixture()
    storage = {}
    settings.global[rate_setting].value = 7.5
    settings.global[accumulation_setting].value = "high"
    settings.global[cost_scaling_setting].value = "linear"
    settings.global[cost_setting].value = "low"
    settings.global[speed_setting].value = "cube-root"
    settings.global[turret_setting].value = "damage"
    callbacks.init()
    if first_install then
      callbacks.rebuild({mod_changes = {[script.mod_name] = {new_version = "3.0.0"}}})
    end
    callbacks.on_tick({tick = 1})
    callbacks.on_player_joined_game({player_index = 1})
    local config = storage.config.settings_data
    equal(config.base_percentage_chance, 7.5)
    equal(config.accumulation_percentage, 100)
    equal(config.quality_cost_scaling, "linear")
    equal(config.quality_increase_cost, 0.2)
    near(storage.quality_multipliers[2], 1.4)
    equal(config.crafting_speed_scaling, "cube-root")
    equal(config.turret_upgrade_behavior, "damage")
    equal(#printed, 0)
  end

  -- Stale storage alone isn't evidence of an upgrade to this mod.
  local callbacks = configuration_fixture()
  legacy_settings(1, 3)
  callbacks.rebuild({mod_changes = {other = {old_version = "1.0.0", new_version = "1.1.0"}}})
  equal(settings.global[rate_setting].value, 3)
  equal(settings.global[turret_setting].value, "factory-activity")
  callbacks.on_tick({tick = 1})
  equal(#printed, 0)

  -- A very old installation with no cached settings cannot be converted.
  callbacks = configuration_fixture()
  storage = {}
  callbacks.upgrade("1.2.7")
  equal(settings.global[rate_setting].value, 3)
  equal(settings.global[turret_setting].value, "factory-activity")
  callbacks.on_tick({tick = 1})
  equal(#printed, 0)
end

local function add_player(index, connected)
  local messages = {}
  game.players[index] = {
    index = index, valid = true, connected = connected,
    print = function(message) messages[#messages + 1] = message end,
  }
  if connected then table.insert(game.connected_players, game.players[index]) end
  return messages
end

local function assert_migration_notice(messages)
  equal(#messages, 3)
  equal(messages[1][1], "quality-control.settings-migrated")
  equal(messages[2][1], "quality-control.settings-consolidated")
  equal(messages[3][1], "quality-control.settings-map-defaults")
end

function tests.migration_notification()
  for _, multiplayer in ipairs({false, true}) do
    local callbacks = configuration_fixture()
    legacy_settings(3, 1)
    settings.get_player_settings = function() error("migration must not consult upgrade alert preferences") end
    local offline, connected
    if multiplayer then
      offline = add_player(2, false)
      connected = add_player(3, true)
      add_player(4, false)
    end
    callbacks.upgrade("2.5.1")
    -- Single-player resumes without a join event.
    callbacks.on_tick({tick = 1})
    assert_migration_notice(printed)
    callbacks.load()
    callbacks["quality-control-init"]({})
    callbacks.upgrade("3.0.0")
    callbacks.on_tick({tick = 2})
    callbacks.on_player_joined_game({player_index = 1})
    assert_migration_notice(printed)
    if multiplayer then
      assert_migration_notice(connected)
      equal(#offline, 0)
      game.players[2].connected = true
      table.insert(game.connected_players, game.players[2])
      callbacks.on_player_joined_game({player_index = 2})
      callbacks.load()
      callbacks.on_player_joined_game({player_index = 2})
      assert_migration_notice(offline)
      -- A new player must not inherit a removed player's pending message.
      game.players[4] = nil
      callbacks.on_player_removed({player_index = 4})
      local newcomer = add_player(4, true)
      callbacks.on_player_joined_game({player_index = 4})
      callbacks.on_tick({tick = 3})
      equal(#newcomer, 0)
      assert_migration_notice(offline)
    end
  end

  -- A dedicated server can save after migration with nobody connected.
  -- Loading that save in single-player doesn't fire a join event.
  local callbacks = configuration_fixture()
  legacy_settings(3, 1)
  game.connected_players = {}
  game.is_multiplayer = function() return true end
  callbacks.upgrade("2.5.1")
  callbacks.on_tick({tick = 1})
  equal(#printed, 0)
  game.connected_players = game.players
  game.is_multiplayer = function() return false end
  callbacks.load()
  callbacks.on_tick({tick = 2})
  callbacks.load()
  callbacks.on_tick({tick = 3})
  assert_migration_notice(printed)
end

function tests.configuration_rebuild()
  local callbacks, definitions = configuration_fixture()
  local behavior = definitions[turret_setting]
  local damage = definitions["turret-damage-per-manufacturing-hour"]
  equal(behavior.setting_type, "runtime-global")
  equal(behavior.default_value, "factory-activity")
  equal(table.concat(behavior.allowed_values, ","), "factory-activity,damage")
  equal(damage.setting_type, "runtime-global")
  equal(damage.default_value, 36000)
  equal(damage.min_value, 1)
  equal(damage.max_value, 10000000)
  equal(definitions["turrets-contribute-credits"], nil)
  equal(definitions["secondary-progression-rate"], nil)

  -- A modern save may have runtime limits but no migration flag. Its old
  -- contributing turret and surface history must be discarded on rescan.
  settings.global["upgrade-limit-turrets"].value = "rare"
  settings.global["upgrade-limit-assembly-machines"].value = "common"
  settings.global["upgrade-limit-inserters"].value = "custom-a"
  settings.global["custom-upgrade-limit-a"].value = 12
  local previous = legacy_settings(6, 2)
  previous.turret_damage_per_manufacturing_hour = 50000
  previous.turrets_contribute_credits = true
  storage.surface_primary_counts[1], storage.surface_meters[1] = 2, 100
  local turret = host("ammo-turret", "normal")
  turret.damage_dealt = 100000
  storage.quality_control_entities[turret.unit_number] = {
    entity = turret, is_primary = true, is_turret = true, manufacturing_hours = 1.5, chance_to_change = 7.5,
  }
  local machine = host("assembling-machine", "normal")
  callbacks.entities = {machine, turret}
  callbacks.upgrade("2.5.1")
  equal(callbacks.scans, 1)
  equal(settings.global[turret_setting].value, "damage")
  equal(storage.config.settings_data.turret_upgrade_behavior, "damage")
  equal(storage.config.settings_data.turrets_contribute_credits, nil)
  equal(storage.config.settings_data.turret_damage_per_manufacturing_hour, 50000)
  equal(storage.config.upgrade_limit_levels["ammo-turret"], 3)
  equal(storage.config.upgrade_limit_levels["assembling-machine"], 1)
  equal(storage.config.upgrade_limit_levels.inserter, 12)
  equal(storage.surface_primary_counts[1], 1)
  local info = storage.quality_control_entities[turret.unit_number]
  equal(info.last_seen_meter, nil)
  equal(info.last_damage_hours, 2)
  near(info.failure_bonus, 0.75) -- Saved progress replaces any pre-charge from old damage.
  game.tick = ticks_per_hour
  core.batch_process_entities()
  equal(random_calls, 0)
  equal(storage.surface_meters[1], 1)
  turret.damage_dealt = 125000
  callbacks.change(turret_setting, "damage") -- A deferred event must not erase new damage.
  core.batch_process_entities()
  equal(random_calls, 1)
  near(info.failure_bonus, 1.05)
  equal(storage.surface_meters[1], 1)

  callbacks.change(turret_setting, "factory-activity")
  equal(info.last_damage_hours, nil)
  equal(info.last_seen_meter, 1)
  storage.surface_meters[1] = 1.5
  callbacks.change(damage.name, 25000)
  equal(info.last_seen_meter, 1) -- Inactive threshold edits leave factory activity alone.
  turret.damage_dealt = 250000
  callbacks.change(turret_setting, "damage")
  equal(info.last_seen_meter, nil)
  equal(info.last_damage_hours, 10)
  callbacks.change(damage.name, 50000)
  equal(info.last_damage_hours, 5)
  callbacks.change(damage.name, 25000)
  equal(info.last_damage_hours, 10)
  core.batch_process_entities()
  equal(random_calls, 1)
  callbacks.change(turret_setting, "factory-activity")
  game.tick = 2 * ticks_per_hour
  core.batch_process_entities()
  equal(random_calls, 2)
  near(info.failure_bonus, 1.65)
  equal(callbacks.scans, 1)
  callbacks.load()
  callbacks.change("batch-ticks-between-processing", 20)
  callbacks["quality-control-init"]({})
  callbacks.upgrade("3.0.0")
  equal(storage.config.settings_data.turret_upgrade_behavior, "factory-activity")
  equal(settings.global[turret_setting].value, "factory-activity")
  equal(settings.global["upgrade-limit-turrets"].value, "rare")
end

function tests.legacy_upgrade_limits()
  -- Before 2.2, the saved switch takes precedence over the current hidden default.
  for _, case in ipairs({
    {true, false, "unlimited"}, {false, true, "common"},
    {nil, false, "common"}, {nil, true, "unlimited"},
  }) do
    local callbacks = configuration_fixture()
    local previous = legacy_settings(1, 3)
    previous.turrets_contribute_credits = nil
    previous.crafting_speed_affects_progression = nil
    storage.config.upgrade_limit_levels = nil
    storage.config.can_attempt_quality_change["ammo-turret"] = case[1]
    storage.config.can_attempt_quality_change.furnace = false
    storage.config.can_attempt_quality_change["lightning-attractor"] = true
    previous.lightning_attractor_growth_level_limit = 8
    settings.startup["enable-furnaces"].value = true
    settings.startup["enable-turrets"].value = case[2]
    settings.startup["enable-radar"].value = true
    settings.startup["radar-growth-level-limit"].value = 3
    callbacks.upgrade("2.1.0")
    callbacks.change("upgrade-limit-radar", "rare") -- A late event for an imported limit.
    equal(callbacks.scans, 1)
    equal(settings.global[rate_setting].value, 1 / 3)
    equal(settings.global[speed_setting].value, "linear")
    equal(settings.global[turret_setting].value, "damage")
    equal(settings.global["upgrade-limit-turrets"].value, case[3])
    equal(settings.global["upgrade-limit-radar"].value, "rare")
    equal(storage.config.can_attempt_quality_change["ammo-turret"], case[3] == "unlimited")
    equal(storage.config.is_tracked_type["assembling-machine"], true)
    equal(storage.config.can_attempt_quality_change["assembling-machine"], true)
    equal(storage.config.can_attempt_quality_change.furnace, false)
    equal(storage.config.can_attempt_quality_change.inserter, true)
    equal(storage.config.upgrade_limit_levels["lightning-attractor"], 8)
    callbacks.change("upgrade-limit-turrets", "epic")
    callbacks.rebuild({mod_changes = {}})
    equal(storage.config.upgrade_limit_levels["ammo-turret"], 4)
    equal(storage.config.settings_data.turret_upgrade_behavior, "damage")
  end

  for _, limit in ipairs({"common", "unlimited", "custom-a", "custom-b", "custom-c"}) do
    local callbacks = configuration_fixture()
    legacy_settings(3, 1) -- Even non-contributing turrets were damage based.
    settings.global["upgrade-limit-turrets"].value = limit
    settings.global["custom-upgrade-limit-a"].value = 6
    settings.global["custom-upgrade-limit-b"].value = 7
    settings.global["custom-upgrade-limit-c"].value = 8
    callbacks.upgrade("2.4.0")
    local levels = {common = 1, unlimited = 255, ["custom-a"] = 6, ["custom-b"] = 7, ["custom-c"] = 8}
    equal(settings.global["upgrade-limit-turrets"].value, limit)
    equal(storage.config.upgrade_limit_levels["ammo-turret"], levels[limit])
    equal(storage.config.settings_data.turret_upgrade_behavior, "damage")
  end
end

function tests.replacement()
  reset()
  local entity = host("assembling-machine", "normal", {stack("normal"), stack(), stack(), stack()})
  local info = track(entity)
  info.module_failure_bonuses = {1, 2, 3, 4}
  entity.replacement_inventory = {entity.inventory[1], stack()}
  game.tick = ticks_per_hour
  roll = function(call) return call == 1 and 0.99 or 0 end
  core.batch_process_entities()
  local replacement = entity.replacement
  local new_info = storage.quality_control_entities[replacement.unit_number]
  equal(new_info.module_failure_bonuses[1], 2)
  equal(new_info.module_failure_bonuses[4], 4)
  equal(#replacement.inventory, 2)
  equal(new_info.module_last_seen_meter, 1)
  equal(random_calls, 2)
  equal(#storage.entity_list, 1)
  equal(storage.surface_primary_counts[1], 1)
  -- Quality grows again; returning slots resume dormant bonuses.
  replacement.inventory = {stack(), stack(), stack("normal"), stack("normal")}
  roll = 0.99
  visit(new_info, 2)
  equal(new_info.module_failure_bonuses[3], 4)
  equal(new_info.module_failure_bonuses[4], 5)

  -- A terminal replacement with no current inventory retains dormant history.
  reset()
  entity = host(nil, "epic", {stack()})
  info = track(entity)
  info.module_failure_bonuses = {4}
  entity.replacement_inventory = false
  storage.surface_meters[1] = 1
  roll = 0
  core.batch_process_entities()
  replacement = entity.replacement
  new_info = storage.quality_control_entities[replacement.unit_number]
  equal(new_info.module_failure_bonuses[1], 4)
  equal(replacement.inventory, nil)
  core.batch_process_entities()
  equal(storage.quality_control_entities[replacement.unit_number], new_info)
  replacement.inventory = {stack("normal")}
  roll = 0.99
  visit(new_info, 2)
  equal(new_info.module_failure_bonuses[1], 5)

  -- Replacements must not starve middle entries when every roll succeeds.
  reset()
  settings.global["batch-entities-per-tick"].value = 1
  local entities = {}
  for i = 1, 3 do
    entities[i] = host("assembling-machine", "normal", {stack("normal")})
    track(entities[i])
  end
  game.tick = ticks_per_hour
  roll = 0
  for _ = 1, 3 do core.batch_process_entities() end
  for i = 1, 3 do assert(entities[i].replacement, "host starved by replacements") end
end

function tests.queue_removal()
  reset()
  local invalid = host(nil, nil, {stack()})
  track(invalid)
  local a = track(host(nil, nil, {stack("normal")}))
  local b = track(host(nil, nil, {stack("normal")}))
  invalid.valid = false
  storage.surface_meters[1] = 1
  core.batch_process_entities()
  equal(a.module_failure_bonuses[1], 1)
  equal(b.module_failure_bonuses[1], 1)
  equal(#storage.entity_list, 2)
  equal(random_calls, 2)
end

function tests.legacy_modes()
  for _, mode in ipairs({"disabled", "enabled", "extra-enabled"}) do
    reset(mode)
    local entity = host("assembling-machine", "rare", {stack("normal")})
    local info = track(entity)
    equal(info.module_failure_bonuses, nil)
    game.tick = ticks_per_hour
    roll = 0
    core.batch_process_entities()
    local expected = mode == "disabled" and "normal" or mode == "enabled" and "uncommon" or "epic"
    equal(entity.replacement.inventory[1].quality.name, expected)
    equal(random_calls, 1)
    equal(storage.quality_control_entities[entity.replacement.unit_number].module_failure_bonuses, nil)
  end
end

function tests.inspection()
  reset()
  local entity = host(nil, nil, {stack("normal"), stack()})
  local info = track(entity)
  info.module_failure_bonuses = {1, 2, 3, 4}
  game.players[1].selected = entity
  notifications.show_entity_quality_info(game.players[1], core.get_entity_info)
  local slots = 0
  for _, message in ipairs(printed) do
    if message[1] == "quality-control.module-slot" or message[1] == "quality-control.module-slot-empty" then slots = slots + 1 end
  end
  equal(slots, 2)
end

function tests.lifecycle()
  reset()
  local entity = host(nil, nil, {stack("normal")})
  local info = track(entity)
  visit(info, 1)
  core.initialize() -- on_load only rebinds locals
  equal(info.module_failure_bonuses[1], 1)
  equal(info.module_last_seen_meter, 1)
  local clone = host(nil, nil, {stack("normal")})
  core.on_entity_cloned({destination = clone})
  equal(storage.quality_control_entities[clone.unit_number].module_last_seen_meter, 1)
  equal(#storage.quality_control_entities[clone.unit_number].module_failure_bonuses, 0)
  core.on_entity_destroyed({entity = entity})
  local replacement = track(host(nil, nil, {stack("normal")}))
  equal(replacement.module_last_seen_meter, 1)
  equal(#replacement.module_failure_bonuses, 0)
  core.on_surface_deleted({surface_index = 1})
  equal(storage.surface_meters[1], nil)
end

function tests.failed_host_upgrade()
  for _, phase in ipairs({"order", "apply"}) do
    reset()
    local entity = host(nil, "normal", {stack("normal")})
    local info = track(entity)
    if phase == "order" then
      entity.order_upgrade = function() return false end
    else
      entity.apply_upgrade = function() return nil end
    end
    storage.surface_meters[1] = 1
    roll = function(call) return call == 1 and 0.99 or 0 end
    core.batch_process_entities()
    local retained = storage.quality_control_entities[entity.unit_number]
    equal(retained.module_failure_bonuses[1], 1)
    equal(retained.module_failure_bonuses, info.module_failure_bonuses)
    equal(#storage.entity_list, 1)
    equal(#alerts, 0)
  end
end

function tests.notifications()
  reset()
  local info = track(host(nil, nil, {stack("normal")}))
  roll = 0
  storage.surface_meters[1] = 1
  core.batch_process_entities()
  equal(#alerts, 1)
  equal(alerts[1].entity, info.entity)
  equal(alerts[1].icon.type, "item")
  equal(alerts[1].message[1], "quality-control.module-upgraded")
  equal(next(storage.aggregate_notifications.accumulated_changes), nil)
  equal(storage.aggregate_notifications.accumulated_module_changes["speed-module"], 1)
  game.tick = 18000
  notifications.try_show_accumulated_notifications()
  equal(printed[2][1], "quality-control.module-summary")
  equal(next(storage.aggregate_notifications.accumulated_module_changes), nil)
end

assert(tests[arg[1]], "unknown scenario")()
