"""Read the pinned facial rigs and matched clips in Blender 4.3, preserving bind axes.

blender -b --factory-startup --disable-autoexec --python-exit-code 2 \
    -P unpack.py -- CACHE INTERMEDIATE [foreman clips ...]
"""
from pathlib import Path
import sys
import bpy
import numpy as np


def matrix(m):
    # Orthogonalise tiny imported shear, never changing the sign of the three axes.
    x = np.asarray(m.to_3x3())
    u, _s, vh = np.linalg.svd(x)
    return u @ vh


def read(path, motion=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(path), use_anim=motion, use_image_search=False)
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    if not motion:
        rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    return rig


def joints(rig):
    bones = list(rig.data.bones)
    world = [rig.matrix_world @ b.matrix_local for b in bones]
    return dict(
        names=[b.name.removeprefix("Bip01 ") for b in bones],
        parent=[bones.index(b.parent) if b.parent else -1 for b in bones],
        bind=np.array([matrix(m) for m in world]),
        joints=np.array([m.translation for m in world]),
    )


def unpack_body(path, out):
    rig = read(path)
    data = joints(rig)
    mesh = next(o for o in bpy.data.objects if o.type == "MESH" and "hipoly" in o.name.lower())
    vertices = mesh.data.vertices
    groups = {g.index: data["names"].index(g.name.removeprefix("Bip01 ")) for g in mesh.vertex_groups
              if g.name.removeprefix("Bip01 ") in data["names"]}
    indices = np.zeros((len(vertices), 4), np.uint16)
    weights = np.zeros((len(vertices), 4), np.float32)
    orphans = []
    for i, v in enumerate(vertices):
        kept = sorted([(g.weight, groups[g.group]) for g in v.groups if g.group in groups], reverse=True)[:4]
        if not kept or kept[0][0] <= 0:
            orphans.append(i)
            continue
        for j, (weight, idx) in enumerate(kept):
            indices[i, j] = idx
            weights[i, j] = weight
    if orphans:
        # The wheelock FBX includes stray unweighted vertices. Copy the nearest
        # valid influence only for corners actually used by the rendered mesh.
        used = set(c.vertex_index for c in mesh.data.loops)
        points = np.array([mesh.matrix_world @ v.co for v in vertices])
        for i in orphans:
            if i not in used:
                weights[i, 0] = 1
                continue
            d = np.linalg.norm(points-points[i], axis=1)
            d[orphans] = np.inf
            j = int(np.argmin(d))
            print("Unweighted corner", i, "uses", j, "distance", d[j])
            assert d[j]<.055, (path, i)
            indices[i] = indices[j]
            weights[i] = weights[j]
    weights /= weights.sum(axis=1, keepdims=True)
    geom = mesh.data
    geom.calc_loop_triangles()
    triangles = list(geom.loop_triangles)
    materials = [m.name.split(".", 1)[0].lower().split("_", 1)[-1] for m in geom.materials]
    loops = [c for tri in triangles for c in tri.loops]
    corners = np.array([geom.loops[c].vertex_index for c in loops], np.int32)
    positions = np.asarray([mesh.matrix_world @ v.co for v in vertices], np.float32)
    coords = np.asarray([geom.uv_layers.active.data[c].uv for c in loops], np.float32)
    coords[:, 1] = 1 - coords[:, 1]
    normals = np.array([geom.corner_normals[c].vector for c in loops])
    normals = normals @ np.linalg.inv(np.array(mesh.matrix_world.to_3x3()))
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), .000001)
    assert np.linalg.det(np.array(mesh.matrix_world.to_3x3())) > 0, path
    print("MESH", path, materials, len(triangles), positions.min(axis=0), positions.max(axis=0))
    np.savez(out, **data, vertices=positions, normals=normals.astype(np.float32), indices=indices,
             weights=weights, corners=corners, uv=coords,
             materials=materials, material=np.array([t.material_index for t in triangles], np.int16))


def unpack_motion(path, out):
    rig = read(path, motion=True)
    scene = bpy.context.scene
    fps = scene.render.fps / scene.render.fps_base
    first, last = rig.animation_data.action.frame_range
    # Extended resting performances need no more than ten seconds for a loop.
    end = min(int(last), int(first + fps * 10))
    data = joints(rig)
    watch = [rig.pose.bones["Bip01 " + name] for name in data["names"]]
    # Store world orientations. Using local Euler angles would couple the result to FBX pre-rotations.
    spin, path3d = [], []
    for frame in range(int(first), end + 1):
        scene.frame_set(frame)
        world = rig.matrix_world
        pose = np.array([world @ bone.matrix for bone in watch])
        spin.append(pose[:, :3, :3])
        path3d.append(pose[:, :3, 3])
    spin = np.array(spin, np.float32)
    spin /= np.linalg.norm(spin, axis=-2, keepdims=True)
    path3d = np.array(path3d, np.float32)
    np.savez(out, **data, spin=spin, path=path3d, fps=fps)
    print("CLIP", path, len(spin), fps, path3d[0, 0], path3d[-1, 0])


def main(cache, intermediate, *selected):
    cache, dst = Path(cache).resolve(), Path(intermediate).resolve()
    for path in sorted(cache.glob("*/*.fbx")):
        out = dst / path.relative_to(cache).with_suffix(".npz")
        if selected and path.parent.name not in selected and path.stem not in selected:
            continue
        if not out.is_file():
            out.parent.mkdir(parents=True, exist_ok=True)
            (unpack_motion if path.parent.name == "clips" else unpack_body)(path, out)


if __name__ == "__main__":
    main(*sys.argv[sys.argv.index("--") + 1:])
