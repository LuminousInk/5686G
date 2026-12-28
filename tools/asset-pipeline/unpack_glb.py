"""Split a .glb into .gltf, .bin and separate images, so each texture gets its own import settings.

python3 tools/asset-pipeline/unpack_glb.py model.glb src/archive/characters/tyrant.gltf color_a,color_b,...
Names are given in image order. Geometry, bones, clips and pixels are copied unchanged.
"""
import json
from pathlib import Path
import struct
import sys


def unpack(source, target, names):
    raw = Path(source).read_bytes()
    size = struct.unpack_from("<I",raw,12)[0]
    sheet = json.loads(raw[20:20+size])
    data = raw[28+size:]
    target = Path(target)
    images = set()
    assert len(names)==len(sheet["images"])
    for name,image in zip(names,sheet["images"]):
        index = image.pop("bufferView")
        view = sheet["bufferViews"][index]
        images.add(index)
        start = view.get("byteOffset",0)
        file = target.with_name("%s_%s.png" % (target.stem,name))
        file.write_bytes(data[start:start+view["byteLength"]])
        image.pop("mimeType")
        image.update(uri=file.name,name=file.stem)
    out,views,moved = bytearray(),[],{}
    for index,view in enumerate(sheet["bufferViews"]):
        if index in images:
            continue
        start = view.get("byteOffset",0)
        out += b"\0"*(-len(out)%4)
        moved[index] = len(views)
        views.append(dict(view,byteOffset=len(out)))
        out += data[start:start+view["byteLength"]]
    for row in sheet["accessors"]:
        row["bufferView"] = moved[row["bufferView"]]
    blob = target.with_suffix(".bin")
    blob.write_bytes(out)
    sheet.update(bufferViews=views,buffers=[{"byteLength":len(out),"uri":blob.name}])
    target.write_text(json.dumps(sheet))


if __name__ == "__main__":
    unpack(sys.argv[1],sys.argv[2],sys.argv[3].split(","))
