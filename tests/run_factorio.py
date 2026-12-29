#!/usr/bin/env python3
"""Isolated Factorio integration runner, adapted from Auto-Loader.

Use ./validate.sh --in-game. Workspaces are retained, including on failure.
By default only base, quality/recycler, the working mod, and the fixture are enabled.
"""
import argparse
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile


REPO = Path(__file__).resolve().parents[1]
FIXTURES = REPO / "tests/factorio"
PREVIOUS_RELEASE = "64255699cae4de5ffd4882daac2e67a31127d204"  # 2.5.1
RUNTIME_FILES = ("info.json", "control.lua", "data.lua", "settings.lua", "scripts", "migrations", "locale")
PREFIX = "QC_TEST "
CASES = ("capped_host", "capacity", "late_insert", "turrets", "earned_reload", "upgrade_sounds",
         "infrastructure", "entity_settings", "circuit_connections", "mixed_pipes", "mixed_belts")
FAILURES = ("QC_TEST FAIL:", "Error while running", "Error ", "Factorio crashed")


def find_factorio(explicit=None):
    candidates = [explicit] if explicit else [
        "/Applications/factorio.app/Contents/MacOS/factorio", shutil.which("factorio")]
    return next((Path(p).resolve() for p in candidates
                 if p and Path(p).is_file() and os.access(p, os.X_OK)), None)


def find_data(executable, explicit=None):
    candidates = [Path(explicit).resolve()] if explicit else [
        executable.parent.parent / "data", executable.parent.parent.parent / "data"]
    return next((p for p in candidates
                 if all((p / name / "info.json").is_file() for name in ("base", "quality"))), None)


def check_log(path, markers=()):
    output = path.read_text(errors="replace")
    if any(failure in output for failure in FAILURES):
        raise RuntimeError(f"Factorio reported an error; inspect {path}\n{output[-6000:]}")
    for marker in markers:
        if marker not in output:
            raise RuntimeError(f"Missing {marker!r}; inspect {path}\n{output[-3000:]}")
    return output


def run_bounded(command, path, timeout, markers=()):
    try:
        with path.open("w") as output:
            subprocess.run(command, stdout=output, stderr=subprocess.STDOUT,
                           check=True, timeout=timeout)
    except subprocess.SubprocessError as error:
        raise RuntimeError(f"Factorio launch failed ({error}); inspect {path}\n"
                           + path.read_text(errors="replace")[-6000:]) from error
    return check_log(path, markers)


