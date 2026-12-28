"""Check the Workshop metadata of the shipped gamemode."""

from pathlib import Path
import unittest


class WorkshopManifest(unittest.TestCase):
    def test_fork_does_not_advertise_the_upstream_download(self):
        root = Path(__file__).resolve().parents[1]
        manifest = root / "addons/prophunt_original/gamemodes/prop_hunt/prop_hunt.txt"
        # A future Workshop publication can supply its own ID.
        self.assertNotRegex(manifest.read_text(encoding="utf-8"),
                            r'(?im)^\s*"?workshopid"?\s+"?135509255\b')


if __name__ == "__main__":
    unittest.main()
