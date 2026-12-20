"""Convert a sound file or folder to mono 44,100 Hz Ogg Vorbis taunts with FFmpeg."""

import argparse
import ntpath
import os
from pathlib import Path, PureWindowsPath
import shutil
import subprocess
import sys
import tempfile


# Restrict FFmpeg to the requested audio containers, even for a mislabeled file.
FORMATS = {
    ".flac": "flac", ".m4a": "mov", ".aac": "aac", ".opus": "ogg",
    ".ogg": "ogg", ".wav": "wav", ".mp3": "mp3",
}


def safe_name(name):
    # Match the server's taunt catalog and avoid Windows device names and aliases.
    reserved = ntpath.isreserved(name) if hasattr(ntpath, "isreserved") else PureWindowsPath(name).is_reserved()
    return (not name.startswith(".") and ".." not in name and not name.endswith((" ", "."))
            and not reserved
            and not any(c in '/\\:*?"<>|' or ord(c) < 32 or ord(c) == 127 for c in name))


def direct(path):
    try:
        return path.resolve() == path
    except (OSError, RuntimeError):
        return False  # Inaccessible directory or a link loop.


def sources(source, output):
    if source.is_file():
        yield source, Path(source.name)
        return

    def report_error(error):
        raise error

    for folder, dirs, files in os.walk(source, onerror=report_error):
        parent = Path(folder)
        dirs[:] = sorted(name for name in dirs if safe_name(name)
                         and parent / name != output and direct(parent / name))
        for name in sorted(files):
            path = parent / name
            if path.suffix.lower() in FORMATS:
                yield path, path.relative_to(source)


def destination(output, relative, folders):
    # Match both existing and planned paths case-insensitively on every platform.
    if len(("phe_taunts/" + relative.as_posix()).encode("utf-8")) > 255:
        raise ValueError("taunt path exceeds 255 bytes")
    path = output
    for name in relative.parts:
        if not safe_name(name):
            raise ValueError("unsafe taunt name")
        if path not in folders:
            entries = {}
            if path.exists():
                for child in path.iterdir():
                    key = child.name.casefold()
                    entries[key] = child if key not in entries else None
            folders[path] = entries
        path = folders[path].setdefault(name.casefold(), path / name)
        if path is None or not direct(path):
            raise ValueError("ambiguous or redirected output path")
    return path


def convert(ffmpeg, source, target):
    # FFmpeg can leave even an unsuccessful conversion with a valid-looking header.
    # Keep it out of the sound pack until the entire clip has decoded.
    with tempfile.TemporaryFile() as audio:
        result = subprocess.run([
            ffmpeg, "-nostdin", "-loglevel", "error", "-xerror", "-abort_on", "empty_output",
            "-protocol_whitelist", "file", "-f", FORMATS[source.suffix.lower()], "-i", source,
            "-map", "0:a:0", "-map_metadata", "-1", "-map_chapters", "-1",
            "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "5", "-f", "ogg", "pipe:1",
        ], stdout=audio, stderr=subprocess.PIPE)
        if result.returncode or not audio.tell():
            raise ValueError(result.stderr.decode(errors="replace").strip() or "no audio decoded")
        audio.seek(0)
        if not direct(target):
            raise ValueError("output redirected during conversion")
        target.parent.mkdir(parents=True, exist_ok=True)
        stream = target.open("xb")
        try:
            with stream:
                shutil.copyfileobj(audio, stream)
        except BaseException:
            target.unlink(missing_ok=True)
            raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="File or folder containing " + ", ".join(FORMATS))
    parser.add_argument("output", type=Path, help="Destination sound/phe_taunts folder")
    parser.add_argument("--dry-run", action="store_true", help="List conversions without writing files")
    args = parser.parse_args()
    source, output = (Path(os.path.abspath(p)) for p in (args.source, args.output))
    if not direct(source) or not direct(output):
        parser.error("Use direct paths without symbolic links or junctions.")
    if not source.is_dir() and not (source.is_file() and source.suffix.lower() in FORMATS):
        parser.error("Provide a folder or a supported audio file.")
    if source == output or (output.exists() and not output.is_dir()):
        parser.error("Choose a separate output folder.")
    ffmpeg = shutil.which("ffmpeg")
    if not args.dry_run and not ffmpeg:
        parser.error("Install FFmpeg with libvorbis and add ffmpeg to PATH, or use --dry-run.")

    folders, planned = {}, set()
    imported = skipped = failed = 0
    try:
        for path, relative in sources(source, output):
            try:
                if not path.is_file() or not direct(path):
                    raise ValueError("not a regular, local file")
                target = destination(output, relative.with_suffix(".ogg"), folders)
                if target.exists() or target in planned:
                    print(f"Skipped {path} (existing or duplicate target {target})")
                    skipped += 1
                    continue
                planned.add(target)
                if not args.dry_run:
                    convert(ffmpeg, path, target)
                print("Would import" if args.dry_run else "Imported", path, "->", target)
                imported += 1
            except (OSError, ValueError) as error:
                print(f"Failed to import {path} ({error})", file=sys.stderr)
                failed += 1
    except OSError as error:
        print(f"Cannot scan input folder ({error})", file=sys.stderr)
        failed += 1
    action = "to import" if args.dry_run else "imported"
    print(f"{imported} {action}, {skipped} skipped, {failed} failed.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
