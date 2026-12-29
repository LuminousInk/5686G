"""No donor or wearer needed for these private adaptation guard checks."""
from hashlib import sha256
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))

from strike import ease, LIMITS, style_settings
from take_audit import display_inputs


class MotionSettings(unittest.TestCase):
    def setUp(self):
        self.profile = SimpleNamespace(digest="a" * 64)
        self.valid = {key: (low + high) * .5 for key, (low, high) in LIMITS.items()}
        self.valid["calibration_sha256"] = self.profile.digest

    def test_style_tied_to_calibration(self):
        self.assertEqual(style_settings(json.dumps(self.valid), self.profile), self.valid)
        for bad in (dict(self.valid, calibration_sha256="b" * 64), dict(self.valid, other=0), {}, []):
            with self.assertRaises(ValueError):
                style_settings(json.dumps(bad), self.profile)

    def test_style_ranges(self):
        for key, (low, high) in LIMITS.items():
            for value in (low - .01, high + .01, False, "0", None, float("nan"), float("inf")):
                with self.subTest(field=key, value=value), self.assertRaises(ValueError):
                    style_settings(json.dumps({**self.valid, key: value}), self.profile)

    def test_ease_symmetric_and_clamped(self):
        x = np.arange(-10, 31)
        wave = ease(x, 0, 20)
        self.assertTrue(np.all(np.diff(wave) >= 0))
        np.testing.assert_allclose(wave + ease(x, 20, 0), 1.)
        self.assertEqual((wave[0], wave[10], wave[20], wave[30], wave[-1]), (0., 0., .5, 1., 1.))

    def test_detail_requires_matching_pair(self):
        self.assertEqual(display_inputs(None, None), ((), None))
        with TemporaryDirectory() as folder:
            path = Path(folder).resolve() / "display.json"
            path.write_bytes(b"{}")
            pin = sha256(path.read_bytes()).hexdigest()
            self.assertEqual(display_inputs(path, pin), ((str(path), pin), {}))
            for args in ((path, None), (None, pin), (path, "f" * 64)):
                with self.assertRaises(ValueError):
                    display_inputs(*args)
            path.write_bytes(b"[]")
            with self.assertRaises(ValueError):
                display_inputs(path, sha256(path.read_bytes()).hexdigest())


if __name__ == "__main__":
    unittest.main()
