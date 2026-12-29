"""Check Workshop staging, the gamemode manifest and menu background rotation."""

from pathlib import Path
import shutil
import subprocess
import sys
import unittest


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import build_workshop as workshop

MODE = workshop.ADDON / workshop.PH
MANIFEST = MODE / "prop_hunt.txt"


class WorkshopManifest(unittest.TestCase):
    def test_loose_and_first_upload_have_no_workshop_id(self):
        source = MANIFEST.read_bytes()
        self.assertNotIn(b"workshopid", source.lower())
        self.assertEqual(workshop.package_manifest(source), source)

    def test_item_id_is_a_single_root_setting(self):
        for newline in (b"\n", b"\r\n"):
            with self.subTest(newline=newline):
                source = b'"prophunt"' + newline + b'{' + newline + b'}'
                result = workshop.package_manifest(source, 2**64 - 1)
                self.assertEqual(result, source[:-1] + b'\t"workshopid"\t"18446744073709551615"' + newline + b'}')
                with self.assertRaises(ValueError):
                    workshop.package_manifest(result, "123")

    def test_invalid_or_inherited_item_id(self):
        source = MANIFEST.read_bytes()
        for item in ("", "0", "-1", "+1", "01", "135509255", "0135509255", "1 2", "1\n", "１０", 2**64):
            with self.subTest(item=item), self.assertRaises(ValueError):
                workshop.package_manifest(source, item)
        with self.assertRaises(ValueError):
            workshop.package_manifest(b'"prophunt"\n{\nWorkshopID 135509255\n}')

    def test_cli_rejects_multiple_item_ids(self):
        result = subprocess.run([sys.executable, workshop.__file__, "--workshop-id", "123",
                                 "--workshop-id", "456"], capture_output=True, text=True)
        self.assertEqual(result.returncode, 2)
        self.assertIn("at most once", result.stderr)

    def test_only_the_exact_repository_section_is_omitted(self):
        before = b"# Credits\r\n\r\n## AI assistance examples\r\nKeep this.\r\n"
        note = b"## AI assistance\r\nRemove this.\r\n### Details\r\nRemove this too.\r\n"
        after = b"## Playtesters\r\nKeep them.\r\n"
        self.assertEqual(workshop.package_credits(before + note + after), before + after)
        self.assertEqual(workshop.package_credits(before + note), before)
        self.assertEqual(workshop.package_credits(before), before)

    @unittest.skipUnless((ROOT / ".git").exists() and shutil.which("git"), "Requires a Git checkout")
    def test_staging_keeps_the_license_and_does_not_edit_the_checkout(self):
        manifest, credits = MANIFEST.read_bytes(), (ROOT / "CREDITS.md").read_bytes()
        files = workshop.package_files(workshop_id="1234567890")
        self.assertIn(b'"workshopid"\t"1234567890"', files[workshop.PH + "prop_hunt.txt"])
        self.assertEqual(files[workshop.PH + "license.txt"], (workshop.ADDON / "COPYNG").read_bytes())
        self.assertNotIn(b"## AI assistance", files[workshop.PH + "credits.txt"])
        self.assertIn(b"## Original gamemode", files[workshop.PH + "credits.txt"])
        self.assertEqual(MANIFEST.read_bytes(), manifest)
        self.assertEqual((ROOT / "CREDITS.md").read_bytes(), credits)


class MenuBackgrounds(unittest.TestCase):
    def test_all_32_slots_are_present(self):
        slots = sorted(p.name.split("_", 1)[0] for p in (MODE / "backgrounds").glob("*.jpg"))
        self.assertEqual(slots, [f"{i:02d}" for i in range(1, 33)])

    @unittest.skipUnless(shutil.which("ffmpeg"), "FFmpeg needed to decode menu images")
    def test_distinct_full_hd_scenes(self):
        seen = {}
        for image in sorted((MODE / "backgrounds").glob("*.jpg")):
            with self.subTest(scene=image.name):
                result = subprocess.check_output([
                    "ffmpeg", "-nostdin", "-v", "error", "-xerror", "-i", str(image),
                    "-frames:v", "1", "-pix_fmt", "rgb24", "-f", "framehash", "-hash", "sha256", "-"
                ], text=True)
                self.assertRegex(result, r"(?m)^#dimensions\s+0:\s*1920x1080\s*$")
                frame, = [line for line in result.splitlines() if line and not line.startswith("#")]
                digest = frame.rsplit(",", 1)[-1].strip()
                self.assertNotIn(digest, seen, f"Duplicate of {seen.get(digest)}")
                seen[digest] = image.name


if __name__ == "__main__":
    unittest.main()
