#!/usr/bin/env python3
"""Fetch the CC0 Poly Haven models Temple and the yard are built from. Usage: fetch_temple.py OUT_DIR [yard]"""
import json,sys,urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

MODELS=["modular_urban_apartments_facade","modular_factory_facade",
 "street_lamp_01","modular_electricity_poles","concrete_road_barrier","concrete_road_barrier_02","fire_hydrant","covered_car",
 "utility_box_01","painted_wooden_bench"]
YARD=["overhead_crane","barrel_03","old_tyre","hand_truck","small_lpg_tank","portable_generator"]
SIZE="1k"

def get(url):
    req=urllib.request.Request(url,headers={"User-Agent":"asset-tool/1.0"})
    return urllib.request.urlopen(req,timeout=60).read()

def fetch(name,out):
    doc=json.loads(get(f"https://api.polyhaven.com/files/{name}"))["gltf"][SIZE]["gltf"]
    root=(out/name).resolve(); root.mkdir(parents=True,exist_ok=True)
    (root/f"{name}.gltf").write_bytes(get(doc["url"]))
    size=0
    for rel,entry in doc["include"].items():
        path=(root/rel).resolve()
        if root not in path.parents: raise SystemExit(f"Unsafe path {rel}")
        path.parent.mkdir(parents=True,exist_ok=True)
        data=get(entry["url"]); size+=len(data); path.write_bytes(data)
    return name,size

if __name__=="__main__":
    out=Path(sys.argv[1])
    with ThreadPoolExecutor(6) as pool:
        for name,size in pool.map(lambda n:fetch(n,out),YARD if "yard" in sys.argv else MODELS): print(name,size//1024,"KB")
