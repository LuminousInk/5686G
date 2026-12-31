"""Test the published role receipts without fetching or generating owner models."""
import csv
import json
import struct
import unittest

from build import HERE, check_districts
from catalog import map_layout, shared_maps


class DistrictRoles(unittest.TestCase):
    def setUp(self):
        self.sites = json.loads((HERE / "districts.json").read_text())
        self.models, self.signs = {}, {}
        with (HERE / "sources_shared.csv").open(newline="") as source:
            for row in csv.DictReader(source):
                key = row["selection"]
                record = dict(ls_tag=row["tag"], sha256=row["asset_sha256"])
                if key.startswith("poster_"):
                    self.signs[key.removeprefix("poster_")] = dict(record, areas=row["sector"].split())
                else:
                    self.models[key] = dict(record, source_sha256=row["source_sha256"], images={})

    def check(self):
        check_districts(self.sites, self.models, self.signs)

    def test_reviewed_roles(self):
        self.assertEqual((len(self.models), len(self.signs)), (100, 7))
        self.assertEqual({k: len(v) for k, v in self.sites.items()}, {"dealey": 67, "stockyards": 47})
        self.check()
        for key, site, role in (("last_coach_radio", "dealey", "radio"), ("union_supper", "dealey", "beans"),
                                ("waybill_phone", "stockyards", "rotary")):
            zone = json.loads((HERE.parents[2] / "content/zones" / (site + ".json")).read_text())
            matches = [item["ls_tag"] for item in zone["objects"] if item["instance_id"] == site + "_" + key]
            self.assertEqual(matches, [self.models[role]["ls_tag"]])
            self.assertEqual(self.sites[site].count(role), 1)

    def test_reassigned_or_duplicate_role(self):
        roles = self.sites["stockyards"]
        roles[roles.index("rotary")] = "radio"
        with self.assertRaisesRegex(ValueError, "roles for stockyards"):
            self.check()
        roles[roles.index("radio")] = "rotary"
        roles.append("rotary")
        with self.assertRaisesRegex(ValueError, "roles for stockyards"):
            self.check()

    def test_older_receipt_is_not_shared(self):
        with (HERE / "sources.csv").open(newline="") as source:
            previous = next(r for r in csv.DictReader(source)
                            if r["selection"] in self.models and
                            r["asset_sha256"] != self.models[r["selection"]]["sha256"])
        row = self.models[previous["selection"]]
        row["sha256"] = previous["asset_sha256"]
        with self.assertRaisesRegex(ValueError, "Unreviewed shared-map"):
            self.check()
        del row["images"]
        with self.assertRaisesRegex(ValueError, "Mixed embedded/shared"):
            map_layout(self.models)
        self.assertEqual(map_layout({"one": row}), "embedded")

    def test_moved_sign(self):
        self.signs["supper"]["areas"] = ["stockyards"]
        with self.assertRaisesRegex(ValueError, "Changed Metroplex sign"):
            self.check()

    def test_shared_image_table(self):
        # Only exercise the JSON chunk reader. No mesh, image or source file is written.
        sha = "c" * 64
        name = sha + ".png"
        uri = {"uri": "maps/" + name}
        chunk = json.dumps({"images": [uri, uri]}).encode()
        header = struct.pack("<4sIII4s", b"glTF", 2, len(chunk) + 20, len(chunk), b"JSON")
        shared_maps(header + chunk, {name: sha})
        for images in ({}, {name: "d" * 64}, {name: sha, sha + ".jpg": sha}):
            with self.assertRaises(ValueError):
                shared_maps(header + chunk, images)
        embedded = (HERE.parents[2] / "src/first_watch/kit/barrel.glb").read_bytes()
        with self.assertRaisesRegex(ValueError, "bindings differ"):
            shared_maps(embedded, {})


if __name__ == "__main__":
    unittest.main()
