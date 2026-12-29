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
  equal(info.chance_to_change, 1)

  machine.suspended = false
  game.tick = game.tick + ticks_per_hour / 4
  core.initialize() -- Reload with a partially elapsed interval.
  core.batch_process_entities()
  core.batch_process_entities() -- A second visit on the same tick pays nothing.
  equal(random_calls, 1)
  equal(info.chance_to_change, 1.25)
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
    near(info.chance_to_change, 4)
    near(secondary.chance_to_change, 4)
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
  equal(firing.chance_to_change, damage_mode and 3 or 1)
  equal(storage.surface_primary_counts[1], 1)

  -- Combat alone can only benefit the turret dealing the damage.
  turret.damage_dealt = 90000
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  equal(random_calls, damage_mode and 1 or 0)
  equal(firing.chance_to_change, damage_mode and 3.5 or 1)
  equal(quiet.chance_to_change, 1)
  equal(storage.surface_meters[1], nil)

  -- Half an hour of production overlaps a quarter hour of combat progress.
  machine.status = defines.entity_status.working
  turret.damage_dealt = 99000
  game.tick = game.tick + ticks_per_hour / 2
  core.batch_process_entities()
  equal(firing.chance_to_change, damage_mode and 3.75 or 1.5)
  equal(quiet.chance_to_change, damage_mode and 1 or 1.5)
  equal(storage.surface_meters[1], 0.5)
  equal(inserter.chance_to_change, 1.5)
  equal(machine_info.module_failure_bonuses[1], 0.5)

  -- A moved turret can't claim work from another surface or its new home's past.
  turret.surface_index, turret.surface = 2, {index = 2, valid = true}
  storage.surface_meters[2] = 20
  game.tick = game.tick + ticks_per_hour
  core.batch_process_entities()
  equal(storage.surface_primary_counts[1], 1)
  equal(storage.surface_primary_counts[2] or 0, 0)
  equal(firing.chance_to_change, damage_mode and 3.75 or 1.5)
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
    if not turret.replacement then equal(info.chance_to_change, 1.25) end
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
    equal(turret.chance_to_change, behavior == "damage" and 1.5 or 1.75)
    equal(inserter.chance_to_change, 1.75)
  end
end

-- Load the shipped settings and capture the same callbacks Factorio calls when
-- opening a save after a mod update or a change to startup settings.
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

  local callbacks = {}
  defines.events = {}
  commands = {add_command = function() end}
  script = {
    on_init = function() end,
    on_load = function(handler) callbacks.load = handler end,
    on_configuration_changed = function(handler) callbacks.rebuild = handler end,
    on_event = function() end,
    on_nth_tick = function() end,
  }
  dofile("control.lua")
  game.surfaces = {}
  return callbacks, definitions
end

function tests.configuration_rebuild()
  local callbacks, definitions = configuration_fixture()
  local behavior = definitions["turret-upgrade-behavior"]
  local damage = definitions["turret-damage-per-manufacturing-hour"]
  equal(behavior.setting_type, "startup")
  equal(behavior.default_value, "factory-activity")
  equal(table.concat(behavior.allowed_values, ","), "factory-activity,damage")
  equal(damage.setting_type, "startup")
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
  settings.startup[damage.name].value = 50000
  storage.config.settings_data.turret_upgrade_behavior = nil
  storage.config.settings_data.turrets_contribute_credits = true
  storage.surface_primary_counts[1], storage.surface_meters[1] = 2, 100
  local turret = host("ammo-turret", "normal")
  turret.damage_dealt = 100000
  storage.quality_control_entities[turret.unit_number] = {is_primary = true, last_damage_hours = 2}
  local machine = host("assembling-machine", "normal")
  game.surfaces[1] = {
    index = 1, name = "nauvis", valid = true, planet = {},
    find_entities_filtered = function() return {machine, turret} end,
  }
  callbacks.load()
  callbacks.rebuild()
  equal(storage.config.settings_data.turret_upgrade_behavior, "factory-activity")
  equal(storage.config.settings_data.turrets_contribute_credits, nil)
  equal(storage.config.settings_data.turret_damage_per_manufacturing_hour, 50000)
  equal(storage.config.upgrade_limit_levels["ammo-turret"], 3)
  equal(storage.config.upgrade_limit_levels["assembling-machine"], 1)
  equal(storage.config.upgrade_limit_levels.inserter, 12)
  equal(storage.surface_primary_counts[1], 1)
  local info = storage.quality_control_entities[turret.unit_number]
  equal(info.last_seen_meter, 0)
  equal(info.last_damage_hours, nil)
  equal(info.chance_to_change, 3)

  settings.startup[behavior.name].value = "damage"
  callbacks.rebuild()
  info = storage.quality_control_entities[turret.unit_number]
  equal(info.last_seen_meter, nil)
  equal(info.last_damage_hours, 2)
  equal(storage.surface_primary_counts[1], 1)
  equal(settings.global["upgrade-limit-turrets"].value, "rare")
end

function tests.legacy_upgrade_limits()
  local callbacks = configuration_fixture()
  storage.config.upgrade_limit_levels = nil
  settings.startup["enable-turrets"].value = false
  settings.startup["enable-radar"].value = true
  settings.startup["radar-growth-level-limit"].value = 3
  callbacks.rebuild()
  equal(settings.global["upgrade-limit-turrets"].value, "common")
  equal(settings.global["upgrade-limit-radar"].value, "rare")
  equal(storage.config.is_tracked_type["ammo-turret"], nil)
  equal(storage.config.is_tracked_type["assembling-machine"], true)
  settings.global["upgrade-limit-turrets"].value = "epic"
  callbacks.rebuild()
  equal(storage.config.upgrade_limit_levels["ammo-turret"], 4)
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
