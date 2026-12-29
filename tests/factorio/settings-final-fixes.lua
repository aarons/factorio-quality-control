local function default(kind, name, value)
  data.raw[kind .. "-setting"][name].default_value = value
end

default("string", "change-modules-with-entity", "independent")
default("bool", "quality_control_skip_hidden_qualities", true)
default("bool", "quality_control_hidden_qualities_sticky", false)
default("double", "turret-damage-per-manufacturing-hour", 18000)
-- Exercise the shipped crafting speed default in the base suite and a scaled rate with
-- real quality-adjusted crafting speeds in the Space Age suite.
if mods["space-age"] then
  default("string", "crafting-speed-scaling", "square-root")
  default("string", "turret-upgrade-behavior", "damage")
end
default("double", "percentage-chance-of-change", 1000)
default("string", "quality-cost-scaling", mods["space-age"] and "linear" or "compounding")
default("string", "quality-increase-cost", "low")
default("string", "quality-chance-accumulation-rate", "high")
default("string", "upgrade-limit-assembly-machines", "rare")
default("string", "upgrade-limit-beacons", "uncommon")
default("string", "upgrade-limit-turrets", "uncommon")
default("int", "batch-entities-per-tick", 1000)
default("int", "batch-ticks-between-processing", 1)
