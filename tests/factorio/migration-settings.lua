-- Let a real gun deal damage before the first legacy batch or any upgrade rolls.
data.raw["int-setting"]["batch-ticks-between-processing"].default_value = 200

if mods["quality-control"] == "2.5.1" then
  local slow = mods["space-age"] ~= nil
  -- Give each moved Startup setting a value that differs from the new Map default.
  data.raw["string-setting"]["change-modules-with-entity"].default_value = "independent"
  data.raw["double-setting"]["turret-damage-per-manufacturing-hour"].default_value = 5
  data.raw["bool-setting"]["quality_control_skip_hidden_qualities"].default_value = true
  data.raw["bool-setting"]["quality_control_hidden_qualities_sticky"].default_value = false
  data.raw["double-setting"]["percentage-chance-of-change"].default_value = slow and 0.0001 or 6
  data.raw["double-setting"]["manufacturing-hours-for-change"].default_value = slow and 1000 or 2
  data.raw["double-setting"]["quality-increase-cost"].default_value = 350
  data.raw["string-setting"]["quality-chance-accumulation-rate"].default_value = "medium"
  data.raw["bool-setting"]["crafting-speed-affects-progression"].default_value = not slow
  data.raw["bool-setting"]["turrets-contribute-credits"].default_value = slow
else
  -- Make the candidate defaults differ from the expected converted value.
  data.raw["double-setting"]["percentage-chance-of-change"].default_value = 9
  data.raw["string-setting"]["crafting-speed-scaling"].default_value = "cube-root"
end
