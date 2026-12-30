"""Guard native GMod translations, numbered fields and the Lua-only fallback."""

from pathlib import Path
import re
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import localization as loc


class ShippedTranslations(unittest.TestCase):
    def test_server_registers_every_language_once(self):
        init = loc.FALLBACK.with_name("init.lua").read_text(encoding="utf-8")
        languages = re.search(r"local languages = \{([^}]+)\}", init)
        self.assertIsNotNone(languages)
        self.assertCountEqual(re.findall(r'"([a-z-]+)"', languages[1]), loc.LANGUAGES)
        self.assertEqual(len(set(loc.LANGUAGES)), len(loc.LANGUAGES))
        self.assertIn("ipairs(languages)", init)
        picker = loc.FALLBACK.with_name("cl_language_picker.lua").read_text(encoding="utf-8")
        self.assertCountEqual(re.findall(r'\{"([a-z-]+)",', picker), ("auto", *loc.LANGUAGES))

    def test_catalogues_and_english_fallback_match(self):
        self.assertEqual(loc.LANGUAGES[0], "en")
        self.assertEqual({p.name for p in loc.ROOT.iterdir() if p.is_dir()}, set(loc.LANGUAGES))
        files = {p.name for p in (loc.ROOT / "en").glob("prophunt_*.properties")}
        for lang in loc.LANGUAGES:
            with self.subTest(lang=lang):
                self.assertEqual(files, {p.name for p in (loc.ROOT / lang).glob("prophunt_*.properties")})
        english = loc.verify()
        self.assertEqual(loc.FALLBACK.read_text(encoding="utf-8"), loc.lua_fallback(english),
                         "Run tools/localization.py --write after updating the catalogues")

    def test_package_rejects_missing_catalogue_and_stale_fallback(self):
        files = {p.relative_to(loc.ADDON).as_posix(): p.read_bytes()
                 for p in loc.ROOT.glob("*/prophunt_*.properties")}
        fallback = loc.FALLBACK.relative_to(loc.ADDON).as_posix()
        files[fallback] = loc.FALLBACK.read_bytes()
        loc.check_package(files)
        missing = "resource/localization/fr/prophunt_menu.properties"
        original = files.pop(missing)
        with self.assertRaisesRegex(ValueError, "tracked translation files"):
            loc.check_package(files)
        files[missing] = original
        files[fallback] = b"return {}"
        with self.assertRaisesRegex(ValueError, "cl_english.lua"):
            loc.check_package(files)

    def test_literal_keys_exist(self):
        # Include keys passed through tables and conditional expressions. The
        # Lua test covers IDs assembled from the live stock content instead.
        english = loc.verify()
        groups = "|".join(sorted({key.partition(".")[0] for key in english}))
        literal = re.compile(rf"""["']((?:{groups})\.[a-z0-9_.]*[a-z0-9_])["']""")
        call = re.compile(r"""\b(?:PHText|PHFindText|T|findText)\(\s*["']([a-z0-9_]+\.[a-z0-9_.]*[a-z0-9_])["']""")
        for path in (loc.ADDON / "gamemodes").rglob("*.lua"):
            if path == loc.FALLBACK:
                continue
            source = path.read_text(encoding="utf-8")
            missing = (set(literal.findall(source)) | set(call.findall(source))) - english.keys()
            self.assertFalse(missing, f"{path.name} references unknown keys {sorted(missing)}")


class CatalogueValidation(unittest.TestCase):
    def setUp(self):
        folder = TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        for lang in ("en", "fr"):
            (self.root / lang).mkdir()
        self.source = self.root / "en/prophunt_test.properties"
        self.target = self.root / "fr/prophunt_test.properties"

    def test_native_escapes_and_lua_quoting(self):
        self.source.write_text('\n# comment\nprophunt.test.name=Link\\: "{1}"\\n100%\n', encoding="utf-8")
        values = loc.read_catalog(self.source)
        self.assertEqual(values, {"test.name": 'Link: "{1}"\n100%'})
        self.assertIn(r'["test.name"] = "Link: \"{1}\"\n100%",', loc.lua_fallback(values))

    def test_reject_invalid_native_files(self):
        row = "prophunt.test.name=Hello\n"
        for text in (row, "\ufeff\n" + row, "\n" + row * 2, "\nprophunt.other.name=Hello",
                     "\nprophunt.test.name=", "\nprophunt.test.name=Test: {1}",
                     "\nprophunt.test.name={0}", "\nprophunt.test.name={name}"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                self.source.write_text(text, encoding="utf-8")
                loc.read_catalog(self.source)

    def test_reordering_allowed_but_keys_and_field_counts_must_match(self):
        self.source.write_text("\nprophunt.test.name={1} has {2}\n", encoding="utf-8")
        with patch.object(loc, "ROOT", self.root), patch.object(loc, "LANGUAGES", ("en", "fr")):
            self.target.write_text("\nprophunt.test.name={2} pour {1}\n", encoding="utf-8")
            self.assertEqual(loc.verify(), {"test.name": "{1} has {2}"})
            for row in ("other={2} pour {1}", "name={1}", "name={1} {1} {2}", "name={1} {3}"):
                with self.subTest(row=row), self.assertRaises(ValueError):
                    self.target.write_text(f"\nprophunt.test.{row}\n", encoding="utf-8")
                    loc.verify()

    def test_keep_commands_bindings_and_line_breaks(self):
        with patch.object(loc, "ROOT", self.root), patch.object(loc, "LANGUAGES", ("en", "fr")):
            for token in ("!rtd", "!roll", "[R]", r"\n", "GPoints", "gm_showhelp", "materials/prop_hunt/sprays/"):
                with self.subTest(token=token):
                    self.source.write_text(f"\nprophunt.test.name=Use {token} now\n", encoding="utf-8")
                    self.target.write_text("\nprophunt.test.name=Utiliser\n", encoding="utf-8")
                    with self.assertRaisesRegex(ValueError, "missing literals"):
                        loc.verify()


if __name__ == "__main__":
    unittest.main()