def stop_process(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()


def save_checkpoint(command, path, checkpoint, timeout):
    """Wait for the actual save to finish, not merely the Lua save request."""
    with path.open("w") as output:
        # Keep stdin open: a detached Factorio server otherwise logs EOF as an
        # error even though it can continue ticking.
        process = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=output, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                log = check_log(path)
                if process.poll() is not None:
                    raise RuntimeError(f"Factorio exited before checkpoint completion; inspect {path}")
                if "QC_TEST CHECKPOINT" in log and checkpoint.is_file() and zipfile.is_zipfile(checkpoint):
                    with zipfile.ZipFile(checkpoint) as archive:
                        if archive.testzip() is not None:
                            raise RuntimeError(f"Corrupt checkpoint: {checkpoint}")
                    return log
                time.sleep(0.1)
            raise RuntimeError(f"Factorio checkpoint timed out after {timeout}s; inspect {path}")
        finally:
            stop_process(process)
            process.stdin.close()


def install_mod(root, previous=False):
    # Explicit runtime inputs keep tests, local dependencies, and private files out.
    if previous:
        archive = root / "previous.zip"
        subprocess.run(["git", "-C", str(REPO), "archive", "--format=zip", "-o", str(archive),
                        PREVIOUS_RELEASE, "--", *RUNTIME_FILES], check=True)
        with zipfile.ZipFile(archive) as release:
            info = json.loads(release.read("info.json"))
            mod = root / "mods" / f"{info['name']}_{info['version']}"
            release.extractall(mod)
    else:
        info = json.loads((REPO / "info.json").read_text())
        mod = root / "mods" / f"{info['name']}_{info['version']}"
        mod.mkdir(parents=True)
        for name in RUNTIME_FILES:
            copy = shutil.copytree if (REPO / name).is_dir() else shutil.copy2
            copy(REPO / name, mod / name)

    # All instrumentation is confined to this disposable copy. No production
    # event handler, API object, RNG, or processing function is replaced.
    shutil.copy2(FIXTURES / "hooks.lua", mod / "qc_test_hooks.lua")
    with (mod / "control.lua").open("a") as output:
        output.write('\nrequire("qc_test_hooks")\n')
    notifications = mod / "scripts/notifications.lua"
    source = notifications.read_text()
    anchor = "return notifications"
    if source.count(anchor) != 1:
        raise RuntimeError("Cannot expose inspection helper: notifications.lua return changed")
    notifications.write_text(source.replace(
        anchor, "notifications.test_append_module_info = append_module_info\n" + anchor))
    return mod


def prepare_workspace(root, data, space_age=False, migration=False):
    root.mkdir(parents=True, exist_ok=True)
    mod = install_mod(root, previous=migration)
    info = json.loads((mod / "info.json").read_text())
    fixture_name = "quality-control-test"
    fixture = root / "mods" / f"{fixture_name}_0.1.0"
    fixture.mkdir()
    (fixture / "info.json").write_text(json.dumps({
        "name": fixture_name, "version": "0.1.0", "title": "Quality Control engine tests",
        "author": "Quality Control", "factorio_version": info["factorio_version"],
        "dependencies": [info["name"]],
    }))
    if migration:
        shutil.copy2(FIXTURES / "migration.lua", fixture / "control.lua")
        shutil.copy2(FIXTURES / "migration-settings.lua", fixture / "settings-final-fixes.lua")
    else:
        for name in ("control.lua", "infrastructure.lua", "entity_settings.lua",
                     "data-final-fixes.lua", "settings-final-fixes.lua"):
            shutil.copy2(FIXTURES / name, fixture / name)
    enabled = {"base", "quality", info["name"], fixture_name}
    builtins = {json.loads(p.read_text())["name"] for p in data.glob("*/info.json")
                if p.parent.name != "core"}
    # Quality gained a required recycler dependency in Factorio 2.1.
    if "recycler" in builtins:
        enabled.add("recycler")
    if space_age:
        if not {"space-age", "elevated-rails"} <= builtins:
            raise RuntimeError("--space-age requires Space Age and Elevated Rails data")
        enabled.update({"space-age", "elevated-rails"})
    (root / "mods/mod-list.json").write_text(json.dumps({"mods": [
        {"name": name, "enabled": name in enabled}
        for name in sorted(builtins | enabled)]}))
    (root / "user/saves").mkdir(parents=True)
    (root / "config.ini").write_text(
        f"[path]\nread-data={data}\nwrite-data={root}/user\n"
        "[general]\ncheck-updates=false\n"
        "[other]\nshow-tips-and-tricks=false\n")
    server = json.loads((data / "server-settings.example.json").read_text())
    server.update({
        "name": "Quality Control isolated tests", "visibility": {"public": False, "lan": False},
        "require_user_verification": False, "auto_pause": False,
        "autosave_interval": 0, "non_blocking_saving": False,
        "username": "", "password": "", "token": "", "allow_commands": "false",
        "game_password": os.urandom(16).hex(),
    })
    (root / "server.json").write_text(json.dumps(server))
    return mod


def factorio_command(root, executable):
    return [str(executable), "--config", str(root / "config.ini"), "--mod-directory", str(root / "mods")]


def create_save(root, command, timeout):
    initial = root / "initial.zip"
    run_bounded(command + ["--create", str(initial), "--map-gen-seed", "12345"],
                root / "create.log", timeout)
    return initial


def server_command(root, command, save):
    return command + ["--start-server", str(save), "--server-settings", str(root / "server.json"),
                      "--bind", "127.0.0.1", "--port", "0"]


def check_map_defaults(root, command, timeout):
    # Factorio wrote the fixture preferences to its own mod-settings.dat.
    # Restore the shipped prototypes and create another game. Its selected
    # Map settings can now come only from the saved preferences.
    if not (root / "mods/mod-settings.dat").is_file():
        raise RuntimeError(f"Factorio did not save mod settings in {root}")
    overrides = root / "mods/quality-control-test_0.1.0/settings-final-fixes.lua"
    temporary = overrides.rename(root / overrides.name)
    try:
        log = run_bounded(command + ["--create", str(root / "defaults.zip"), "--map-gen-seed", "12345"],
                          root / "defaults.log", timeout, ["QC_TEST PASS map_defaults"])
    finally:
        temporary.rename(overrides)
    print("\n".join(line for line in log.splitlines() if PREFIX in line))


def run_migration(root, executable, data, args):
    previous = prepare_workspace(root, data, space_age=args.space_age, migration=True)
    command = factorio_command(root, executable)
    initial = create_save(root, command, args.timeout)
    legacy = root / "user/saves/qc-legacy.zip"
    save_checkpoint(server_command(root, command, initial), root / "legacy.log", legacy, args.timeout)

    # Leave only the candidate installed. The fixture mod and the save stay intact.
    previous.rename(root / previous.name)
    install_mod(root)
    # A server saves back to its input file on shutdown. Keep the old save
    # available to reproduce the exact same migration in this workspace.
    upgrade_input = root / "upgrade-input.zip"
    shutil.copy2(legacy, upgrade_input)
    migrated = root / "user/saves/qc-migrated.zip"
    save_checkpoint(server_command(root, command, upgrade_input), root / "upgrade.log", migrated, args.timeout)
    upgrade_log = check_log(root / "upgrade.log", ["QC_TEST PASS migration"])
    reload_log = run_bounded(command + [
        "--benchmark", str(migrated), "--benchmark-ticks", "500", "--benchmark-runs", "1"],
        root / "reload.log", args.timeout, ["QC_TEST PASS map_edits", "QC_TEST PASS migrated_reload"])
    print("\n".join(line for line in (upgrade_log + reload_log).splitlines() if PREFIX in line))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--factorio", default=os.environ.get("QC_FACTORIO"))
    parser.add_argument("--data", default=os.environ.get("QC_FACTORIO_DATA"))
    parser.add_argument("--space-age", action="store_true", help="Include cargo bays and landing pad logistics")
    parser.add_argument("--timeout", type=float, default=120, help="Seconds per launch")
    args = parser.parse_args()
    if not math.isfinite(args.timeout) or args.timeout <= 0:
        parser.error("--timeout must be a finite positive number")
    executable = find_factorio(args.factorio)
    if executable is None:
        parser.error("Factorio not found; use --factorio or QC_FACTORIO (engine tests cannot be skipped)")
    data = find_data(executable, args.data)
    if data is None:
        parser.error("Factorio data with base and quality not found; use --data or QC_FACTORIO_DATA")

    root = Path(tempfile.mkdtemp(prefix="quality-control-test-"))
    print(f"Test workspace and logs: {root}", flush=True)
    prepare_workspace(root, data, space_age=args.space_age)
    command = factorio_command(root, executable)
    initial = create_save(root, command, args.timeout)
    checkpoint = root / "user/saves/qc-earned.zip"
    first_log = save_checkpoint(server_command(root, command, initial),
                                root / "progress.log", checkpoint, args.timeout)
    reload_log = run_bounded(command + [
        "--benchmark", str(checkpoint), "--benchmark-ticks", "1200",
        "--benchmark-runs", "1"], root / "reload.log", args.timeout,
        ["QC_TEST PASS earned_reload", "QC_TEST SUCCESS"])
    combined = first_log + reload_log
    required_cases = CASES + ("circuit_requests",) if args.space_age else CASES
    for case in required_cases:
        if f"QC_TEST PASS {case}" not in combined:
            raise RuntimeError(f"Missing passing case {case}; inspect {root}")
    print("\n".join(line for line in combined.splitlines() if PREFIX in line))
    check_map_defaults(root, command, args.timeout)
    run_migration(root / "migration", executable, data, args)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
