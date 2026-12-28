#!/usr/bin/env python3
"""Fetch the CC0 Poly Haven models Temple and the yard are built from. Usage: fetch_temple.py OUT_DIR [yard|sets]"""
import json,sys,urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

MODELS=["modular_urban_apartments_facade","modular_factory_facade",
 "street_lamp_01","modular_electricity_poles","concrete_road_barrier","concrete_road_barrier_02","fire_hydrant","covered_car",
 "utility_box_01","painted_wooden_bench"]
YARD=["overhead_crane","barrel_03","old_tyre","hand_truck","small_lpg_tank","portable_generator"]
# Things people left lying about: content/story/sets.json says where.
SETS=["Lantern_01","vintage_suitcase","rubber_boots","metal_office_desk","SchoolChair_01","vintage_radio_transceiver","mantel_clock_01","wheelchair_01",
 "medical_box","vintage_crutches_01","old_bed_frame","metal_tool_chest","rusted_wheel_rim_01","metal_jerrycan","barrel_stove","wooden_stool_01","dartboard",
 "outdoor_table_chair_set_01","Television_01","boombox","rusted_spade_01","picke_dirty_01","sledgehammer_01","wooden_barrels_01","wooden_bucket_01","wooden_bowl_01",
 "flood_lights","standing_chalkboard_01","wooden_picnic_table","SchoolDesk_01","trashbag","horse_statue_01","tea_set_01","wooden_crate_02","modular_chainlink_fence",
 "garden_gnome","planter_box_01","plastic_monobloc_chair_01","street_rat"]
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
        for name,size in pool.map(lambda n:fetch(n,out),SETS if "sets" in sys.argv else YARD if "yard" in sys.argv else MODELS): print(name,size//1024,"KB")
