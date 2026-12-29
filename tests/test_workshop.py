"""Check the Workshop manifest and the menu background rotation."""

from pathlib import Path
import shutil
import subprocess
import unittest


MODE = Path(__file__).resolve().parents[1] / "addons/prophunt_original/gamemodes/prop_hunt"


class WorkshopManifest(unittest.TestCase):
    def test_fork_does_not_advertise_the_upstream_download(self):
        manifest = MODE / "prop_hunt.txt"
        # A future Workshop publication can supply its own ID.
        self.assertNotRegex(manifest.read_text(encoding="utf-8"),
                            r'(?im)^\s*"?workshopid"?\s+"?135509255\b')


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
