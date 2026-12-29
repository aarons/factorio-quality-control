"""Exercise the real Lua processing code with a small Factorio API double."""
import shutil
import subprocess
from pathlib import Path

import pytest


@pytest.mark.parametrize("scenario", [
    "slot_progression", "empty_and_resized_slots", "meter_rules", "quality_paths",
    "technical_failure", "batch_budget", "batch_schedule", "periodic_machine", "capped_and_disabled_hosts",
    "primary_secondary_credits", "replacement", "queue_removal", "legacy_modes",
    "working_samples", "speed_scaling", "elapsed_time", "machine_inspection",
    "turret_factory_activity", "turret_damage", "turret_damage_chance", "turret_inspection",
    "progression_settings", "difficulty_presets", "quality_cost_scaling",
    "quality_cost_migration", "map_tracking_settings",
    "hourly_rate_extremes", "hourly_migration", "migrated_bonus_growth", "migrated_progress",
    "fresh_map_settings", "migration_notification", "configuration_rebuild", "legacy_upgrade_limits",
    "inspection", "lifecycle", "notifications", "failed_host_upgrade",
])
def test_independent_modules(scenario):
    lua = shutil.which("lua")
    assert lua, "Lua is required for behavioral validation"
    root = Path(__file__).resolve().parent.parent
    result = subprocess.run(
        [lua, "tests/lua/independent_modules.lua", scenario],
        cwd=root, capture_output=True, text=True, timeout=10,
    )
    assert result.returncode == 0, result.stdout + result.stderr
