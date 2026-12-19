"""Preview or copy tracked Prop Hunt files from this checkout to a local server."""

import argparse
import hashlib
from datetime import datetime
from pathlib import Path
import shutil
import subprocess
import time


ROOT = Path(__file__).resolve().parents[1]
ADDONS = ("addons/prophunt_original", "addons/ph_dev_menu")


def digest(path):
    return hashlib.sha256(path.read_bytes()).digest() if path.exists() else None


def live_order(change):
    name = change[0]
    # Load the map-state migration before the new settings, then update the menu last.
    if name.endswith("/sv_config.lua"):
        return 0
    if name.endswith("/prop_hunt/settings.lua"):
        return 1
    # Rebind the field list after both menu handlers have been replaced.
    if name.endswith("/autorun/phdev_boot.lua"):
        return 4
    return 3 if name.startswith("addons/ph_dev_menu/") else 2


def sync(server, apply, live=False):
    game = server.resolve() / "garrysmod"
    if not (game / "addons").is_dir():
        raise SystemExit(f"Missing server folder: {game / 'addons'}")
    tracked = subprocess.check_output(
        ["git", "ls-files", "-z", "--", *ADDONS], cwd=ROOT
    ).decode("utf-8").split("\0")[:-1]
    if not all(any(name.startswith(addon + "/") for name in tracked) for addon in ADDONS):
        raise SystemExit("Both add-ons must be tracked in this checkout.")

    changes = []
    for name in tracked:
        src, dst = ROOT / name, game / name
        if src.resolve() != src or dst.resolve() != dst or not src.is_file():
            raise SystemExit(f"Check missing file or redirected path: {name}")
        before, after = digest(dst), digest(src)
        if before != after:
            print("New" if before is None else "Changed", name)
            changes.append((name, before, after))

    print(f"Checked {len(tracked)} files. {len(changes)} to copy.")
    if not apply or not changes:
        return
    backup = game.parent / "backups" / datetime.now().strftime("before-sync-%Y%m%d-%H%M%S-%f")
    backup.mkdir(parents=True, exist_ok=False)
    print("Backup folder", backup)
    for name, before, _ in changes:
        if before is not None:
            saved = backup / name
            saved.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(game / name, saved)
            if digest(saved) != before:
                raise SystemExit(f"Backup mismatch: {name}")
    if live:
        changes.sort(key=live_order)
    previous_lua = False
    for name, before, after in changes:
        src, dst = ROOT / name, game / name
        # Garry's Mod can skip Lua refresh events in a burst of file writes.
        if live and previous_lua and src.suffix == ".lua":
            time.sleep(0.35)
        previous_lua = src.suffix == ".lua"
        if digest(dst) != before or digest(src) != after:
            raise SystemExit(f"File changed during sync: {name}")
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dst)
        if digest(dst) != after:
            raise SystemExit(f"Copy mismatch: {name}")
    print(f"Copied and verified {len(changes)} files.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("server", type=Path, help="Server directory containing garrysmod")
    parser.add_argument("--apply", action="store_true", help="Back up and copy changes")
    parser.add_argument("--live", action="store_true", help="Space out Lua updates on a running LAN server")
    args = parser.parse_args()
    sync(args.server, args.apply, args.live)
