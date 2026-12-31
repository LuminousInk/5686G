"""Independent stage builder tests using exact already-authorized public sources."""
import hashlib
from pathlib import Path
import shutil
import tempfile
import unittest
import zipfile
import stage_afterstorm_public_closure as stage


class OwnerDesktopClosure(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = Path(__file__).resolve().parents[1] / "src"

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="afterstorm-stage-test-")
        self.root = Path(self.temp.name).resolve()
        for name in tuple(stage.MANIFESTS) + stage.MEMBERS + stage.DIRECT:
            dest = self.root / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(self.source / name, dest)
        (self.root / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        self.preset()

    def tearDown(self):
        self.temp.cleanup()

    def preset(self, platform="Windows Desktop", features="owner_first_watch", include="*.json,*.bin"):
        (self.root / "export_presets.cfg").write_text(
            '[preset.0]\nname="Owner"\nplatform="'+platform+'"\ncustom_features="'+features+'"\ninclude_filter="'+include+'"\n',
            encoding="utf-8",
        )

    def test_exact_deterministic_and_only_missing_members(self):
        result = stage.build(self.root, "Owner")
        before = result.read_bytes()
        self.assertEqual(result.stat().st_size, stage.PACK_BYTES)
        self.assertEqual(hashlib.sha256(before).hexdigest(), stage.PACK_SHA256)
        with zipfile.ZipFile(result) as archive:
            self.assertEqual(archive.namelist(), sorted(stage.MEMBERS))
            self.assertTrue(all(archive.read(x) == (self.root / x).read_bytes() for x in stage.MEMBERS))
        self.assertEqual(stage.build(self.root, "Owner").read_bytes(), before)

    def test_direct_corrupt_source_rejected_without_overwriting(self):
        path = stage.build(self.root, "Owner")
        before = path.read_bytes()
        source = self.root / stage.MEMBERS[0]
        source.write_bytes(source.read_bytes() + b"x")
        with self.assertRaisesRegex(ValueError, "original public source mismatch"):
            stage.build(self.root, "Owner")
        self.assertEqual(path.read_bytes(), before)

    def test_missing_source_fails_before_archive_write(self):
        (self.root / stage.MEMBERS[1]).unlink()
        with self.assertRaises(FileNotFoundError):
            stage.build(self.root, "Owner")
        self.assertFalse((self.root / stage.PACK_PATH).exists())

    def test_nonowner_mobile_and_missing_include_refused(self):
        for platform, features, include in [
            ("Windows Desktop", "beta", "*.bin"),
            ("Android", "owner_first_watch", "*.bin"),
            ("Web", "owner_first_watch", "*.bin"),
            ("Linux", "owner_first_watch", "*.json"),
        ]:
            with self.subTest(platform=platform, features=features, include=include):
                self.preset(platform, features, include)
                with self.assertRaises(ValueError):
                    stage.build(self.root, "Owner")
                self.assertFalse((self.root / stage.PACK_PATH).exists())


if __name__ == "__main__":
    unittest.main()
