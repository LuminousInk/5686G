"""Protect the exact shared salvage slots during a full Iron Exchange install."""

from collections import defaultdict
import unittest

import stage


class Bindings(unittest.TestCase):
    def setUp(self):
        root = stage.ROOT / "content"
        self.manifest = stage.load(root / "assets/archive_manifest.json")
        self.rows = defaultdict(list)
        for site in stage.load(root / "zones/sector_index.json")["sectors"]:
            for item in stage.load(root / "zones" / (site["id"] + ".json"))["objects"]:
                self.rows[item["mesh_path"]].append(item)

    def bound(self):
        models = stage.bound_models(stage.ROOT, self.rows, self.manifest)
        return {code: digest for code, _, _, digest in models}

    def test_exact_shares(self):
        bound = self.bound()
        for instance, code in stage.SHARED_SALVAGE.items():
            rows = self.rows[f"res://assets/archive/{code}.glb"]
            self.assertEqual([r["ls_tag"] for r in rows if r["instance_id"] == instance], [code])
            self.assertTrue(bound[code])
        for rows in self.rows.values():
            rows[:] = [r for r in rows if r["instance_id"] not in stage.SHARED_SALVAGE]
        self.assertEqual(bound, self.bound())

    def test_another_consumer_rejected(self):
        rows = self.rows["res://assets/archive/LS-05E05DF8C6.glb"]
        for key in ("tin_wing_rim_copy", "eden_governor_toolbox", "unrelated_consumer"):
            rows.append(dict(rows[0], instance_id=key))
            with self.assertRaisesRegex(ValueError, "Shared model"):
                self.bound()
            rows.pop()


if __name__ == "__main__":
    unittest.main()
