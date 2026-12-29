"""Small, synthetic opt-in geometry fixtures. No character data required."""
from io import BytesIO
from pathlib import Path
import sys
from types import SimpleNamespace
import unittest

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/characters/mutant_motion"))

from detail import FORMAT, encode, static_shapes
from detail_audit import native_detail, unpack
from surface_split import face_vectors, refine


def chart():
    # Two charts on a folded strip. Vertices 1 and 3, 2 and 5 are coincident.
    points = np.array([[0, 0, 0], [1, 0, 0], [0, 1, 0],
                       [1, 0, 0], [1, 1, 0], [0, 1, 0]], dtype=float)
    n = np.array([[0.0, 0.0, 1.0]] * 6)
    n[[1, 3]] = [0, -0.6, 0.8]
    n[[2, 5]] = [0, 0.6, 0.8]
    uv = np.array([[0, 0], [0.4, 0], [0, 0.4], [0.9, 0.1], [0.9, 0.9], [0.6, 0.8]])
    return {"POSITION": points, "NORMAL": n, "TANGENT": np.array([[1, 0, 0, 1]] * 3 + [[1, 0, 0, -1]] * 3),
            "TEXCOORD_0": uv, "TEXCOORD_1": 1.0 - uv, "WEIGHTS_0": np.full((6, 4), 0.25),
            "JOINTS_0": np.array([[0, 1, 2, 3], [0, 1, 2, 3], [4, 5, 6, 7],
                                  [0, 1, 2, 3], [0, 1, 2, 3], [4, 5, 6, 7]])}


class DetailTests(unittest.TestCase):
    def setUp(self):
        self.a = chart()
        self.f = np.arange(6).reshape(-1, 3)

    def split(self, level=1, cap=0.03, joints=8):
        return refine(self.a, self.f, joints, level, cap)

    def test_two_pass_anchor_prefix_and_winding(self):
        p, n, t, uv, aux, j, w, f = self.split(2)
        self.assertEqual(len(f), len(self.f) * 16)
        self.assertTrue(np.all(face_vectors(p, f)[:, 2] < 0))
        keys = ("POSITION", "NORMAL", "TANGENT", "TEXCOORD_0", "TEXCOORD_1", "JOINTS_0", "WEIGHTS_0")
        for actual, key in zip((p, n, t, uv, aux, j[:, :4], w[:, :4]), keys, strict=True):
            np.testing.assert_array_equal(actual[:6], self.a[key])
        np.testing.assert_allclose(w.sum(axis=1), 1)
        np.testing.assert_allclose(np.sum(n * t[:, :3], axis=1), 0, atol=1e-8)

    def test_coincident_geometry_keeps_split_charts(self):
        p, _, t, uv, aux, j, w, _ = self.split()
        indices = np.flatnonzero(np.all(p[:, :2] == 0.5, axis=1))
        self.assertEqual(len(indices), 2)
        i, k = indices
        np.testing.assert_array_equal(p[i], p[k])
        # In this fold the two endpoint normals have a dot product of 0.28.
        self.assertAlmostEqual(abs(p[i, 2]), 0.03 * (0.28 + 0.45) / 0.86)
        self.assertEqual(t[i, 3], -t[k, 3])
        self.assertFalse(np.array_equal(uv[i], uv[k]))
        np.testing.assert_allclose(aux, 1.0 - uv)
        np.testing.assert_array_equal(j[i], np.arange(8))
        np.testing.assert_allclose(w[indices], 0.125)
        self.assertTrue(np.all(np.delete(p[:, 2], indices) == 0.0))

    def test_zero_displacement_and_small_palette(self):
        self.a["JOINTS_0"][:] = 0
        p, _, _, _, _, j, w, _ = self.split(2, 0, 1)
        self.assertTrue(np.all(p[:, 2] == 0) and np.all(j == 0))
        np.testing.assert_array_equal(w[6:, 0], 1)

    def test_never_drop_a_ninth_weight(self):
        self.a["JOINTS_0"][0] = [8, 9, 10, 11]
        with self.assertRaisesRegex(ValueError, "eight"):
            self.split(2, joints=12)

    def test_split_weight_seam_rejected(self):
        self.a["JOINTS_0"][3, 1] = 5
        with self.assertRaisesRegex(ValueError, "Coincident"):
            self.split()

    def test_invalid_and_degenerate_inputs(self):
        for key, value in [("NORMAL", np.nan), ("TEXCOORD_1", np.inf), ("WEIGHTS_0", 0.9),
                           ("JOINTS_0", 8), ("TANGENT", 9)]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.a = chart()
                self.a[key][0, 0] = value
                self.split()
        self.a = chart()
        for invalid in [-1, 6, 0]:
            with self.subTest(index=invalid), self.assertRaises(ValueError):
                self.f[0, 2] = invalid
                self.split()

    def test_missing_layer_and_budget(self):
        for level, bound in [(4, 0), (-1, 0), (1, float("nan")), (1, -1)]:
            with self.subTest(level=level, bound=bound), self.assertRaises(ValueError):
                self.split(level, bound)
        del self.a["TEXCOORD_1"]
        with self.assertRaises(ValueError):
            self.split()

    def test_morphs_must_stay_at_zero(self):
        model = SimpleNamespace(gltf={"meshes": [{"weights": [0]}]}, nodes=[], clips={})
        static_shapes(model)
        model.nodes.append({"weights": [1]})
        with self.assertRaisesRegex(ValueError, "rest morphs"):
            static_shapes(model)
        model.nodes.clear()
        model.clips["a"] = {"samplers": [{"output": 0}],
                            "channels": [{"sampler": 0, "target": {"path": "weights"}}]}
        model.values = lambda _: np.array([[0], [0.1]])
        with self.assertRaisesRegex(ValueError, "Animated morphs"):
            static_shapes(model)

    def test_native_display_requires_matching_plan_and_all_influences(self):
        primitive = {"attributes": {k: k for k in self.a}, "indices": "faces"}
        model = SimpleNamespace(gltf={"meshes": [{}]}, nodes=[], clips={}, digest="fixture",
                                joints=list(range(8)), primitives=[primitive])
        model.values = lambda key: self.f.reshape(-1, 1) if key == "faces" else self.a[key]
        blob, meta = encode(model, primitive, 1, 0.03)
        p, n, t, uv, _, j, w, f = unpack(blob, meta)
        packet = {"format": FORMAT, "source": model.digest, "surfaces": [meta]}

        def stream():
            data = BytesIO()
            data.write(b"MLW2")
            data.write((1).to_bytes(4, "little"))
            for field in (p, uv, j, w, f, n, t):
                data.write(field.nbytes.to_bytes(4, "little"))
                data.write(field.tobytes())
            data.seek(0)
            return data

        mesh, faces = native_detail(stream(), model, packet)
        np.testing.assert_array_equal(mesh.weights, w)
        np.testing.assert_array_equal(faces, f[:, [0, 2, 1]])
        with self.assertRaisesRegex(ValueError, "format or source"):
            native_detail(stream(), model, dict(packet, source="changed"))
        w = w.copy()
        w[:, 7] = 0.0
        with self.assertRaisesRegex(ValueError, "skinning"):
            native_detail(stream(), model, packet)
        meta["limit"] = 0.0
        with self.assertRaisesRegex(ValueError, "packet differs"):
            native_detail(stream(), model, packet)


if __name__ == "__main__":
    unittest.main()
