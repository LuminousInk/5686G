"""Protect the exact shared salvage slots during a full Iron Exchange install."""

from collections import defaultdict
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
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

    def test_canonical_iron_and_metroplex_do_not_overlap(self):
        roles = stage.iron_roles(self.rows, self.manifest)
        bound = self.bound()
        for sector, expected in (("waco_bridge", 57), ("fort_hood", 30), ("dealey", 34), ("stockyards", 52)):
            self.assertEqual(sum(key.startswith(sector + "_") for key in roles), expected)
        self.assertEqual(len(bound), 83)
        for key in ("dealey_last_coach_radio", "dealey_union_supper", "stockyards_waybill_phone"):
            self.assertNotIn(key, roles)
            self.assertNotIn(next(row["ls_tag"] for rows in self.rows.values()
                                  for row in rows if row["instance_id"] == key), bound)

    def test_missing_duplicate_or_retagged_binding(self):
        row = next(row for rows in self.rows.values() for row in rows
                   if row["instance_id"] == "fort_hood_t51_pool_05")
        rows = self.rows[row["mesh_path"]]
        rows.remove(row)
        with self.assertRaisesRegex(ValueError, "Missing Iron binding"):
            self.bound()
        rows.extend([row, dict(row)])
        with self.assertRaisesRegex(ValueError, "Duplicate or changed Iron"):
            self.bound()
        rows.pop()
        row["ls_tag"] = "LS-19CEA5689A"
        with self.assertRaisesRegex(ValueError, "changed Iron binding"):
            self.bound()

    def test_same_stem_outside_archive_and_indirect_consumer(self):
        path = "res://assets/archive/LS-6903686B3A.glb"
        other = path.replace("assets/archive", "archive/metroplex")
        self.rows[other] = [dict(self.rows[path][0], mesh_path=other, instance_id="unrelated_consumer")]
        with self.assertRaisesRegex(ValueError, "Indirect Iron"):
            self.bound()
        self.rows[other] = self.rows.pop(path)
        for row in self.rows[other]:
            row["mesh_path"] = other
        with self.assertRaisesRegex(ValueError, "Indirect Iron"):
            self.bound()

    def test_public_subset_preserves_names_and_rejects_extra_shares(self):
        def subset():
            return set(stage.bound_models(stage.ROOT, self.rows, self.manifest, public_only=True))
        self.assertEqual(subset(), set(stage.public_models(stage.ROOT)))
        rows = self.rows["res://assets/archive/LS-6903686B3A.glb"]
        rows.append(dict(rows[0], instance_id="waco_bridge_exchange_unreviewed"))
        with self.assertRaisesRegex(ValueError, "Shared model"):
            subset()

    def test_later_district_pickup_cannot_fall_through_to_iron(self):
        item = next(row for rows in self.rows.values() for row in rows
                    if row["instance_id"] == "dealey_last_coach_radio")
        for field in ("archive_key", "asset_tag"):
            key = item[field]
            previous = self.manifest["slots"].get(key)
            self.manifest["slots"][key] = {"mesh_path": "res://assets/archive/LS-6903686B3A.glb"}
            for public_only in (True, False):
                with self.assertRaisesRegex(ValueError, "Indirect Iron"):
                    list(stage.bound_models(stage.ROOT, self.rows, self.manifest, public_only))
            if previous is None:
                del self.manifest["slots"][key]
            else:
                self.manifest["slots"][key] = previous
        self.assertEqual(len(self.bound()), 83)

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

    @unittest.skipUnless(shutil.which("godot"), "Native batch requires Godot 4.6.3")
    def test_native_batch_with_existing_public_scenes(self):
        # Check the actual resolver closure without impersonating any owner slot.
        with TemporaryDirectory() as directory:
            project = Path(directory)
            manifest = {"slots": {}, "references": {}}
            groups = {}
            for key, size in (("barrel", [.704, 1.145, .704]), ("case", [.64, .406, .483])):
                rel = f"first_watch/kit/{key}.glb"
                path = "res://" + rel
                (project / rel).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(stage.ROOT / "src" / rel, project / rel)
                manifest["slots"][key] = {"mesh_path": path}
                groups[path] = [dict(id=key, instance_id=key, asset_tag="prop." + key, archive_key=key,
                                     mesh_path=path, collision="static_box", fallback_greybox=dict(size=size, label=key))]
            stage.check_batch(project, groups, manifest)


if __name__ == "__main__":
    unittest.main()
