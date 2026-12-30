"""Bake the First Watch cast from Quaternius' three free CC0 Standard kits.

Pass a folder with Universal Base Characters, Modular Character Outfits - Fantasy
and Universal Animation Library zips. Runtime needs only the two output rigs
and their shared maps. Requires Python 3.11+, numpy and ImageMagick.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import tempfile
import zipfile

import numpy as np
from workwear import outfit
from expressions import morphs

OUT = Path(__file__).resolve().parents[2] / "src/first_watch/actors"
PACKS = {
    "Universal Base Characters": "fdbf1804c90dfc1ea03e992bff7da2dfd1a79318e13270a660180f9308455f40",
    "Modular Character Outfits - Fantasy": "d7d1196601ddeadedfb7288f8e5624c35ad1a7287fc68de97c223b6e8ce2b926",
    "Universal Animation Library": "cc73fc4e495b82958207316596317a3f40b9fa38065bde1027937452da537724",
}
DTYPE = {5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}
SHAPE = {1:"SCALAR",2:"VEC2",3:"VEC3",4:"VEC4",16:"MAT4"}
MOTION = {"Idle_Loop":"rest", "Idle_Talking_Loop":"talk", "Walk_Loop":"walk",
          "Sitting_Idle_Loop":"sit", "Sitting_Talking_Loop":"seated_talk", "Fixing_Kneeling":"mend",
          "Interact":"pass", "PickUp_Table":"take", "Crouch_Idle_Loop":"low"}
ATTR = ["POSITION","NORMAL","TEXCOORD_0","JOINTS_0","WEIGHTS_0"]


class Source:
    def __init__(self, path):
        if path.suffix==".glb":
            raw = path.read_bytes()
            n = struct.unpack_from("<I",raw,12)[0]
            self.doc = json.loads(raw[20:20+n])
            self.blob = raw[28+n:]
        else:
            self.doc = json.loads(path.read_bytes())
            self.blob = (path.parent/self.doc['buffers'][0]['uri']).read_bytes()
        self.skin = self.doc['skins'][0]
        self.names = [self.doc["nodes"][j]["name"] for j in self.skin["joints"]]
        self.inverse = self.array(self.skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
        self.world = np.linalg.inv(self.inverse)

    def array(self, index):
        a = self.doc['accessors'][index]
        v = self.doc['bufferViews'][a['bufferView']]
        assert 'byteStride' not in v
        start = v.get('byteOffset',0)+a.get('byteOffset',0)
        width = next(k for k,t in SHAPE.items() if t==a['type'])
        data = np.frombuffer(self.blob,dtype=DTYPE[a['componentType']],count=a['count']*width,offset=start)
        if a.get('normalized'):
            data = data.astype('f4') / np.iinfo(data.dtype).max
        return data.reshape(-1,width)

    def surfaces(self):
        for node in self.doc['nodes']:
            if "mesh" in node:
                for prim in self.doc["meshes"][node['mesh']]['primitives']:
                    material = self.doc["materials"][prim["material"]]["name"]
                    yield node["name"], material, prim


class Carrier:
    """One bind pose and a single animation owner for every interchangeable layer."""
    def __init__(self, original: Source):
        self.original = original
        joints = original.skin["joints"]
        assert sorted(joints)==list(range(len(joints)))
        self.nodes = copy.deepcopy(original.doc['nodes'][:len(joints)])
        self.nodes.append(dict(name="Rig",children=[joints[0]]))
        self.root = len(self.nodes)-1
        self.bin = bytearray()
        self.doc = dict(asset=dict(generator="Lone Star / First Watch",version="2.0",
                             copyright="Quaternius, CC0 1.0"),scene=0,scenes=[dict(nodes=[self.root])],
                        nodes=self.nodes,animations=[],accessors=[],bufferViews=[],meshes=[])
        self.doc["skins"] = [dict(joints=joints,inverseBindMatrices=self.add(original.array(
            original.skin["inverseBindMatrices"]),5126))]

    def add(self, value, component, limits=False):
        accessor = dict(bufferView=len(self.doc['bufferViews']),componentType=component,
                        count=len(value),type=SHAPE[value.shape[1]])
        if limits:
            accessor.update(min=value.min(axis=0).tolist(),max=value.max(axis=0).tolist())
        raw = np.ascontiguousarray(value, dtype=DTYPE[component]).tobytes()
        self.doc["bufferViews"].append(dict(buffer=0,byteOffset=len(self.bin),byteLength=len(raw)))
        self.bin.extend(raw)
        self.bin.extend(b"\0"*(-len(self.bin)%4))
        self.doc["accessors"].append(accessor)
        return len(self.doc["accessors"])-1

    def surface(self, src, name, prim, crop=None):
        att = {k:src.array(prim['attributes'][k]) for k in ATTR}
        ix = src.array(prim['indices']).reshape(-1,3)
        if crop:
            ix = ix[crop(att["POSITION"])[ix].any(axis=1)]
        old, new = np.unique(ix.flatten(),return_inverse=True)
        att = {k:v[old] for k,v in att.items()}
        remap = np.array([self.original.names.index(n) for n in src.names])
        joint = att['JOINTS_0']
        weights = att['WEIGHTS_0']
        assert weights.sum(axis=1).min()>.9
        weights = weights/weights.sum(axis=1,keepdims=True)
        if src is not self.original:
            # Multiply by the actual rest transforms, including the shoulder and
            # finger axes. The older garment rig has a narrower clavicle.
            delta = self.original.world[remap] @ src.inverse
            if name.startswith("Hair"):
                # Head shapes differ slightly. Preserve full skull coverage.
                h = src.names.index("Head")
                dst = self.original.world[remap[h]][:3,3]
                start = src.world[h][:3,3]
                mix = dst[1]-start[1]
                hair = att["POSITION"] - start
                if mix < -.01:
                    # The second head is taller and its crown sits 12mm aft.
                    if name == "HairBeard":
                        hair = hair * [.93,.94,.95] + [0,.002,-.007]
                    else:
                        hair = hair * [1.013,1.019,1.026] + [0,.005,-.011]
                        hair[:,2] -= .006 * np.clip(-hair[:,2]*18,0,1) * np.clip((.15-hair[:,1])*19,0,1)
                elif mix > .01:
                    hair = hair * [1.035,1.005,1.02] + [0,-.001,.008]
                if name == "HairBuzzed":
                    hair = (hair - [0,.125,0]) * [1.019,1.02,1.036] + [0,.125,0]
                att["POSITION"] = hair + dst
            else:
                matrix = (delta[joint]*weights[:,:,None,None]).sum(axis=1)
                att['POSITION'] = (matrix[:,:3,:3] @ att['POSITION'][:,:,None]).squeeze(2)+matrix[:,:3,3]
                normal = (matrix[:,:3,:3] @ att['NORMAL'][:,:,None]).squeeze(2)
                att['NORMAL'] = normal/np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-5)
        if name.startswith("CoatFeet"):
            # The source export contains a separate set of detached shin studs.
            # Remove isolated studs and retain the boot, straps and knee covers.
            ix = new.reshape(-1,3)
            parent = np.arange(len(joint))
            _, labels = np.unique(np.round(att["POSITION"],4),axis=0,return_inverse=True)
            label = labels.ravel().copy()
            while True:
                before = label.copy()
                np.minimum.at(label,ix.ravel(),np.repeat(label[ix].min(1),3))
                np.minimum.at(parent,labels.ravel(),label)
                label = parent[labels.ravel()]
                if np.array_equal(before,label):
                    break
            new = ix[np.bincount(label[ix[:,0]])[label[ix[:,0]]]>150]
        att['JOINTS_0'] = remap[joint]
        att['WEIGHTS_0'] = weights
        self.store(name,att,new)

    def store(self, name, att, new):
        assert len(att["POSITION"])<65536
        attrs = {k:self.add(v,5121 if k=='JOINTS_0' else 5126,k=='POSITION') for k,v in att.items()}
        idx = self.add(new.reshape(-1,1),5123)
        self.nodes[self.root]['children'].append(len(self.nodes))
        self.nodes.append(dict(skin=0,name=name,mesh=len(self.doc['meshes'])))
        prim = dict(attributes=attrs,indices=idx)
        mesh = dict(name=name,primitives=[prim])
        shapes = morphs(self,name,att)
        if shapes:
            prim["targets"] = [dict(POSITION=self.add(delta,5126,True)) for delta in shapes.values()]
            mesh["weights"] = [0.]*len(shapes)
            mesh["extras"] = dict(targetNames=list(shapes))
        self.doc["meshes"].append(mesh)

    def animate(self, donor: Source):
        names = [n['name'] for n in self.nodes]
        for anim in donor.doc['animations']:
            if anim['name'] not in MOTION:
                continue
            samplers, channels, times = [], [], {}
            for channel in anim['channels']:
                dest = channel['target']
                name = donor.doc['nodes'][dest['node']]['name']
                # Preserve each actor's proportions. Only the pelvis carries animated translation.
                if dest['path']!='rotation' and (dest['path']!='translation' or name!='pelvis'):
                    continue
                node = names.index(name)
                sampler = anim['samplers'][channel['sampler']]
                data = donor.array(sampler['output'])
                if dest['path']=='translation':
                    rest = np.array(donor.doc['nodes'][dest['node']]['translation'])
                    home = np.array(self.nodes[node]['translation'])
                    data = (data-rest)*(home[2]/rest[2])+home
                elif np.max(abs(data-data[0]))<.00003 and np.max(abs(data[0]-np.array(
                        self.nodes[node].get('rotation',[0,0,0,1]))))<.0001:
                    continue
                time = donor.array(sampler['input'])
                key = time.tobytes()
                if key not in times:
                    times[key] = self.add(time,5126,True)
                channels.append(dict(sampler=len(samplers),target=dict(node=node,path=dest['path'])))
                samplers.append(dict(input=times[key],output=self.add(data,5126)))
            self.doc['animations'].append(dict(name=MOTION[anim['name']],channels=channels,samplers=samplers))

    def save(self, path):
        self.doc["buffers"] = [dict(byteLength=len(self.bin))]
        content = json.dumps(self.doc,separators=(',',':'),allow_nan=False).encode()
        content += b" "*(-len(content)%4)
        header = struct.pack('<4sIII4s',b'glTF',2,28+len(content)+len(self.bin),len(content),b'JSON')
        path.write_bytes(header+content+struct.pack('<I4s',len(self.bin),b'BIN\0')+self.bin)
        print(path.name,len(self.doc['meshes']),"surfaces",len(self.doc['animations']),"clips",path.stat().st_size)


def rig(kind, base, hair, clothes, donor):
    person = Source(base/f"Superhero_{kind}_FullBody.gltf")
    out = Carrier(person)
    male = kind=="Male"
    neck = 1.53 if male else 1.49
    for name, _mat, prim in person.surfaces():
        if name.startswith("Super"):
            out.surface(person,"Skin",prim,lambda p:(p[:,1]>neck) & (abs(p[:,0])<.09))
            cut = .602 if male else .54
            out.surface(person,"Hands",prim,lambda p:abs(p[:,0])>cut)
        else:
            out.surface(person,name,prim)
    for style in ["SimpleParted","Buzzed" if male else "BuzzedFemale","Long","Buns","Beard"]:
        parts = Source(hair/f"Hair_{style}.gltf")
        for _,_,prim in parts.surfaces():
            out.surface(parts,"Hair"+style.removesuffix("Female"),prim)
    for style,code in [("Ranger","Coat")]:
        parts = Source(clothes/f"{kind}_{style}.gltf")
        for asset,mat,prim in parts.surfaces():
            if "Regular" in mat or "Hood" in asset:
                continue
            name = asset.split('_',2)[2].replace('_','')
            if not name.startswith("Body") and name != "Arms":
                out.surface(parts,code+name,prim)
    outfit(out,male)
    out.animate(donor)
    out.save(OUT/(kind.lower()+".glb"))


def texture(path, name, size):
    subprocess.run(['convert',str(path),'-resize',f'{size}x{size}>','-strip','-quality','91',
                    str(OUT/(name+".webp"))],check=True)


def bake(folder, temp):
    for stem,digest in PACKS.items():
        path = folder/(stem+'[Standard].zip')
        if hashlib.sha256(path.read_bytes()).hexdigest()!=digest:
            raise ValueError(f'Unrecognized edition of {stem}')
        with zipfile.ZipFile(path) as src:
            for name in src.namelist():
                if any(s in name for s in ('/Base Characters/Godot','/Base Characters/Textures/',
                        '/Rigged to Head Bone/glTF','/Outfits/', '/Unreal-Godot/UAL1_Standard.glb')):
                    src.extract(name,temp)
    base = next(temp.glob("*/Base*/Godot*"))
    hair = next(temp.glob("*/Hair*/Rig*/gl*"))
    clothes = next(temp.glob("*/Legacy/Exports/gl*/Outfits"))
    cloth_maps = next(temp.glob("*/Exports/gl*/Outfits"))
    donor = Source(next(temp.rglob("UAL1_Standard.glb")))
    OUT.mkdir(exist_ok=True,parents=True)
    for kind in ("Male","Female"):
        rig(kind,base,hair,clothes,donor)
        skin = next((base.parent/"Textures").glob("T_Superhero_"+kind+"_Ligh*"))
        texture(skin,kind.lower(),1024)
        texture(base/("T_Superhero_"+kind+"_Normal.png"),kind.lower()+"_n",1024)
    for style,key in [("Ranger","coat")]:
        texture(cloth_maps/f"T_{style}_BaseColor.png",key,1024)
        texture(cloth_maps/f"T_{style}_Normal.png",key+"_n",1024)
    for i in [1,2]:
        texture(hair/f"T_Hair_{i}_BaseColor.png","hair"+str(i),512)
    texture(base/"T_Eye_Brown.png","eye",256)


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("packs",type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as td:
        bake(args.packs,Path(td))
