"""Build and extract-check a local Prop Hunt GMA. Never uploads anything."""

import argparse
from fnmatch import fnmatchcase
import hashlib
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory
import zlib

if __package__:
    from . import localization
else:
    import localization


ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "addons/prophunt_original"
PH = "gamemodes/prop_hunt/"
PACK = PH + "gamemode/sv_taunt_pack.lua"
SOUND = PH + "content/sound/"
RUNTIME = (
    "addon.json", "lua/prop_hunt/settings.lua", "materials/prop_hunt/maps/*.jpg",
    "resource/localization/*/prophunt_*.properties",
    "gamemodes/fretta/fretta.txt", "gamemodes/fretta/gamemode/*.lua",
    PH + "prop_hunt.txt", PH + "icon24.png", PH + "logo.png", PH + "backgrounds/*.jpg",
    PH + "gamemode/*.lua", PH + "entities/entities/*.lua",
)


def read_source(path):
    if path.resolve() != path or not path.is_file():
        raise ValueError(f"Missing or redirected source file: {path}")
    return path.read_bytes()


def package_manifest(manifest, workshop_id=None):
    # A loose server should never direct joining players to a private item.
    if re.search(rb'(?i)\bworkshopid\b', manifest):
        raise ValueError("Keep the source manifest free of Workshop IDs. Use --workshop-id.")
    if workshop_id is None:
        return manifest

    item = str(workshop_id)
    if not re.fullmatch(r"[1-9][0-9]{0,19}", item) or int(item) >= 2**64:
        raise ValueError("Expected a positive decimal 64-bit Workshop item ID.")
    if item == "135509255":
        raise ValueError("Cannot use the original gamemode's Workshop ID.")

    root = re.match(rb'\s*"?prophunt"?\s*\{[ \t]*(\r?\n)', manifest)
    if not root:
        raise ValueError("Cannot locate the Prop Hunt manifest root.")
    entry = b'\t"workshopid"\t"' + item.encode("ascii") + b'"' + root[1]
    return manifest[:root.end()] + entry + manifest[root.end():]


def package_credits(markdown):
    # Keep the repository-only note out of the GMA, preserving later credits.
    return re.sub(rb"(?ms)^## AI assistance\r?$.*?(?=^#{1,2}[ \t]|\Z)", b"", markdown)


def package_files(with_classic=False, workshop_id=None):
    # Never stage a working add-on directory, private data or a local sound tree.
    tracked = subprocess.check_output(["git", "ls-files", "-z"], cwd=ADDON)
    names = set(tracked.decode("utf-8").split("\0")[:-1])
    files = {}
    for name in sorted(names):
        # gmad rejects the unused legacy map script. Moving it into gamemode/maps
        # would enable a new damage hook, changing the behavior of the live game.
        if name in ("COPYNG", "README.md", PH + "content/maps/de_port.lua") or name.startswith(SOUND):
            continue
        if not any(fnmatchcase(name, pattern) for pattern in RUNTIME):
            raise ValueError(f"Review new add-on file before packaging: {name}")
        files[name] = read_source(ADDON / name)

    localization.check_package(files)
    manifest = PH + "prop_hunt.txt"
    files[manifest] = package_manifest(files[manifest], workshop_id)
    files[PH + "license.txt"] = read_source(ADDON / "COPYNG")
    files[PH + "credits.txt"] = package_credits(read_source(ROOT / "CREDITS.md"))

    # Only the 13 file-backed Classic rows use legacy recordings. Keep the
    # other 19 stock paths intact. Filter the staged copy to avoid missing
    # sounds and accidental registration from another mounted add-on.
    row = re.compile(rb'(?m)^[ \t]*\{"[^"]+",\s*"(taunts/[a-z0-9_/]+\.wav)"\},[ \t]*\r?\n')
    clips = row.findall(files[PACK])
    if len(set(clips)) != 13 or files[PACK].count(b'"taunts/') != 13:
        raise ValueError("Classic sound list changed. Review the packaged sound selection.")
    if with_classic:
        for clip in clips:
            name = SOUND + clip.decode("ascii")
            if name not in names:
                raise ValueError(f"Missing tracked Classic recording: {name}")
            files[name] = read_source(ADDON / name)
    else:
        files[PACK] = row.sub(b"", files[PACK])
    return files


def normalize_timestamp(archive, timestamp):
    # GMAD v3 writes the current time after magic, version and Steam ID.
    # Use the commit time so repeated builds of the same checkout match.
    data = bytearray(archive.read_bytes())
    if data[:5] != b"GMAD\x03" or zlib.crc32(data[:-4]) != int.from_bytes(data[-4:], "little"):
        raise ValueError("Unexpected GMA version or checksum mismatch.")
    data[13:21] = timestamp.to_bytes(8, "little")
    data[-4:] = zlib.crc32(data[:-4]).to_bytes(4, "little")
    archive.write_bytes(data)


def verify_extraction(folder, files):
    # addon.json is consumed as GMA metadata, not a mounted file.
    expected = files.keys() - {"addon.json"}
    actual = {path.relative_to(folder).as_posix() for path in folder.rglob("*") if path.is_file()}
    if expected != actual:
        raise ValueError(f"Extracted file list mismatch: {sorted(expected ^ actual)}")
    for name in expected:
        if (folder / name).read_bytes() != files[name]:
            raise ValueError(f"Extracted file differs: {name}")


def build(gmad, with_classic=False, workshop_id=None):
    files = package_files(with_classic, workshop_id)
    timestamp = int(subprocess.check_output(["git", "log", "-1", "--format=%ct"], cwd=ROOT))
    output = ROOT / "build" / ("private" if with_classic else "workshop")
    output.mkdir(parents=True, exist_ok=True)
    destination = output / ("prop_hunt_classic.gma" if with_classic else "prop_hunt.gma")
    with TemporaryDirectory(dir=output) as folder:
        base = Path(folder)
        stage, archive, extract = base / "stage", base / destination.name, base / "extract"
        for name, data in files.items():
            target = stage / name
            target.parent.mkdir(exist_ok=True, parents=True)
            target.write_bytes(data)
        subprocess.run([gmad, "create", "-folder", stage, "-out", archive, "-quiet"], check=True)
        normalize_timestamp(archive, timestamp)
        subprocess.run([gmad, "extract", "-file", archive, "-out", extract, "-quiet"], check=True)
        verify_extraction(extract, files)
        if not with_classic:
            icon = base / "workshop.jpg"
            icon.write_bytes(read_source(ROOT / "docs/branding/workshop.jpg"))
            icon.replace(output / icon.name)
        archive.replace(destination)
    print(f"Verified {len(files) - 1} files in {destination}")
    print("SHA-256", hashlib.sha256(destination.read_bytes()).hexdigest())
    if with_classic:
        print("Private testing only. Includes 13 upstream WAVs pending distribution review.")
    return destination


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gmad", default="gmad", help="Path to Garry's Mod bin/gmad executable")
    parser.add_argument("--workshop-id", action="append", default=[], metavar="ID",
                        help="Set the existing Workshop item ID in the packaged manifest only")
    parser.add_argument("--with-classic", action="store_true",
                        help="Create a separate private test build with the 13 Classic recordings")
    args = parser.parse_args()
    if len(args.workshop_id) > 1:
        parser.error("Specify --workshop-id at most once.")
    workshop_id = args.workshop_id[0] if args.workshop_id else None
    executable = shutil.which(args.gmad)
    if not executable:
        parser.error("Specify the path to Garry's Mod gmad executable with --gmad.")
    try:
        build(executable, args.with_classic, workshop_id)
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Build failed: {error}\n")
