"""Read the archive's self-contained GLBs and evaluate native skinned vertex bounds."""
import json
from pathlib import Path
import struct

import numpy as np
from scipy.spatial.transform import Rotation


def read(path):
    payload = Path(path).read_bytes()
    magic, version, size, count, kind = struct.unpack_from('<4sIII4s', payload)
    if (magic, version, size, kind) != (b'glTF', 2, len(payload), b'JSON'):
        raise ValueError(f'Invalid GLB at {path}')
    descriptor = json.loads(payload[20:20+count])
    n, kind = struct.unpack_from('<I4s', payload, 20 + count)
    if kind != b'BIN\0' or n != len(payload) - 28 - count:
        raise ValueError('Expected an embedded binary chunk')
    return descriptor, bytearray(payload[28+count:])


def write(path, doc, blob):
    # The binary portion keeps its original bufferView layout and alignment.
    header = json.dumps(doc, separators=(',', ':')).encode()
    header += b' ' * (-len(header) % 4)
    size = len(blob) + len(header) + 28
    with Path(path).open('wb') as out:
        out.write(struct.pack('<4sIII4s', b'glTF', 2, size, len(header), b'JSON'))
        out.write(header)
        out.write(struct.pack('<I4s', len(blob), b'BIN\0'))
        out.write(blob)


def array(doc, blob, idx):
    acc = doc['accessors'][idx]
    view = doc['bufferViews'][acc['bufferView']]
    start = view.get('byteOffset', 0) + acc.get('byteOffset', 0)
    cols = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[acc['type']]
    dtype = {5120: 'i1', 5121: 'u1', 5122: '<i2', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[acc['componentType']]
    item = np.dtype(dtype).itemsize
    return np.ndarray((acc['count'], cols), dtype, blob, start, (view.get('byteStride', item*cols), item))


def hierarchy(doc):
    world = {}

    def visit(i, parent):
        node = doc['nodes'][i]
        if 'matrix' in node:
            matrix = np.asarray(node['matrix']).reshape(4, 4).T
        else:
            matrix = np.eye(4)
            rot = Rotation.from_quat(node.get('rotation', [0, 0, 0, 1]))
            matrix[:3, :3] = rot.as_matrix() @ np.diag(node.get('scale', [1, 1, 1]))
            matrix[:3, 3] = node.get('translation', [0, 0, 0])
        world[i] = parent @ matrix
        for child in node.get('children', []):
            visit(child, world[i])

    for root in doc['scenes'][doc.get('scene', 0)]['nodes']:
        visit(root, np.eye(4))
    return world


def bind(doc, blob, skin):
    return array(doc, blob, skin['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)


def points(doc, blob):
    world = hierarchy(doc)
    for i, base in world.items():
        node = doc['nodes'][i]
        if 'mesh' not in node:
            continue
        for prim in doc['meshes'][node['mesh']]['primitives']:
            attr = prim['attributes']
            xyz = array(doc, blob, attr['POSITION'])
            vertices = np.column_stack((xyz, np.ones(len(xyz))))
            if 'skin' not in node:
                placed = vertices @ base.T
            else:
                skin = doc['skins'][node['skin']]
                inv = bind(doc, blob, skin)
                matrices = np.array([world[j] @ m for j, m in zip(skin['joints'], inv)])
                placed = np.zeros_like(vertices)
                for key in ('0', '1'):
                    if 'JOINTS_'+key not in attr:
                        break
                    joints = array(doc, blob, attr['JOINTS_'+key])
                    weights = array(doc, blob, attr['WEIGHTS_'+key])
                    for k in range(4):
                        sel = np.where(weights[:, k] > 0)[0]
                        pose = matrices[joints[sel, k]]
                        placed[sel] += np.einsum('nij,nj->ni', pose, vertices[sel]) * weights[sel, k, None]
                placed /= np.maximum(placed[:, 3, None], 1e-8)
            yield i, placed[:, :3]


def extent(doc, blob):
    low = np.full(3, np.inf)
    high = -low
    for node, xyz in points(doc, blob):
        low = np.minimum(low, xyz.min(0))
        high = np.maximum(high, xyz.max(0))
    if not np.isfinite(low + high).all() or np.max(high - low) <= 0:
        raise ValueError('Invalid mesh bounds')
    return np.concatenate((low, high-low)).tolist()
