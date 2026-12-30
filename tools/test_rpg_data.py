"""Independent negative validation checks (lane-local, no engine)."""
import copy
import io
from pathlib import Path
from validate_rpg_data import load,validate,read_json
def exercise(schemas,data,save):
    validate(schemas,data,save)
    cases=[]
    def bad(name, edit):
        c=copy.deepcopy(data);s=copy.deepcopy(save);edit(c,s)
        try:validate(schemas,c,s)
        except (ValueError,TypeError):cases.append(name)
        else:raise AssertionError("accepted invalid case: "+name)
    bad("unknown field",lambda c,s:c["weapons"]["weapons"][0].update(unexpected=1))
    bad("missing field",lambda c,s:c["weapons"]["weapons"][0].pop("tier"))
    bad("combined catalog missing loot",lambda c,s:c["consumables_loot"].pop("loot_tables"))
    bad("combined catalog unknown field",lambda c,s:c["consumables_loot"].update(extra=[]))
    bad("negative value",lambda c,s:c["settlement_pieces"]["buildings"][0].update(max_hp=-1))
    bad("noninteger quantity",lambda c,s:s["player"]["inventory"][0].update(quantity=2.5))
    bad("duplicate weapon ID",lambda c,s:c["weapons"]["weapons"].append(copy.deepcopy(c["weapons"]["weapons"][0])))
    bad("unknown ammo reference",lambda c,s:c["weapons"]["weapons"][0].update(ammo_id="unknown"))
    bad("wrong ammo category",lambda c,s:c["weapons"]["weapons"][0].update(ammo_id="food"))
    bad("invalid loot weight",lambda c,s:c["consumables_loot"]["loot_tables"][0]["entries"][0].update(weight=49))
    bad("inverted loot quantity",lambda c,s:c["consumables_loot"]["loot_tables"][0]["entries"][0].update(min_quantity=5))
    bad("unknown enemy loot",lambda c,s:c["enemies"]["enemies"][0].update(loot_table_id="unknown"))
    bad("unknown wave enemy",lambda c,s:c["waves"]["waves"][0]["groups"][0].update(enemy_id="unknown"))
    bad("unknown wave job",lambda c,s:c["waves"]["waves"][0]["groups"][0].update(job="unknown"))
    bad("invalid wave title",lambda c,s:c["waves"]["waves"][0].update(title=17))
    bad("duplicate wave group",lambda c,s:c["waves"]["waves"][0]["groups"].append(copy.deepcopy(c["waves"]["waves"][0]["groups"][0])))
    bad("noncontiguous wave",lambda c,s:c["waves"]["waves"][0].update(number=len(c["waves"]["waves"])+1))
    bad("save invalid version",lambda c,s:s.update(schema_version=2))
    bad("save undefined weapon",lambda c,s:s["player"].update(equipped_weapon_id="unknown"))
    bad("save stack overflow",lambda c,s:s["player"]["inventory"][0].update(quantity=201))
    bad("save invalid progress",lambda c,s:s.update(wave_completed=len(c["waves"]["waves"])+1))
    bad("duplicate stack",lambda c,s:s["player"]["inventory"].append(copy.deepcopy(s["player"]["inventory"][0])))
    bad("obsolete inventory ID",lambda c,s:s["player"]["inventory"][0].update(item_id="salvage"))
    def place(s,ident,building="well",x=1,y=1,hp=100):
        s["buildings"].append({"instance_id":ident,"building_id":building,"grid_x":x,"grid_y":y,"rotation_quarters":0,"hp":hp})
    bad("save overlap",lambda c,s:(place(s,"well1"),place(s,"well2",x=2)))
    bad("save out-of-bounds footprint",lambda c,s:place(s,"well1",x=63))
    bad("save excess building health",lambda c,s:place(s,"well1",hp=101))
    valid=copy.deepcopy(save);place(valid,"well1");place(valid,"gen1","generator",x=4)
    validate(schemas,data,valid)
    class MemoryFile:
        def __init__(self,text):self.text=text
        def open(self,**kwargs):return io.StringIO(self.text)
        def __str__(self):return "<memory fixture>"
    for label,value in [("duplicate JSON keys",'{"x":1,"x":2}'),("NaN JSON",'{"x":NaN}')]:
        try:read_json(MemoryFile(value))
        except ValueError:cases.append(label)
        else:raise AssertionError("invalid JSON accepted: "+label)
    print(f"PASS 2 positive fixtures, {len(cases)} negative cases")
    print("negative cases: "+", ".join(cases))
def main():
    root=Path(__file__).resolve().parents[1]
    schemas,data=load(root)
    exercise(schemas,data,read_json(root/"tools/tests/rpg_data/save_state.example.json"))
if __name__=="__main__":main()
