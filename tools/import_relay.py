"""Prepare the verified relay as local Godot resources under ignored src/archive."""
import json
from pathlib import Path
import shutil
import sys

from world_bundle import inventory

root = Path(sys.argv[1])
receipt = json.loads(Path(__file__).with_name("v0_relay_receipt.json").read_text())
manifest = json.loads((root / "manifest.json").read_text())
target = Path("src/archive/v0")
target.mkdir(parents=True, exist_ok=True)

for material in receipt["materials"]:
    name = material["asset"]
    for source in material["maps"]:
        role = source["role"]
        path = root / source["file"]
        data = inventory(path)
        if data["sha256"] != source["sha256"] or data["size"] != (2048, 2048):
            raise ValueError(path)
        if role == "Diffuse":
            info = next(m for m in manifest["materials"] if m["asset"] == name)
            clamped = next(m["clamped_copy"] for m in info["maps"] if m["role"] == role)
            path = root / source["clamped_copy"]["file"]
            checked = inventory(path)
            if checked["sha256"] != clamped["sha256"] or checked["size"] != (2048, 2048):
                raise ValueError(path)
        output = target / (name + "_" + role + path.suffix)
        shutil.copyfile(path, output)
        # Supply settings before first import. BC5 for normal XY, BPTC for the rest.
        normal = role == "nor_gl"
        settings = f"""[remap]
importer="texture"
type="CompressedTexture2D"

[params]
compress/mode=2
compress/high_quality={"false" if normal else "true"}
compress/normal_map={1 if normal else 2}
mipmaps/generate=true
process/normal_map_invert_y=false
detect_3d/compress_to=0
"""
        Path(str(output) + ".import").write_text(settings)
    print("Prepared", name)

bench = receipt["bench"]
path = root / bench["asset"] / bench["glb"]
data = inventory(path)
if data["sha256"] != bench["sha256"] or data["mesh_triangles"] != 630:
    raise ValueError(path)
shutil.copyfile(path, target / bench["glb"])
print("Prepared", bench["glb"])
