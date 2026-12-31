"""Standalone lane-local strict validation, no engine/repo dependencies."""
import json
import re
from pathlib import Path
from jsonschema import Draft202012Validator
PATHS={"weapons":"content/items/weapons.json","consumables_loot":"content/items/consumables_loot.json","settlement_pieces":"content/buildings/settlement_pieces.json","enemies":"content/enemies/enemies.json","waves":"content/enemies/roundhouse_waves.json"}
UPGRADES={"plots":"content/buildings/plots.json","perks":"content/perks/perks.json"}
def read_json(path):
    def unique(pairs):
        d={}
        for k,v in pairs:
            if k in d: raise ValueError(f"{path}: duplicate key {k}")
            d[k]=v
        return d
    def nonfinite(x):raise ValueError(f"{path}: non-finite number {x}")
    with path.open(encoding="utf-8") as f:return json.load(f,object_pairs_hook=unique,parse_constant=nonfinite)
def schema_validate(key,schema,doc):
    Draft202012Validator.check_schema(schema)
    errors=sorted(Draft202012Validator(schema).iter_errors(doc),key=lambda e:repr(list(e.absolute_path)))
    if errors:raise ValueError(f"{key}: "+ "; ".join(f"{list(e.absolute_path)} {e.message}" for e in errors))
def index(rows, key):
    result={}
    for row in rows:
        ident=row[key]
        if ident in result:raise ValueError(f"duplicate {key}: {ident}")
        result[ident]=row
    return result
def require(condition,message):
    if not condition:raise ValueError(message)

def plot_id(packed):
    """Read both bare v1 names and PlotRows' ID:growth:crew:condition."""
    fields = packed.split(":")
    if len(fields) == 1:
        return packed
    require(len(fields) == 4, "save plot fields")
    ident, growth, roster, condition = fields
    for n in (growth, condition):
        require(re.fullmatch(r"[+-]?[0-9]+", n) and 0 <= int(n) <= 100, "save plot percentage")
    crew = [name for name in roster.split("+") if name]
    require(len(crew) == len(set(crew)) <= 3 and all(name.isascii() and name.isidentifier() for name in crew),
            "save plot crew")
    return ident

