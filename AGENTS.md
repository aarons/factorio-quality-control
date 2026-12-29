## Project Overview

This is a Factorio mod called "Quality Control" that upgrades machine quality over time.

## Engineering Principles

Keep code clear to understand for other engineers. Clarity is more important than brevity or clever solutions.

## Context Management

Proactively delegate independent work to parallel subagents whenever doing so would improve quality, speed, or context management. Use subagents for exploration, independent verification, and code review. Preserve the primary agent's context for architectural decisions and coordination.

When delegating, ensure that explicit instructions from the user will be followed by passing those along with appropriate context to the sub-agent.

## Repository Structure

- `info.json` - metadata including name, version, dependencies, and version requirements
- `settings.lua` - configurable options available to the end user
- `data.lua` - custom input prototypes (keyboard shortcuts bound to mod functions)
- `control.lua` - main entry point, event handlers, initialization, and configuration setup
- `scripts/core.lua` - consolidated entity tracking, quality upgrade management, and batch processing
- `scripts/notifications.lua` - manages notifications and alerts
- `validate.sh` - runs all validations and tests
- `update_locales.py` - updates non-English locale files via an LLM (see `--help` and `locale-config.example.json` for options)
- `package.sh` - packages the mod for distribution
- `migrations/` - database migration scripts for version updates
- `tests/test_*.py` - various pytests

Use `./validate.sh` for testing and validation. This is the single command that runs all required checks including luacheck and pytest validations. Do not run `luacheck` or `pytest`.

### Localizations

Only update the English localization at `locale/en/locale.cfg` unless specifically asked. When adding new locale keys (e.g. for a new setting), locale test failures for non-English files are expected and can be ignored.


