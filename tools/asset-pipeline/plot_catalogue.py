#!/usr/bin/env python3
"""Write docs/BUILDING_CATALOGUE.md from content/buildings/plots.json."""
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]
doc=json.loads((ROOT/"content/buildings/plots.json").read_text())
F,B=doc["factions"],doc["buildings"]
LAB={"damage":"weapon damage +%d","reload":"reload quicker (%d)","capacity":"carry %d more of each resource","turret":"turret damage +%d","turret_range":"turret range +%d m","discount":"prices better by %d caps","resist":"%d less damage per hit","max_hp":"max HP +%d","vehicle_damage":"truck gun damage +%d","hull":"truck hull +%d","healing":"food heals +%d","ap":"shots cost %d less AP"}
def eff(t):
    o=[LAB[k]%v for k,v in t["bonus"].items()]
    if t["yields"]: o.append("each raid held: "+", ".join(f"+{v} {k.replace('_scrap','')}" for k,v in t["yields"].items()))
    if t["guards"]: q=t["guards"]; o.append(f"{q['count']} {q['title'].lower()}{'s' if q['count']>1 else ''} ({q['damage']} damage, {q['range']} m)"+(f", {q['wage']} caps a raid" if q["wage"] else ""))
    if t["heal"]: o.append(f"restores {t['heal']} HP after a raid")
    if t["mend"]: o.append(f"repairs {t['mend']}% of wall damage after a raid")
    return "; ".join(o)
m=["# Building catalogue: Brazos Boneyard plots","","Six large plots around the turntable and three small ones on the lines. Clear one, choose what it is for, and the crew raises it. It upgrades itself after a raid when the materials are there, or at once by hand. Large buildings are one per yard. A building cannot stand while its faction's rival has one standing. Pulling a building down returns half of what went into it.","","All numbers live in `content/buildings/plots.json`; this page is generated from it by `tools/asset-pipeline/plot_catalogue.py`.","","## For Astra: how to deliver art","","The shapes in the game now are stand-ins. Drop a file in and it replaces the stand-in with no code change:","","| What | File | Notes |","|---|---|---|","| Building, one per tier | `src/archive/plots/<building_id>_<tier>.glb` | Origin at plot centre on the ground, front faces +Z, metres, inside 11 x 9 m and 10 m high (small plots 4 x 4 m). Name collision meshes `-colonly`; without them the stand-in's boxes are used. |","| Flag | `src/archive/plots/flags/<faction_id>.png` | 3:2, at least 768 x 512. Flown on every building and shown in the build menu. |","| Guard | `src/archive/plots/guards/<faction_id>.glb` | Clips named `idle` and `attack`. |","","Phone budget per tier-3 building: about 25k triangles, two materials, 2K textures. Tier 2 keeps tier 1 recognisable and tier 3 keeps both. Mood: stacked containers, outside stairs, patched signs and working clutter, as in the two reference pictures. Do not trace those pictures; they belong to their artists.","","## Flags",""]
m+=["| Faction | Rival | Flag |","|---|---|---|"]+[f"| {f['name']} (`{i}`) | {F[f['rival']]['name'] if f['rival'] in F else ('Wattz (no buildings yet)' if f['rival'] else 'none')} | {f['flag_brief']} |" for i,f in F.items()]
for i,f in F.items():
    m+=["",f"## {f['name']}"]
    for q in B:
        if q["faction"]!=i: continue
        m+=["",f"### {q['name']} (`{q['id']}`)","",q["text"]+" "+q["look"],"","| Tier | Cost | Does | Looks like |","|---|---|---|---|"]
        for n,t in enumerate(q["tiers"],1):
            m.append(f"| {n}. {t['name']} | "+", ".join(f"{v} {k.replace('_scrap','')}" for k,v in t["cost"].items())+f" | {eff(t)} | {t['look']} |")
m+=["","## Left open","","Wattz Consumer Electronics is the only one of the seven world-bible factions without buildings here, because the request did not list any. Ordo Machina's rival rule already names it."]
(ROOT/"docs/BUILDING_CATALOGUE.md").write_text("\n".join(m)+"\n")