def save_bonuses(runtime, data):
    """Upper bounds before power and damage. Even idle shelves retain stock."""
    progress = runtime.get("progress", {})
    level = min(26, 1 + progress.get("xp", 0) // 100)
    picked = progress.get("perks", [])
    require(progress.get("level", 1) == level and len(picked) <= level // 2, "save perk points")
    bonuses = {"capacity": 0, "max_hp": 0, "hull": 0}
    perks = index(data["perks"]["perks"], "id")
    for ident in picked:
        require(ident in perks and perks[ident]["level"] <= level, "save perk level")
        perk = perks[ident]
        if perk["effect"] in bonuses:
            bonuses[perk["effect"]] += perk["amount"]

    plan = data["plots"]
    buildings = index(plan["buildings"], "id")
    seen = set()
    for i, (clear, packed, tier, _) in enumerate(runtime.get("plots", [])):
        ident = plot_id(packed)
        if not ident:
            require(tier == 0, "save empty plot tier")
            continue
        require(ident in buildings and clear and 1 <= tier <= len(buildings[ident]["tiers"]), "save plot upgrade")
        building = buildings[ident]
        require(i < len(plan["plots"]) and plan["plots"][i]["size"] == building["size"], "save plot size")
        if building["size"] in ("major", "large"):
            require(ident not in seen, "duplicate save plot upgrade")
        faction = building["faction"]
        for previous in seen:
            other = buildings[previous]["faction"]
            require(plan["factions"][faction]["rival"] != other and plan["factions"][other]["rival"] != faction,
                    "incompatible save plots")
        seen.add(ident)
        bonus = building["tiers"][int(tier)-1]["bonus"]
        for effect in bonuses:
            bonuses[effect] += bonus.get(effect, 0)
    return bonuses

def validate(schemas, data, save=None):
    require(set(data)==set(PATHS)|set(UPGRADES),"catalog set mismatch")
    for key in PATHS:schema_validate(key,schemas[key],data[key])
    ws=index(data["weapons"]["weapons"],"id")
    it=index(data["consumables_loot"]["items"],"id")
    lt=index(data["consumables_loot"]["loot_tables"],"id")
    bs=index(data["settlement_pieces"]["buildings"],"id")
    es=index(data["enemies"]["enemies"],"id")
    vs=index(data["waves"]["waves"],"id")
    for w in ws.values():require(w["ammo_id"] in it and it[w["ammo_id"]]["category"]=="ammo","weapon ammo reference")
    require(set(it)=={'ammo', 'caps', 'wood_scrap', 'water', 'rubber', 'circuitry', 'metal_scrap', 'food'},"required starter items")
    for i in it.values():require((i["category"]=="consumable")== (i["restore_hp"]>0),"item restoration category")
    for t in lt.values():
        index(t["entries"],"item_id")
        require(sum(e["weight"]for e in t["entries"])==100,"loot weights must total 100")
        for e in t["entries"]:
            require(e["item_id"] in it,"loot item reference")
            require(e["min_quantity"]<=e["max_quantity"]<=it[e["item_id"]]["max_stack"],"loot quantity bound")
    for b in bs.values():
        require(not(b["power_used"] and b["power_produced"]),"building cannot produce and consume simultaneously")
        require((b["category"]=="defense")== (b["defense_rating"]>0),"building defense category")
        require(sum(b["cost"].values())>0,"building cost zero")
    for e in es.values():require(e["loot_table_id"] in lt,"enemy loot reference")
    require(sorted(v["number"]for v in vs.values())==list(range(1,len(vs)+1)),"wave numbering")
    for v in vs.values():
        # The same species may appear in distinct authored arrival groups.
        # Reject duplicate group identity, not legitimate distinct catalog rows.
        group_keys={(g["enemy_id"],g.get("lane"),g.get("delay",0),g.get("job","")) for g in v["groups"]}
        require(len(group_keys)==len(v["groups"]),"duplicate wave group")
        for grp in v["groups"]:require(grp["enemy_id"] in es,"wave enemy reference")
    if save is None:return
    schema_validate("save_state",schemas["save_state"],save)
    require(save["wave_completed"]<=len(vs),"save wave progress")
    require(save["player"]["equipped_weapon_id"]in ws,"save weapon reference")
    runtime = save["runtime"]
    bonuses = save_bonuses(runtime, data)
    if "convoy" not in runtime:
        level = runtime.get("progress", {}).get("level", 1)
        require(save["player"]["hp"] <= 100 + 3*(level-1) + bonuses["max_hp"], "save ordinary health")
        if "vehicle" in runtime:
            vehicle = runtime["vehicle"]
            plate = 80 if vehicle["mounts"]["chassis_armor"] else 0
            require(vehicle["hp"] <= 160 + plate + bonuses["hull"], "save ordinary hull")
    for k,v in index(save["player"]["inventory"],"item_id").items():
        extra = 0 if k in ("ammo","caps") else bonuses["capacity"]
        require(k in it and v["quantity"] <= it[k]["max_stack"] + extra, "save inventory item/stack")
    seen=set()
    for p in index(save["buildings"],"instance_id").values():
        require(p["building_id"]in bs,"save building reference")
        b=bs[p["building_id"]];require(p["hp"]<=b["max_hp"],"save building health")
        # Free-placed rows carry metres. Only grid rows from older saves use whole cells.
        if "grid_x" not in p:continue
        w,d=(b["grid_cells"][a]for a in ("width","depth"))
        if p["rotation_quarters"]%2:w,d=d,w
        cells={(p["grid_x"]+x,p["grid_y"]+y)for x in range(w)for y in range(d)}
        require(all(x<64 and y<64 for x,y in cells),"save grid bounds")
        require(not(cells&seen),"save building overlap")
        seen|=cells
def load(root):
    schemas={k:read_json(root/"tools/schemas"/(k+".v1.schema.json"))for k in [*PATHS,"save_state"]}
    data={k:read_json(root/v)for k,v in (PATHS|UPGRADES).items()}
    # The save enum must accept exactly the authored vehicle IDs in their
    # runtime slots, including the free starter mount. Reject unknown IDs.
    mounts=schemas["save_state"]["properties"]["runtime"]["properties"]["vehicle"]["properties"]["mounts"]
    slots=mounts["properties"]
    mods=read_json(root/"content/vehicles/vehicle_mods.json")["mods"]
    require(set(slots)==set(mounts["required"]),"save vehicle mount schema slots")
    require(all(mod["slot"] in slots and ident for ident,mod in mods.items()),"vehicle catalog mount slot")
    for slot,field in slots.items():
        expected={""}|{ident for ident,mod in mods.items() if mod["slot"]==slot}
        require(len(field["enum"])==len(expected) and set(field["enum"])==expected,"save vehicle mount enum differs from catalog: "+slot)
    return schemas,data
def main():
    import argparse
    parser=argparse.ArgumentParser()
    parser.add_argument("--root",type=Path,default=Path(__file__).resolve().parents[1])
    parser.add_argument("--save",type=Path)
    ns=parser.parse_args()
    schemas,data=load(ns.root)
    validate(schemas,data,read_json(ns.save)if ns.save else None)
    print("PASS strict RPG data and references"+(" + save"if ns.save else ""))
if __name__=="__main__":main()
