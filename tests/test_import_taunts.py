"""Run with py -3 tests/test_import_taunts.py. All recordings are synthetic."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "tools" / "import_taunts.py"
FFMPEG = shutil.which("ffmpeg")


class ImportTaunts(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.source = self.root / "Sound files"
        self.source.mkdir()
        self.output = self.root / "phe_taunts"

    def run_tool(self, source=None, output=None, dry=False, status=0, path=None):
        args = [sys.executable, SCRIPT, source or self.source, output or self.output]
        env = os.environ.copy()
        if path is not None:
            env["PATH"] = path
        if dry:
            args.append("--dry-run")
        result = subprocess.run(args, env=env, cwd=self.root, capture_output=True, text=True)
        message = result.stdout + result.stderr
        self.assertEqual(result.returncode, status, message)
        return message

    def test_preview_collisions_and_missing_ffmpeg(self):
        for name in ("Taunt.aac", "taunt.FLAC", "other.ogg", "readme.txt"):
            (self.source / name).touch()
        self.assertIn("2 to import, 1 skipped, 0 failed.", self.run_tool(dry=True, path=""))
        self.assertFalse(self.output.exists())
        self.assertIn("Install FFmpeg", self.run_tool(status=2, path=""))
        self.assertFalse(self.output.exists())
        self.run_tool(output=self.source, dry=True, status=2)
        self.run_tool(source=self.source / "readme.txt", dry=True, status=2)

    def test_catalog_limits_and_existing_paths(self):
        folder = self.source / "Sounds"
        folder.mkdir()
        (folder / "existing.mp3").touch()
        (folder / "bad..name.wav").touch()
        (folder / ("x" * 225 + ".flac")).touch()
        existing = self.output / "SOUNDS" / "Existing.Ogg"
        existing.parent.mkdir(parents=True)
        existing.write_bytes(b"preserve")
        # Nested input paths below 255 bytes are accepted, including phe_taunts/.
        self.assertIn("1 to import, 1 skipped, 1 failed.", self.run_tool(dry=True, status=1))
        (folder / ("y" * 234 + ".ogg")).touch()
        self.assertIn("exceeds 255 bytes", self.run_tool(dry=True, status=1))
        self.assertEqual(existing.read_bytes(), b"preserve")

    def test_redirected_output(self):
        (self.source / "pack").mkdir()
        (self.source / "pack" / "test.wav").touch()
        self.output.mkdir()
        outside = self.root / "outside"
        outside.mkdir()
        link = self.output / "pack"
        if os.name == "nt":
            # A junction can be created without an elevated account.
            import _winapi
            _winapi.CreateJunction(str(outside), str(link))
        else:
            link.symlink_to(outside, target_is_directory=True)
        self.assertIn("redirected", self.run_tool(dry=True, status=1))

    @unittest.skipUnless(FFMPEG, "Needs FFmpeg")
    def test_broken_recording(self):
        file = self.source / "broken.ogg"
        file.write_bytes(b"not an Ogg")
        self.assertIn("0 imported, 0 skipped, 1 failed.", self.run_tool(source=file, status=1))
        self.assertEqual(file.read_bytes(), b"not an Ogg")
        self.assertFalse(self.output.exists())

    @unittest.skipUnless(FFMPEG, "Needs FFmpeg")
    def test_audio_formats_and_repeat_import(self):
        folder = self.source / "Music clips"
        folder.mkdir()
        output = self.source / "phe_taunts"
        clips = {
            "A.FlAc": "flac", "B.m4a": "aac", "C.AAC": "aac", "D.opus": "libopus",
            "E.OGG": "libvorbis", "F.ogg": "libopus", "G.wav": "pcm_s16le", "H.mp3": "libmp3lame",
        }
        command = [FFMPEG, "-loglevel", "error", "-f", "lavfi", "-i", "sine=sample_rate=48000:duration=0.1"]
        for name, codec in clips.items():
            command.extend(["-ac", "2", "-c:a", codec, folder / name])
        subprocess.run(command, check=True)
        originals = {p: p.read_bytes() for p in folder.iterdir()}
        self.assertIn("8 imported, 0 skipped, 0 failed.", self.run_tool(output=output))
        for path, original in originals.items():
            self.assertEqual(path.read_bytes(), original)
            data = (output / folder.name / path.with_suffix(".ogg").name).read_bytes()
            self.assertEqual(data[:6], b"OggS\x00\x02")
            self.assertEqual(data[26:35], b"\x01\x1e\x01vorbis")
            self.assertEqual(data[39], 1)
            self.assertEqual(int.from_bytes(data[40:44], "little"), 44100)
        # Existing clips keep their contents. The nested output isn't another input.
        first = output / folder.name / "A.ogg"
        first.write_bytes(b"existing clip")
        self.assertIn("0 imported, 8 skipped, 0 failed.", self.run_tool(output=output))
        self.assertEqual(first.read_bytes(), b"existing clip")
        self.assertFalse((output / output.name).exists())
        self.assertIn("1 imported", self.run_tool(source=folder / "F.ogg"))
        self.assertTrue((self.output / "F.ogg").is_file())


if __name__ == "__main__":
    unittest.main()
