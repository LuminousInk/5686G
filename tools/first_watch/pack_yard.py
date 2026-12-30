"""Convert an unmodified CC0 Zombie Apocalypse glTF selection to ship-ready GLBs."""
from pathlib import Path
import base64
import hashlib
import json
import struct
import sys

FOLDER = Path(__file__).resolve().parents[2] / "src/first_watch/kit"
FILES = {
    "Vehicle_Truck_Armored":"hauler", "Vehicle_Pickup_Armored":"pickup",
    "Vehicle_Sports_Armored":"outrider", "Chest":"case", "Pallet":"skid",
    "Pallet_Broken":"splinters", "Barrel":"barrel", "Wheel":"wheel",
    "Wheels_Stack":"tires", "Rifle":"longarm", "Pistol":"pistol", "SMG":"smg",
    "Shotgun":"shotgun", "Knife":"blade",
}


def pack(path, out):
    doc = json.loads(path.read_text())
    binary, = doc["buffers"]
    data = base64.b64decode(binary.pop("uri").split(",",1)[1])
    assert len(data)==binary["byteLength"]
    # Keep original sub-mesh and wheel identities so the service state can
    # restore the wheel that is actually missing.
    for mat in doc["materials"]:
        pbr = mat["pbrMetallicRoughness"]
        if mat["name"]=="Atlas":
            pbr["roughnessFactor"] = .71
        elif mat["name"] in {"Headlights","BrakeLight"}:
            pbr.update(metallicFactor=.22,roughnessFactor=.3,
                       baseColorFactor=[.76,.53,.28,1] if mat["name"]=="Headlights" else [.5,.015,.008,1])
    doc['asset']['copyright']="Quaternius / CC0 1.0"
    data += b'\0'*(-len(data)%4)
    js = json.dumps(doc,separators=(',',':')).encode()
    js += b" "*(-len(js)%4)
    header = struct.pack('<4sIII4s',b'glTF',2,28+len(js)+len(data),len(js),b'JSON')
    out.write_bytes(header+js+struct.pack('<I4s',len(data),b'BIN\0')+data)


if __name__=="__main__":
    FOLDER.mkdir(parents=True,exist_ok=True)
    for name, label in FILES.items():
        src = Path(sys.argv[1])/(name+".gltf")
        print(hashlib.sha256(src.read_bytes()).hexdigest(),src.name)
        pack(src,FOLDER/(label+".glb"))
