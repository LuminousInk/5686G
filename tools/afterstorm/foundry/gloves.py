"""Retain the skinned shells from prepare_handcraft.py. All poses are procedural."""
from pathlib import Path
import argparse
import json
import struct
import shutil


def bake(src, out):
    f = (src / 'handcraft_preview.glb').read_bytes()
    magic, version, size, length, chunk = struct.unpack_from('<4s4I', f)
    if (magic, version, size, chunk) != (b'glTF', 2, len(f), 0x4E4F534A):
        raise ValueError('Bad GLB')
    model = json.loads(f[20:20 + length])
    payload = memoryview(f)[28 + length:]
    model.pop('animations', None)
    accessors = model.pop('accessors')
    views = model.pop('bufferViews')
    data = bytearray()
    model['accessors'], model['bufferViews'] = [], []
    view_ids, accessor_ids = {}, {}

    def add(ix):
        if ix not in accessor_ids:
            ref = accessors[ix].copy()
            key = ref['bufferView']
            if key not in view_ids:
                source = views[key].copy()
                offset = source.get('byteOffset', 0)
                source['byteOffset'] = len(data)
                data.extend(payload[offset:offset+source['byteLength']])
                data.extend(b'\0' * ((-len(data)) % 4))
                view_ids[key] = len(model['bufferViews'])
                model['bufferViews'].append(source)
            ref['bufferView'] = view_ids[key]
            accessor_ids[ix] = len(model['accessors'])
            model['accessors'].append(ref)
        return accessor_ids[ix]

    for skin in model['skins']:
        skin['inverseBindMatrices'] = add(skin['inverseBindMatrices'])
    for mesh in model['meshes']:
        for part in mesh['primitives']:
            part['attributes'] = {k: add(v) for k, v in part['attributes'].items()}
            part['indices'] = add(part['indices'])
    model['buffers'] = [{'byteLength': len(data)}]
    text = json.dumps(model, separators=(',', ':')).encode()
    text += b' ' * ((-len(text)) % 4)
    out.mkdir(exist_ok=True, parents=True)
    header = struct.pack('<4s4I', magic, 2, 28 + len(text) + len(data), len(text), chunk)
    (out / 'gloves.glb').write_bytes(header + text + struct.pack('<I4s', len(data), b'BIN\0') + data)
    for name in ['Handcraft-LICENSE.txt', 'Handcraft-NOTICE.txt']:
        shutil.copyfile(src/name, out/name)
    print('Skinned Handcraft model', len(f), '->', (out / 'gloves.glb').stat().st_size)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('src', type=Path)
    p.add_argument('out', type=Path)
    args = p.parse_args()
    bake(args.src, args.out)
