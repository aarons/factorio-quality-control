-- Exercise real player settings and live circuits in the infrastructure fixture.
local cases = {}
local wire = defines.wire_connector_id
local red, green = wire.circuit_red, wire.circuit_green
local requester = defines.logistic_member_index.cargo_landing_pad_requester
local copper = {name = "copper-plate", quality = "rare"}

local function signal(letter)
  return {type = "virtual", name = "signal-" .. letter}
end

local function check(condition, message)
  assert(condition, "QC_TEST FAIL: " .. message)
end

-- Check the configured fields, allowing the engine to fill in defaults and
-- dynamic values such as whether a condition is currently fulfilled.
local function expect(actual, expected, path)
  if type(expected) == "table" then
    check(actual, path .. " missing")
    for key, value in pairs(expected) do
      expect(actual[key], value, path .. "." .. key)
    end
  else
    check(actual == expected, path .. " expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

local station_settings = {
  backer_name = "[item=iron-plate] Iron pickup",
  color = {r = 1, g = 0, b = 1, a = 1},
  trains_limit = 3, train_stop_priority = 89,
}
local stop_control = {
  circuit_enable_disable = true,
  circuit_condition = {first_signal = signal("A"), comparator = ">", constant = 1},
  read_from_train = true, send_to_train = true,
  read_stopped_train = true, stopped_train_signal = signal("I"),
  read_trains_count = true, trains_count_signal = signal("N"),
  set_trains_limit = true, trains_limit_signal = signal("A"),
  set_priority = true, priority_signal = signal("B"),
}
local panel_settings = {
  display_panel_text = "North depot [item=iron-plate]",
  display_panel_icon = copper,
  display_panel_always_show = true, display_panel_show_in_chart = true,
}
local records = {
  {text = "Ready", icon = signal("R"), condition = {first_signal = signal("C"), comparator = ">", constant = 2}},
  {text = "Waiting", icon = signal("W"), condition = {first_signal = signal("C"), comparator = "=", constant = 2}},
}
local selectors = {
  counter = {operation = "count", count_signal = signal("C")},
  filter = {operation = "quality-filter", quality_filter = {quality = "rare", comparator = "="}},
  minimum = {operation = "select", select_max = false, index_constant = 2},
  indexed = {operation = "select", index_signal = signal("J")},
  random = {operation = "random", random_update_interval = 237},
  transfer = {operation = "quality-transfer", select_quality_from_signal = true,
    quality_source_signal = signal("Q"), quality_destination_signal = signal("Z")},
  time = {operation = "time", game_tick_signal = signal("G"), day_tick_signal = signal("T"),
    day_length_signal = signal("L")},
  stack = {operation = "stack-size"},
  rocket = {operation = "rocket-capacity"},
}
local requests = {
  {value = {name = "iron-gear-wheel", quality = "uncommon"}, min = 40, max = 70},
  {value = {name = "steel-plate", quality = "rare"}, min = 123, max = 300},
}
-- Check each wire directly, including which side of a selector it reaches.
local wires = {
  {"source", red, "wired_station", red},
  {"source", green, "counter", wire.combinator_input_green},
  {"counter", wire.combinator_output_red, "screen", red},
  {"pad", red, "filter", wire.combinator_input_red},
  {"pad", green, "pad_source", green},
  {"filter", wire.combinator_output_green, "monitor", green},
}

local function connect_or_check(entities, connect)
  for _, edge in ipairs(wires) do
    local a, a_id, b, b_id = table.unpack(edge)
    local from = entities[a].get_wire_connector(a_id, connect)
    local to = entities[b].get_wire_connector(b_id, connect)
    if connect then check(from.connect_to(to), "could not connect " .. a .. " to " .. b) end
    check(from and to and from.is_connected_to(to), "wire missing between " .. a .. " and " .. b)
  end
end

local function set_signal(entity, slot, value, count)
  local control = entity.get_or_create_control_behavior()
  local section = control.get_section(1) or control.add_section()
  -- Constant combinators require an exact quality even for virtual signals.
  if type(value) == "string" then
    value = signal(value)
    value.quality = "normal"
  end
  section.set_slot(slot, {value = value, min = count})
end

local function power(build, x, y)
  build("substation", x, y)
  local source = build("electric-energy-interface", x, y - 2)
  source.power_production = 1000000
end

function cases.setup(build, target, pad, unchanged)
  power(build, -12, 4)
  power(build, 22, 0)
  local entities = {
    station = target("train-stop", -15, 7),
    wired_station = target("train-stop", -15, 11),
    source = unchanged("constant-combinator", -10.5, 9.5),
    counter = target("selector-combinator", -6.5, 6),
    screen = target("display-panel", -4.5, 6.5),
    sign = target("display-panel", -2.5, 6.5),
    pad = pad,
    filter = target("selector-combinator", 21.5, 5),
    pad_source = unchanged("constant-combinator", 21.5, 2.5),
    monitor = unchanged("constant-combinator", 21.5, 8.5),
  }
  for i, key in ipairs({"minimum", "indexed", "random", "transfer", "time", "stack", "rocket"}) do
    entities[key] = target("selector-combinator", -8.5 + i, 10)
  end
  local locations = {}
  for key, entity in pairs(entities) do
    locations[key] = {name = entity.name, position = entity.position}
  end
  storage.layout.settings_locations = locations
  storage.layout.last_screen = entities.screen
  storage.layout.last_filter = entities.filter

  for key, value in pairs(station_settings) do entities.station[key] = value end
  entities.wired_station.backer_name = "Circuit depot"
  local stop = entities.wired_station.get_or_create_control_behavior()
  for key, value in pairs(stop_control) do stop[key] = value end
  for key, value in pairs(panel_settings) do entities.sign[key] = value end
  entities.screen.get_or_create_control_behavior().records = records
  for key, parameters in pairs(selectors) do
    entities[key].combinator_description = "QC " .. key
    entities[key].get_or_create_control_behavior().parameters = parameters
  end
  set_signal(entities.source, 1, "A", 4)
  set_signal(entities.source, 2, "B", 73)
  set_signal(entities.pad_source, 1, "D", 36)
  pad.get_or_create_control_behavior().read_contents = true
  connect_or_check(entities, true)

  if script.active_mods["space-age"] then
    local point = pad.get_logistic_point(requester)
    point.get_section(1).set_slot(1, requests[1])
    local section = point.add_section("Depot supplies")
    section.set_slot(2, requests[2])
    section.multiplier = 2
    section.active = false
  end
  return entities.station, entities.screen
end

local function locate(at)
  local entities = {}
  for key, location in pairs(storage.layout.settings_locations) do
    entities[key] = at(location.name, location.position.x, location.position.y)
  end
  return entities
end

-- Watch both sides of the selectors each tick. In Factorio 2.1.17 the
-- replacement panel and quality filter may need one tick to refresh.
function cases.check_circuits(at, elapsed)
  local entities = locate(at)
  connect_or_check(entities, false)
  local layout = storage.layout
  local label = "tick " .. elapsed .. ": "
  expect(entities.wired_station.trains_limit, 4, label .. "train limit")
  expect(entities.counter.get_signal(signal("A"), wire.combinator_input_green), 4, label .. "counter input")
  expect(entities.screen.get_signal(signal("C"), red), 2, label .. "screen input")
  expect(entities.filter.get_signal(copper, wire.combinator_input_red), 17, label .. "pad output")
  local count = entities.monitor.get_signal(copper, green)
  if not layout.last_filter.valid and count == 0 then
    log("QC_TEST " .. label .. "quality filter output zero on replacement")
  else
    expect(count, 17, label .. "quality filter output")
  end
  local text = entities.screen.display_panel_text
  if not layout.last_screen.valid and text == "" then
    log("QC_TEST " .. label .. "panel blank on replacement")
  else
    expect(text, records[2].text, label .. "panel text")
  end
  layout.last_screen = entities.screen
  layout.last_filter = entities.filter
end

local function verify_requests(pad, label, circuit_count)
  local point = pad.get_logistic_point(requester)
  -- Factorio inserts the circuit section ahead of the player's sections.
  local first_manual = circuit_count and 2 or 1
  expect(point, {sections_count = first_manual + 1}, label .. "pad requests")
  if circuit_count then
    local circuit = point.get_section(1)
    expect(circuit, {type = defines.logistic_section_type.circuit_controlled, active = true}, label .. "circuit")
    expect(circuit.get_slot(1), {value = copper, min = circuit_count}, label .. "circuit request")
  end
  local manual = point.get_section(first_manual)
  expect(manual, {active = true, multiplier = 1}, label .. "manual section")
  expect(manual.get_slot(1), requests[1], label .. "active request")
  local group = point.get_section(first_manual + 1)
  expect(group, {group = "Depot supplies", active = false, multiplier = 2}, label .. "request group")
  expect(group.get_slot(2), requests[2], label .. "group request")
end

-- Run the same checks on the original entities, the actual replacements,
-- and again after changing the inputs to rule out stale circuit readings.
function cases.verify(at, phase)
  local entities = locate(at)
  local changed = phase == "changed"
  local label = phase .. " upgrade: "
  expect(entities.station, station_settings, label .. "manual stop")
  expect(entities.wired_station, {backer_name = "Circuit depot", trains_limit = changed and 6 or 4,
    train_stop_priority = changed and 82 or 73}, label .. "wired stop")
  expect(entities.wired_station.get_control_behavior(), stop_control, label .. "stop circuit")
  expect(entities.sign, panel_settings, label .. "sign")
  local screen = entities.screen.get_control_behavior()
  expect(screen, {records_count = 2, records = records}, label .. "screen")
  local message = records[changed and 1 or 2]
  expect(entities.screen, {display_panel_text = message.text, display_panel_icon = message.icon}, label .. "message")
  for key, parameters in pairs(selectors) do
    expect(entities[key].combinator_description, "QC " .. key, label .. key .. " description")
    expect(entities[key].get_control_behavior().parameters, parameters, label .. key .. " parameters")
  end
  connect_or_check(entities, false)
  local pad = entities.pad
  expect(pad.get_control_behavior(), {read_contents = true, set_requests = false}, label .. "pad circuit")
  expect(pad.get_signal(signal("D"), green), changed and 48 or 36, label .. "pad input")
  expect(entities.monitor.get_signal(copper, green), changed and 22 or 17, label .. "filtered pad contents")
  if script.active_mods["space-age"] then verify_requests(pad, label) end
end

function cases.change_inputs(at)
  local entities = locate(at)
  set_signal(entities.source, 1, "A", 6)
  set_signal(entities.source, 2, "B", 82)
  set_signal(entities.source, 3, "X", 1)
  set_signal(entities.pad_source, 1, "D", 48)
  check(entities.pad.insert{name = copper.name, quality = copper.quality, count = 5} == 5, "change pad inventory")
end

function cases.enable_circuit_requests(at)
  local entities = locate(at)
  local control = entities.pad.get_control_behavior()
  control.read_contents = false
  control.set_requests = true
  set_signal(entities.pad_source, 1, copper, 58)
end

function cases.change_request(at)
  set_signal(locate(at).pad_source, 1, copper, 96)
end

function cases.verify_circuit_requests(at, elapsed, count)
  local entities = locate(at)
  local label = "second upgrade tick " .. elapsed .. ": "
  connect_or_check(entities, false)
  expect(entities.pad.get_control_behavior(), {read_contents = false, set_requests = true}, label .. "pad circuit")
  verify_requests(entities.pad, label, count)
end

return cases
