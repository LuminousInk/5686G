"""Metric face shapes in the source's unskinned head space.

The shipped heads have continuous lips, eyelids, a separate eye surface and
no expression controls. Each field only moves the tagged vertices. Never
rescale the head or alter weight and rig indices during a blend.
"""
import numpy as np


def ease(a, b, t):
    x = np.clip((t-a)/(b-a), 0, 1)
    return x*x*(3-2*x)


def morphs(carrier, part, attributes):
    if part not in ["Skin", "Eyebrows", "Eyes", "HairBeard"]:
        return {}
    source = carrier.original
    center = source.world[source.names.index("Head")][:3,3]
    male = center[1] > 1.57
    p = (attributes["POSITION"] - center)*1000
    x,y,z = p.T
    width = abs(x)
    s = np.sign(x)
    result = {}
    if part in ["Skin", "Eyes"]:
        closed = np.zeros_like(p)
        line = (97.0 if male else 104.0) + .105*(width-33.0)
        height = y-line
        lid = ease(20,10,abs(height))*ease(21,13,abs(width-33))*ease(56,77,z)
        if part == "Eyes":
            closed[:,1] = -height*.72
            closed[:,2] = -6
        else:
            closed[:,1] = -(height+.92)*lid*.978
            closed[:,2] = 2.9*lid
        result["Close"] = closed
    if part in ["Skin", "HairBeard"]:
        jaw = np.zeros_like(p)
        lower = y - (23.7 if male else 33.25)
        fall = ease(66,21,width)*ease(-22,78,z)*ease(5,-1.1,lower)
        mouth = ease(12,26,width)*ease(44,29,width)*ease(23,9,abs(lower))*ease(65,86,z)
        jaw[:,1] = -10.2*fall
        jaw[:,2] = -3.2*fall
        jaw[:,0] = -s*1.52*mouth
        result["Jaw"] = jaw
        smile = np.zeros_like(p)
        smile[:,1] = 3.57*mouth
        smile[:,0] = s*1.56*mouth
        result["Soft"] = smile
        vowel = np.zeros_like(p)
        weight = ease(29,19,width)*ease(22,11,abs(lower))*ease(59,92,z)
        vowel[:,0] = -s*2.64*mouth
        vowel[:,2] = 2.9*weight
        result["Round"] = vowel
    if part in ["Eyebrows", "Skin"]:
        brow = np.zeros_like(p)
        brow[:,1] = 5.0*ease(55,7,width)+.8
        brow[:,0] = s*ease(53,3,width)
        if part=="Skin":
            brow *= (ease(17,6,abs(y-(118 if male else 127))) * ease(56,89,z))[:,None]
        result["Concern"] = brow
    return {key: value*.001 for key, value in result.items()}
