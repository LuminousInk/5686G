"""Resize a skinned glTF in its own data, so no node or skeleton carries a scale.

python3 tools/asset-pipeline/resize_gltf.py model.gltf 0.83
"""
import json
from pathlib import Path
import struct
import sys


def resize(path, factor):
    path = Path(path)
    sheet = json.loads(path.read_text())
    blob = path.with_name(sheet["buffers"][0]["uri"])
    data = bytearray(blob.read_bytes())
    done = set()

    def scale(index, width, columns):
        if index in done:
            return
        done.add(index)
        row = sheet["accessors"][index]
        view = sheet["bufferViews"][row["bufferView"]]
        start = view.get("byteOffset",0)+row.get("byteOffset",0)
        step = view.get("byteStride",width*4)
        for i in range(row["count"]):
            for c in columns:
                at = start+i*step+c*4
                struct.pack_into("<f",data,at,struct.unpack_from("<f",data,at)[0]*factor)
        for edge in ("min","max"):
            if edge in row:
                row[edge] = [v*factor if c in columns else v for c,v in enumerate(row[edge])]

    for mesh in sheet["meshes"]:
        for part in mesh["primitives"]:
            scale(part["attributes"]["POSITION"],3,(0,1,2))
    for skin in sheet.get("skins",[]):
        scale(skin["inverseBindMatrices"],16,(12,13,14))
    for node in sheet["nodes"]:
        if "translation" in node:
            node["translation"] = [v*factor for v in node["translation"]]
    for clip in sheet.get("animations",[]):
        for channel in clip["channels"]:
            if channel["target"]["path"]=="translation":
                scale(clip["samplers"][channel["sampler"]]["output"],3,(0,1,2))
    blob.write_bytes(data)
    path.write_text(json.dumps(sheet))


if __name__ == "__main__":
    resize(sys.argv[1],float(sys.argv[2]))
