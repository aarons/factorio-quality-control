-- Run after the earned-state checks. Each setting change causes a real rescan.
local entity_settings = require("entity_settings")
local infrastructure = {}
local east = defines.direction.east
local west = defines.direction.west

local function check(condition, message)
  assert(condition, "QC_TEST FAIL: infrastructure: " .. message)
end

local function tracked(entity)
  return remote.call("qc-test", "is_tracked", entity)
end

local function build(name, x, y, direction, endpoint, quality)
  local entity = storage.layout.surface.create_entity{
    name = name, position = {x, y}, force = "player", raise_built = true,
    direction = direction, type = endpoint, quality = quality or "normal",
  }
  check(entity, "could not build " .. name)
  return entity
end

-- Remember positions across real replacements, including both underground ends.
local function target(name, x, y, direction, endpoint)
  local entity = build(name, x, y, direction, endpoint)
  local targets = storage.layout.targets
  targets[#targets + 1] = {entity = entity, name = name, position = entity.position}
  return entity
end

local function unchanged(name, x, y, direction, endpoint)
  local entity = build(name, x, y, direction, endpoint)
  local controls = storage.layout.controls
  controls[#controls + 1] = entity
  return entity
end

local function at(name, x, y)
  local matches = storage.layout.surface.find_entities_filtered{name = name, position = {x, y}}
  check(#matches == 1, "expected one " .. name .. " at " .. x .. ", " .. y)
  return matches[1]
end

local function belts()
  local layout = storage.layout
  -- A straight run for comparing internal lines, and a separate run through
  -- paired undergrounds and a splitter with a priority output.
  for x = 0, 8 do
    local place = x % 2 == 1 and target or unchanged
    place("transport-belt", x + 0.5, -9.5, east)
    unchanged("transport-belt", x + 0.5, -11.5, east)
  end
  layout.uniform = at("transport-belt", 0.5, -11.5)
  layout.uniform_finish = at("transport-belt", 8.5, -11.5)
  layout.start = at("transport-belt", 0.5, -9.5)
  layout.finish = at("transport-belt", 8.5, -9.5)
  layout.feed = unchanged("transport-belt", 0.5, -6.5, east)
  local input = target("underground-belt", 1.5, -6.5, east, "input")
  layout.output = target("underground-belt", 5.5, -6.5, east, "output")
  check(input.underground_belt_neighbour == layout.output, "fixture undergrounds did not pair")
  unchanged("transport-belt", 6.5, -6.5, east)
  target("splitter", 7.5, -6, east).splitter_output_priority = "left"
  layout.exit = unchanged("transport-belt", 8.5, -6.5, east)

  -- With skips disabled a normal end can only roll uncommon. It must still
  -- catch up to a partner at or above the rare cap, in either direction.
  layout.low_input = build("underground-belt", -8.5, -9.5, east, "input")
  build("underground-belt", -4.5, -9.5, east, "output", "rare")
  build("underground-belt", -8.5, 3.5, east, "input", "legendary")
  layout.low_output = build("underground-belt", -4.5, 3.5, east, "output")
  layout.pending = build("underground-belt", -8.5, -6.5, east, "input")
  layout.removal = build("underground-belt", -4.5, -6.5, east, "output")
  check(layout.pending.underground_belt_neighbour == layout.removal, "pending pair disconnected")
  check(layout.removal.order_deconstruction("player"), "could not mark exit for deconstruction")
  layout.ordered_input = build("underground-belt", -8.5, -3.5, east, "input")
  layout.ordered_exit = build("underground-belt", -4.5, -3.5, east, "output")
  check(layout.ordered_exit.order_upgrade{force = "player", target = {name = "underground-belt", quality = "rare"}},
    "could not place player upgrade order")

  local linked = target("linked-belt", -18.5, -9.5)
  local other = target("linked-belt", -15.5, -9.5)
  other.linked_belt_type = "output"
  linked.connect_linked_belts(other)
  target("loader", -18.5, -6)
  target("loader-1x1", -15.5, -6.5)
  target("lane-splitter", -12.5, -6.5)
end

local function pipes()
  local layout = storage.layout
  layout.inlet = unchanged("pipe", 0.5, -3.5)
  target("pipe", 1.5, -3.5)
  target("pipe-to-ground", 2.5, -3.5, west)
  unchanged("pipe-to-ground", 6.5, -3.5, east)
  layout.outlet = unchanged("pipe", 7.5, -3.5)
  check(layout.inlet.get_fluid_segment_id(1) == layout.outlet.get_fluid_segment_id(1), "fixture pipes disconnected")
  check(layout.inlet.add_fluid_segment_fluid(1, {name = "water", amount = 200}) == 200, "pipe fill")
  layout.tank = target("storage-tank", 1.5, 1.5)
  check(layout.tank.insert_fluid{name = "crude-oil", amount = 800} == 800, "tank fill")
  target("one-way-valve", 5.5, 1.5, east)
end

function infrastructure.start(surface)
  local layout = {surface = surface, targets = {}, controls = {}, step = 0, created = game.tick}
  storage.layout = layout
  belts()
  layout.belt_count = #layout.targets
  pipes()
  local chest = target("steel-chest", 0.5, 6.5)
  local logistic = target("storage-chest", 2.5, 6.5)
  local linked = target("linked-chest", 4.5, 6.5)
  linked.link_id = 51
  local pad = target("cargo-landing-pad", 16, 4)
  if script.active_mods["space-age"] then
    local bay = target("cargo-bay", 10, 4)
    check(bay.cargo_bay_connection_owner == pad, "fixture cargo bay disconnected")
    target("landing-pad-unloading-bay", 16, -2)
    local inventory = pad.get_inventory(defines.inventory.cargo_landing_pad_main)
    check(inventory[#inventory].set_stack{name = "iron-plate", count = 80}, "fill last cargo bay slot")
  end
  for _, entity in ipairs({chest, logistic, linked, pad}) do
    check(entity.insert{name = "copper-plate", count = 17, quality = "rare"} == 17, "fill " .. entity.name)
  end
  local station, panel = entity_settings.setup(build, target, pad, unchanged)
  target("rail-signal", -12.5, 6.5)
  target("rail-chain-signal", -10.5, 6.5)
  layout.mine = build("land-mine", 7.5, 8.5)
  layout.track = build("straight-rail", -21, -3)
  layout.groups = {
    {"belts", layout.start}, {"pipes", layout.inlet}, {"storage-tanks", layout.tank},
    {"containers", chest}, {"cargo", pad}, {"train-stops-and-signals", station},
    {"combinators-and-speakers", panel},
  }
  for _, group in ipairs(layout.groups) do
    check(settings.global["upgrade-limit-" .. group[1]].value == "common", group[1] .. " enabled by default")
  end
  for _, entry in ipairs(layout.targets) do
    check(not tracked(entry.entity), entry.name .. " tracked by default")
  end

  -- Burner generators share the existing limit, which starts enabled.
  local generator = target("burner-generator", -18, 0)
  check(settings.global["upgrade-limit-generators"].value == "unlimited", "generator default changed")
  check(tracked(generator), "burner generator not tracked by default")
  remote.call("qc-test", "set_limit", "generators", "common")
  table.insert(layout.groups, 1, {"generators", generator})
end

local function send_items()
  local layout = storage.layout
  for _, source in ipairs({layout.start, layout.feed, layout.uniform}) do
    check(source.get_transport_line(1).insert_at(0.625, "iron-plate"), "insert iron")
    check(source.get_transport_line(2).insert_at(0.625, {name = "copper-plate", quality = "uncommon"}), "insert copper")
  end
end

local function joined(first, last)
  for lane = 1, 2 do
    if not first.get_transport_line(lane).line_equals(last.get_transport_line(lane)) then return false end
  end
  return true
end

local function start_work(producer)
  local layout = storage.layout
  check(not tracked(layout.mine) and not tracked(layout.track), "floor entity tracked")
  -- This chest is built after the settings changes, unlike the rescan cases.
  target("wooden-chest", 6.5, 6.5)
  for _, entry in ipairs(layout.targets) do
    check(tracked(entry.entity), entry.name .. " missing from tracking")
    -- Only the entrance wins a roll. Factorio upgrades its partner with it.
    if entry.entity == layout.output then
      remote.call("qc-test", "prevent_first_upgrade", entry.entity)
    else
      remote.call("qc-test", "guarantee_host_upgrade", entry.entity)
    end
  end
  for _, entity in ipairs(layout.controls) do
    remote.call("qc-test", "prevent_first_upgrade", entity)
  end
  remote.call("qc-test", "guarantee_host_upgrade", layout.low_input)
  remote.call("qc-test", "guarantee_host_upgrade", layout.low_output)
  remote.call("qc-test", "guarantee_host_upgrade", layout.pending)
  remote.call("qc-test", "guarantee_host_upgrade", layout.ordered_input)
  send_items()
  entity_settings.verify(at, "before")
  layout.producer = producer(layout.surface)
  layout.started = game.tick
end

local function verify_matched_pair(y, quality)
  local input = at("underground-belt", -8.5, y)
  local output = at("underground-belt", -4.5, y)
  check(input.underground_belt_neighbour == output, "mixed undergrounds disconnected")
  check(input.quality.name == quality and output.quality.name == quality, "both ends should be " .. quality)
  check(not tracked(input) and not tracked(output), "capped undergrounds still tracked")
end

local function verify_bays(pad)
  check(at("cargo-bay", 10, 4).cargo_bay_connection_owner == pad, "cargo bay disconnected")
  check(at("landing-pad-unloading-bay", 16, -2).cargo_bay_connection_owner == pad, "unloading bay disconnected")
  check(pad.get_item_count("iron-plate") == 80, "lost cargo bay contents")
end

local function verify_upgrades()
  local layout = storage.layout
  for index, entry in ipairs(layout.targets) do
    check(not entry.entity.valid, entry.name .. " was not replaced")
    local replacement = at(entry.name, entry.position.x, entry.position.y)
    check(replacement.quality.name == "uncommon", entry.name .. " not upgraded exactly once")
    -- Only belts have a rare cap. All other groups stop at uncommon.
    check(tracked(replacement) == (index <= layout.belt_count), entry.name .. " incorrect tracking after upgrade")
  end
  for _, entity in ipairs(layout.controls) do
    check(entity.valid and entity.quality.name == "normal", "expected unchanged quality")
  end
  verify_matched_pair(-9.5, "rare")
  verify_matched_pair(3.5, "legendary")
  check(layout.removal.valid and layout.removal.to_be_deconstructed(), "lost pending deconstruction")
  check(layout.ordered_input.valid and layout.ordered_exit.valid and layout.ordered_exit.to_be_upgraded(),
    "lost pending upgrade")
  check(at("underground-belt", 1.5, -6.5).underground_belt_neighbour == at("underground-belt", 5.5, -6.5),
    "upgraded undergrounds disconnected")
  -- Two ends of the normal pair, one per mixed pair, and possibly the
  -- unpaired entrance if the marked exit disconnected.
  local expected_ends = layout.pending.valid and 4 or 5
  check(remote.call("qc-test", "upgrade_count", "underground-belt") == expected_ends,
    "aggregate alerts must count each upgraded end once")
  check(at("splitter", 7.5, -6).splitter_output_priority == "left", "splitter priority lost")
  check(at("linked-belt", -18.5, -9.5).linked_belt_neighbour == at("linked-belt", -15.5, -9.5), "belt link lost")
  check(at("linked-chest", 4.5, 6.5).link_id == 51, "chest link lost")
  if script.active_mods["space-age"] then
    verify_bays(at("cargo-landing-pad", 16, 4))
  end
  for _, entity in ipairs({at("steel-chest", 0.5, 6.5), at("storage-chest", 2.5, 6.5),
      at("linked-chest", 4.5, 6.5), at("cargo-landing-pad", 16, 4)}) do
    check(entity.get_item_count{name = "copper-plate", quality = "rare"} == 17, "cargo changed in " .. entity.name)
  end
end

local function verify_pipes()
  local layout = storage.layout
  check(layout.inlet.get_fluid_segment_id(1) == layout.outlet.get_fluid_segment_id(1), "mixed pipes disconnected")
  local fluid = layout.outlet.remove_fluid_segment_fluid(1, 500)
  check(fluid and fluid.name == "water" and fluid.amount == 200, "lost water during upgrade")
  check(layout.inlet.add_fluid_segment_fluid(1, {name = "water", amount = 123}) == 123, "mixed inlet blocked")
  check(layout.outlet.remove_fluid_segment_fluid(1, 500).amount == 123, "mixed outlet blocked")
  check(at("storage-tank", 1.5, 1.5).get_fluid_count("crude-oil") == 800, "tank contents lost")
end

local function verify_belts()
  local layout = storage.layout
  for _, dest in ipairs({layout.finish, layout.exit, layout.uniform_finish}) do
    local left, right = dest.get_transport_line(1), dest.get_transport_line(2)
    check(left.get_item_count("iron-plate") == 2, "iron did not reach the end of " .. dest.position.y)
    check(right.get_item_count{name = "copper-plate", quality = "uncommon"} == 2,
      "uncommon copper did not reach the end of " .. dest.position.y)
  end
  check(joined(layout.start, layout.finish), "mixed transport lines did not merge")
end

-- Compare the two straight runs on every tick so a delayed delivery cannot
-- pass just because both outputs eventually fill up.
local function compare_arrivals(layout, elapsed)
  for lane = 1, 2 do
    local expected = layout.uniform_finish.get_transport_line(lane).get_item_count()
    local actual = layout.finish.get_transport_line(lane).get_item_count()
    check(actual == expected, "delivery timing changed on lane " .. lane .. " at tick " .. elapsed)
    if lane == 1 and actual > (layout.delivered or 0) then
      layout.delivered = actual
      log("QC_TEST straight belts delivered plate " .. actual .. " at tick " .. elapsed)
    end
  end
end

-- Use another working sample after the belt checks so the same pad can be tested in
-- both read-contents and set-requests modes. Leave the attached bays in place.
local function circuit_requests_tick(layout, pass)
  local elapsed = game.tick - layout.request_start
  if elapsed == 1 then
    layout.request_pad = at("cargo-landing-pad", 16, 4)
    remote.call("qc-test", "guarantee_host_upgrade", layout.request_pad)
    remote.call("qc-test", "prevent_first_upgrade", at("cargo-bay", 10, 4))
    remote.call("qc-test", "prevent_first_upgrade", at("landing-pad-unloading-bay", 16, -2))
    layout.producer.disabled_by_script = false
  elseif not layout.producer.disabled_by_script and remote.call("qc-test", "snapshot", layout.producer).meter > 0 then
    layout.producer.disabled_by_script = true
  end
  if elapsed <= 60 then entity_settings.verify_circuit_requests(at, elapsed, 58) end
  if elapsed == 60 then
    local pad = at("cargo-landing-pad", 16, 4)
    check(not layout.request_pad.valid and pad.quality.name == "rare", "pad not upgraded with circuit requests")
    verify_bays(pad)
    check(pad.get_item_count{name = "copper-plate", quality = "rare"} == 22, "lost cargo during second upgrade")
    entity_settings.change_request(at)
  elseif elapsed == 90 then
    entity_settings.verify_circuit_requests(at, elapsed, 96)
    pass("circuit_requests")
    return true
  end
end

function infrastructure.tick(producer, pass)
  local layout = storage.layout
  if layout.request_start then return circuit_requests_tick(layout, pass) end
  if layout.step <= #layout.groups then
    if layout.step > 0 then
      local previous = layout.groups[layout.step]
      check(tracked(previous[2]), previous[1] .. " change did not rescan")
    end
    layout.step = layout.step + 1
    local group = layout.groups[layout.step]
    if group then
      check(not tracked(group[2]), "Common did not disable " .. group[1])
      remote.call("qc-test", "set_limit", group[1], group[1] == "belts" and "rare" or "uncommon")
    end
    return
  end

  -- Factorio merges newly built belts over time. Begin the experiment only
  -- once each lane in both straight runs uses a single internal line.
  if not layout.started then
    check(game.tick - layout.created < 240, "normal belts did not merge before upgrades")
    if joined(layout.uniform, layout.uniform_finish) and joined(layout.start, layout.finish) then
      start_work(producer)
    end
    return
  end

  -- Allow exactly one payout so each control only sees its seeded first roll.
  if not layout.producer.disabled_by_script and remote.call("qc-test", "snapshot", layout.producer).meter > 0 then
    layout.producer.disabled_by_script = true
  end
  local elapsed = game.tick - layout.started
  if elapsed <= 60 then entity_settings.check_circuits(at, elapsed) end
  compare_arrivals(layout, elapsed)
  check(joined(layout.uniform, layout.uniform_finish), "uniform transport lines split")
  local mixed = joined(layout.start, layout.finish)
  if mixed ~= layout.mixed then
    log("QC_TEST straight belt after " .. elapsed .. " ticks, both lanes joined = " .. tostring(mixed))
    layout.mixed = mixed
  end
  if elapsed == 60 then
    check(layout.producer.disabled_by_script, "expected a working sample")
    verify_upgrades()
    pass("infrastructure")
    entity_settings.verify(at, "after")
    pass("entity_settings")
    entity_settings.change_inputs(at)
    verify_pipes()
    pass("mixed_pipes")
    send_items()
  elseif elapsed == 90 then
    entity_settings.verify(at, "changed")
    pass("circuit_connections")
    if script.active_mods["space-age"] then entity_settings.enable_circuit_requests(at) end
  elseif elapsed == 410 then
    verify_belts()
    remote.call("qc-test", "set_limit", "belts", "common")
  elseif elapsed == 411 then
    check(not tracked(layout.start) and tracked(layout.inlet), "turning belts off affected tracking")
    pass("mixed_belts")
    if not script.active_mods["space-age"] then return true end
    remote.call("qc-test", "set_limit", "cargo", "rare")
    layout.request_start = game.tick
  end
end

return infrastructure
