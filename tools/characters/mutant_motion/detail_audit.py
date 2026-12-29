"""Compare an eight-slot native wardrobe stream to a fresh point-normal build."""
import numpy as np

from audit import u32, vector_data
from detail import FORMAT, encode, static_shapes
from source import Mesh, require


def unpack(raw, meta):
    offset = 0
    arrays = []
    for dtype, width in [("<f4", 3), ("<f4", 3), ("<f4", 4), ("<f4", 2),
                         ("<f4", 2), ("<i4", 8), ("<f4", 8), ("<i4", 3)]:
        length = meta["indices"] if len(arrays) == 7 else meta["count"] * width
        arrays.append(np.frombuffer(raw, dtype, length, offset).reshape(-1, width))
        offset += length * 4
    require(offset == len(raw), "Unexpected payload size")
    return arrays


def native_detail(stream, model, settings):
    require(settings.get("format") == FORMAT and settings.get("source") == model.digest,
            "Wrong display format or source")
    static_shapes(model)
    require(stream.read(4) == b"MLW2" and u32(stream) == len(model.primitives) == len(settings["surfaces"]),
            "Unexpected native detail header")
    faces, parts = [], []
    offset = 0
    for source, row in zip(model.primitives, settings["surfaces"], strict=True):
        raw, meta = encode(model, source, row["level"], row["limit"])
        require(meta == row, "Display packet differs from the source and plan")
        p, n, t, uv, _, j, w, indices = unpack(raw, row)
        buffers = [vector_data(stream, len(p), width, dtype)
                   for dtype, width in [("<f4", 3), ("<f4", 2), ("<i4", 8), ("<f4", 8)]]
        triangles = vector_data(stream, len(indices), 3, "<i4")
        normals = vector_data(stream, len(p), 3, "<f4")
        tangents = vector_data(stream, len(p), 4, "<f4")
        require(np.array_equal(indices, triangles) and np.array_equal(buffers[0], p)
                and np.array_equal(buffers[1], uv), "Detail topology, positions or UVs changed")
        require(np.array_equal(buffers[2], j) and np.max(np.abs(buffers[3] - w)) < 2e-5,
                "Detail skinning data changed")
        require(np.max(np.abs(normals - n)) < 0.0004 and np.max(np.abs(tangents - t)) < 0.0004
                and np.array_equal(tangents[:, 3], t[:, 3]), "Tangent frame changed")
        faces.append(triangles[:, [0, 2, 1]] + offset)
        offset += len(p)
        parts.append(buffers)
    return Mesh(*(np.concatenate(rows) for rows in zip(*parts, strict=True))), np.vstack(faces)
