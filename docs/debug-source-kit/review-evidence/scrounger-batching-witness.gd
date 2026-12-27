extends SceneTree

func _initialize() -> void:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://consumables_loot.json"))
	var perks: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://perks.json"))
	var recipes: Dictionary={}
	for p in data.pickups:
		recipes[p.id]=p.yields
	var a: Dictionary=run_case(data.items,perks.perks,recipes,false,false)
	var b: Dictionary=run_case(data.items,perks.perks,recipes,false,true)
	var c: Dictionary=run_case(data.items,perks.perks,recipes,true,false)
	var d: Dictionary=run_case(data.items,perks.perks,recipes,true,true)
	var ok: bool = a.get("metal_scrap")==43 and b.get("metal_scrap")==43 and c.get("metal_scrap")==48 and d.get("metal_scrap")==53
	for id in InventoryState.RESOURCES:
		if id!="metal_scrap":
			ok=ok and a.get(id)==b.get(id) and b.get(id)==c.get(id) and c.get(id)==d.get(id)
	var result := {"scope":"Native core InventoryState.scrap and ProgressionState.bonus using exact authored data; not full Field Pad input/collection/save test.","status":"OBSERVED_BATCH_DEPENDENCE" if ok else "Unexpected","no_perk_grouped":a,"no_perk_separate":b,"scrounger_grouped":c,"scrounger_separate":d,"source_rule":"FieldPad scrap_junk passes ProgressionState.bonus once per scrap call."}
	print(JSON.stringify(result))
	quit(0 if ok else 1)

func run_case(items:Array, perks:Array, recipes:Dictionary, scrounger:bool, separated:bool)->Dictionary:
	var bag := InventoryState.new()
	if not bag.setup(items,{}):
		return {}
	var progress := ProgressionState.new()
	progress.setup(perks)
	if scrounger:
		progress.gain(100)
		if not progress.pick("scrounger"):
			return {}
	if separated:
		if not bag.scrap([recipes.toolbox],progress.bonus("metal")) or not bag.scrap([recipes.supply_crate],progress.bonus("metal")):
			return {}
	else:
		if not bag.scrap([recipes.toolbox,recipes.supply_crate],progress.bonus("metal")):
			return {}
	return bag.stock.duplicate()
