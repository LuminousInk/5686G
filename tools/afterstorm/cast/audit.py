"""Independently sample each exported glTF and verify the stance section of every gait."""
import json
from pathlib import Path
import struct
import sys

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

SIZES = {"stalker":.934,"tyrant":1.96,"marauder":1.4,"longtooth":1.13,"skitter":.798,"dragoon":1.31}


def glb(path):
    raw = path.read_bytes()
    n = struct.unpack("<I",raw[12:16])[0]
    header = json.loads(raw[20:20+n])
    start = 20+n+8

    def attr(i):
        a = header["accessors"][i]
        view = header["bufferViews"][a["bufferView"]]
        first = start+view["byteOffset"]
        return np.frombuffer(raw[first:first+view["byteLength"]],"<f4").reshape(a["count"],-1)
    return header,attr


def evaluate(header,field,clip):
    animation = next(a for a in header["animations"] if a["name"]==clip)
    length = max(field(s["input"]).max() for s in animation["samplers"])
    times = np.linspace(0,length,121)
    data = {}
    for channel in animation["channels"]:
        sampler = animation["samplers"][channel["sampler"]]
        node = channel["target"]["node"]
        keys = field(sampler["input"]).ravel()
        values = field(sampler["output"])
        if channel["target"]["path"]=="rotation":
            rotations = Rotation.from_quat(values)
            if len(keys)>1:
                data[(node,"r")] = Slerp(keys,rotations)(times).as_matrix()
            else:
                data[(node,"r")] = np.tile(rotations.as_matrix(),(len(times),1,1))
        else:
            data[(node,"p")] = np.stack([np.interp(times,keys,x) for x in values.T],axis=1)
    positions = {}

    def visit(node,p,r):
        row = header["nodes"][node]
        local = data.get((node,"p"),np.tile(row["translation"],(len(times),1)))
        point = p+np.einsum("nij,nj->ni",r,local)
        rotation = r@data[node,"r"]
        positions[row["name"]] = point
        for child in row.get("children",[]):
            visit(child,point,rotation)

    visit(1,np.zeros((len(times),3)),np.tile(np.eye(3),(len(times),1,1)))
    return times,positions


def inspect(path,speed,scale):
    name = path.stem
    h,field = glb(path)
    positions = h["meshes"][0]["primitives"][0]["attributes"]
    weights = field(positions["WEIGHTS_0"])
    assert np.allclose(weights.sum(axis=1),1.,atol=.00001)
    t,points = evaluate(h,field,"run")
    insect = name in ("skitter","dragoon")
    phases = {"RF":.18,"LF":.03,"RH":.68,"LH":.54}
    if insect:
        phases = {"RF":.545,"LF":.045,"RH":.455,"LH":-.045,"RM":0.,"LM":.5}
    height = (.054 if insect else .079)*scale
    support = min(.45 if insect else .38,(.56 if insect else .68)/(t[-1]*speed/scale))
    for joint,phase in phases.items():
        data = points["Foot"+joint]
        step = (t/t[-1]-phase)%1
        hold = step<=support
        slip = np.ptp((t[-1]*step*speed+data[:,2])[hold])
        delta = np.abs(data[hold,1]-height).max()
        print(name,joint,"stance %.3f, slip %.2f mm, vertical error %.2f mm" % (support,slip*1000,delta*1000))
        assert slip<.01 and delta<.01 and np.ptp(data[:,1])>.08
    if name=="dragoon":
        t,points = evaluate(h,field,"draw")
        tip = points["Spur"][np.abs(t-.50).argmin()]
        print("Tip at release",tip.round(3))
        assert tip[1]>.8 and tip[2]>.8


if __name__=="__main__":
    catalog = json.loads(Path(sys.argv[2]).read_text())["enemies"]
    rates = {spec["id"]:spec["speed"] for spec in catalog}
    for name,scale in SIZES.items():
        ident = "deathclaw" if name=="longtooth" else name
        inspect(Path(sys.argv[1])/(name+".glb"),rates[ident],scale)
