extends RefCounted

const Orders = preload("res://first_watch/play/commission.gd")
const DialoguePlan = preload("res://first_watch/play/conversation.gd")


static func run(game, check: Callable) -> void:
	var initial := ConvoyState.DEFAULT.duplicate()
	var valid := ConvoyState.valid_profile(initial)
	for field in ConvoyState.LIMITS:
		for edge in [-1,.5,ConvoyState.LIMITS[field]]:
			var p := initial.duplicate()
			p[field] = edge
			valid = valid and not ConvoyState.valid_profile(p)
	for bad in ["", " ", "no\nline", "n".repeat(19), "<name>", "J/"]:
		valid = valid and not ConvoyState.legal_name(bad,18)
	check.call(valid, "The manifest rejects invalid names and every out-of-range appearance, rank and flag")
	var distinct := {}
	for i in ConvoyState.JOBS.size():
		var p := initial.duplicate()
		p.job = i
		var info: Dictionary = ConvoyState.JOBS[i]
		var benefits := ConvoyState.bonuses(p)
		if info.gun==game.armory.weapons[i].name and benefits and ConvoyState.dressed(p).job==i:
			distinct[info.armor] = true
	check.call(distinct.size()==5, "Five distinct starting armors match the weapons in the live armory")
	var crew_ok := true
	for lead in ConvoyState.CREW:
		var logbook := open_ledger(game)
		var state := logbook.record
		state.profile.deputy = lead
		var info: Dictionary = ConvoyState.CREW[lead]
		crew_ok = crew_ok and game.corridor.sectors.catalog.has(info.place)
		crew_ok = crew_ok and not logbook.choose(lead) and logbook.listen(lead) and not logbook.listen(lead)
		crew_ok = crew_ok and logbook.choose(lead) and logbook.haul()==ConvoyState.LOADS[lead]
		var expected_water: int = 14+logbook.haul().get("water",0)
		crew_ok = crew_ok and logbook.advance() and not logbook.choose(lead) and state.day==2
		crew_ok = crew_ok and logbook.count("water")==expected_water and logbook.haul().is_empty()
		crew_ok = crew_ok and ConvoyState.valid(state.snapshot(),2)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(state.snapshot()))
		var copy := ConvoyState.new()
		copy.restore(saved,2)
		crew_ok = crew_ok and copy.snapshot()==state.snapshot() and copy.day==state.day
	check.call(crew_ok, "All six leads point to real sectors. First patrol pays once and the chosen road survives a round trip")
	_check_route_switch(game,check)
	var camp := open_ledger(game)
	check.call(camp.days("water")==3 and camp.days("food")==6 and not camp.advance(),
		"Seven survivors have three days of water and six of food. No time passes without an order")
	var before := camp.record.snapshot()
	var inventory := camp.bag.stock.duplicate()
	check.call(not camp.complete("truck") and not camp.exchange({"fuel":7,"rubber":-1})
		and camp.bag.stock==inventory and before==camp.record.snapshot(),
		"An incomplete repair spends nothing and never credits fuel")
	var each := true
	for id in ConvoyState.FINDS:
		each = each and camp.take(id) and not camp.take(id)
	check.call(each and camp.record.fuel==11 and camp.count("rubber")==5 and camp.count("water")==28,
		"Seven marked caches grant each item exactly once")
	check.call(camp.complete("truck") and not camp.complete("truck") and camp.count("fuel")==5
		and camp.complete("shelter") and camp.record.available_power()==1 and camp.complete("still")
		and camp.record.available_power()==0 and not camp.complete("reactor"), "The truck spends fuel and rubber. Shelter and still draw real power")
	check.call(camp.listen("ticket") and camp.choose("ticket") and camp.advance() and camp.count("water")==30
		and camp.record.day==2 and camp.haul().get("water",0)==2, "Water still and repaired truck cover the daily ration")
	_check_supply(camp,game,check)
	_check_damage(camp.record,check)
	_check_first_watch_repair(game,check)
	check_first_repair(open_ledger(game),check)


static func _check_first_watch_repair(game, check: Callable) -> void:
	var repair := open_ledger(game)
	var initial := repair.bag.stock.duplicate()
	var signed_before := repair.record.snapshot()
	check.call(repair.count("water")==21 and repair.count("food")==42
		and repair.count("metal_scrap")==8 and repair.count("wood_scrap")==4
		and repair.count("caps")==15 and repair.count("ammo")==24
		and repair.count("circuitry")==0 and repair.count("rubber")==0 and repair.count("fuel")==0
		and not repair.complete("randy") and repair.bag.stock==initial
		and repair.record.snapshot()==signed_before,
		"Fresh First Watch stocks cannot pay Randy; refusal spends nothing")
	# Marker is a fixture here; actual UI track/return belongs to the input witness.
	repair.record.tracked = "breaker"
	var found_ok := repair.take("breaker")
	var after_find := repair.bag.stock.duplicate()
	check.call(found_ok and repair.count("circuitry")==3 and repair.count("metal_scrap")==11
		and repair.record.found==["breaker"] and repair.record.tracked==""
		and not repair.take("breaker") and repair.bag.stock==after_find,
		"Breaker alone gives three circuitry and three metal exactly once")
	repair.record.tracked = "randy"
	var fixed_ok := repair.complete("randy")
	var after_repair := repair.bag.stock.duplicate()
	var fixed_state := repair.record.snapshot()
	check.call(fixed_ok and repair.count("circuitry")==0 and repair.count("metal_scrap")==11
		and repair.record.fixed==["randy"] and repair.record.tracked==""
		and not repair.complete("randy") and repair.bag.stock==after_repair
		and repair.record.snapshot()==fixed_state,
		"Randy costs exactly three circuitry once; repeat cannot charge")
	check.call(not repair.choose("lyle") and repair.listen("lyle")
		and not repair.listen("lyle") and repair.choose("lyle")
		and repair.record.route=="lyle" and repair.record.tracked=="fire"
		and repair.forecast()=={"circuitry":5,"metal_scrap":6,"rubber":1,"water":-7,"food":-7}
		and repair.shortage().is_empty(),
		"Heard Lyle lead selects the real cargo and exact seven-person forecast")
	check.call(repair.advance() and repair.record.day==2
		and repair.count("water")==14 and repair.count("food")==35
		and repair.count("circuitry")==5 and repair.count("metal_scrap")==17
		and repair.count("rubber")==1 and repair.count("fuel")==0
		and repair.count("wood_scrap")==4 and repair.count("caps")==15
		and repair.haul().is_empty() and repair.forecast()=={"water":-7,"food":-7}
		and not repair.choose("lyle"),
		"Dawn delivers Lyle cargo once, consumes rations and locks the route")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(repair.record.snapshot()))
	var saved_rows = JSON.parse_string(JSON.stringify(SaveManager.rows(repair.bag)))
	var restored := ConvoyState.new()
	var restored_bag = SaveManager.inventory(saved_rows,repair.bag.catalog,repair.bag.capacity)
	var restored_ok := ConvoyState.valid(saved,2) and restored_bag!=null
	if restored_ok:
		restored.restore(saved,2)
		var resumed := CampLedger.new(restored,restored_bag)
		restored_ok = (restored.snapshot()==repair.record.snapshot() and restored.day==2
			and restored_bag.stock==repair.bag.stock and resumed.haul().is_empty()
			and not resumed.take("breaker") and not resumed.complete("randy")
			and restored_bag.stock==repair.bag.stock)
	check.call(restored_ok,"Convoy and canonical inventory JSON restore cannot replay paid Randy or salvage")
	var alternate := open_ledger(game)
	check.call(alternate.take("pallet") and alternate.complete("shelter")
		and alternate.count("wood_scrap")==7 and alternate.count("metal_scrap")==8
		and alternate.count("circuitry")==0 and alternate.record.found==["pallet"]
		and alternate.record.fixed==["shelter"] and alternate.record.available_power()==1,
		"Pallet-only shelter is a real alternative first success without circuitry")


static func check_first_repair(camp: CampLedger, check: Callable) -> void:
	var profile := camp.record.profile.duplicate()
	profile.deputy = "lyle"
	profile.origin = 2
	var metal := int(ConvoyState.bonuses(profile).get("metal",0))
	check.call(metal==7 and camp.take("breaker") and camp.count("metal_scrap")==11
		and camp.count("circuitry")==3 and not camp.take("breaker"),
		"Settlers and Lyle stack on junk batches, not on a fixed breaker cache")
	check.call(camp.requirement("reactor")=="Wake Randy first" and camp.complete("randy")
		and camp.count("circuitry")==0 and not camp.complete("randy")
		and camp.requirement("reactor").begins_with("Need "),
		"One breaker wakes Randy once and reveals the remaining reactor costs")
	check.call(camp.bag.scrap([{"metal_scrap":1},{"metal_scrap":2}],metal)
		and camp.count("metal_scrap")==21,"The combined bonus applies once per batch")


# One provisional route can be replaced, but cargo is paid only at dawn.
static func _check_route_switch(game,check: Callable) -> void:
	var changes := open_ledger(game)
	var untouched := changes.bag.stock.duplicate()
	var labels_ok := (DialoguePlan.plan_label("lyle","")=="Mark Taylor fabrication plant for tomorrow."
		and DialoguePlan.plan_label("lyle","lyle")=="What will you bring back?"
		and DialoguePlan.plan_label("deacon","lyle")=="Switch to New Austin Capitol tomorrow.")
	for lead in ConvoyState.CREW:
		var other: String = "deacon" if lead=="lyle" else "lyle"
		labels_ok = (labels_ok and DialoguePlan.plan_label(lead,other).begins_with("Switch to ")
			and DialoguePlan.plan_label(lead,lead)=="What will you bring back?")
	var switched := changes.listen("lyle") and changes.choose("lyle") and changes.listen("deacon") and changes.choose("deacon")
	check.call(labels_ok and switched and changes.record.heard==["lyle","deacon"]
		and changes.record.route=="deacon" and changes.record.tracked=="fire"
		and changes.bag.stock==untouched and changes.forecast()=={"ammo":18,"wood_scrap":8,"metal_scrap":5,"water":-7,"food":-7}
		and changes.advance() and changes.count("ammo")==42 and changes.count("wood_scrap")==12
		and changes.count("metal_scrap")==13 and changes.count("circuitry")==0
		and changes.count("water")==14 and changes.count("food")==35
		and not changes.choose("lyle") and changes.record.route=="deacon",
		"Switching a heard lead clearly replaces one order, preserves the other clue and pays only the chosen cargo at dawn")


static func open_ledger(game) -> CampLedger:
	var state := ConvoyState.new()
	state.profile = ConvoyState.DEFAULT.duplicate()
	var bag := InventoryState.new()
	bag.catalog = game.bag.catalog
	bag.exchange(Orders.STOCK)
	return CampLedger.new(state,bag)


static func _check_supply(camp: CampLedger, game, check: Callable) -> void:
	var ok := camp.buy("circuitry") and camp.complete("randy") and not camp.complete("reactor")
	ok = ok and camp.buy("circuitry") and camp.complete("reactor")
	check.call(ok and camp.record.reactor()==8 and camp.record.available_power()==6
		and camp.count("caps")==7, "Quartermaster discount buys replacement parts. Randy repairs No. 6 and six spare power remain")
	var dry := open_ledger(game)
	dry.listen("deacon")
	dry.choose("deacon")
	var gone := dry.advance() and dry.advance() and dry.advance()
	var before := dry.bag.stock.duplicate()
	check.call(gone and dry.shortage()=={"water":7} and dry.days("food")==3 and not dry.advance()
		and dry.record.day==4 and dry.bag.stock==before, "No phantom rations or partial payment on the fourth dawn")
	check.call(dry.buy("water") and dry.advance() and dry.record.day==5,
		"Buying water changes a lethal forecast in time to leave")
	var excess := open_ledger(game)
	excess.listen("pilar")
	excess.choose("pilar")
	excess.record.fuel = 998
	check.call(excess.advance() and excess.record.fuel==999 and excess.days("water")==2,
		"A full fuel tank leaves excess at the source without stalling a patrol")


static func _check_damage(state: ConvoyState, check: Callable) -> void:
	var ok := true
	for key in ["profile","route","fuel","fixed","found","heard","tracked"]:
		var record := state.snapshot()
		record[key] = null
		ok = ok and not ConvoyState.valid(record,state.day)
	var bad := state.snapshot()
	bad.route = "nobody"
	ok = ok and not ConvoyState.valid(bad,state.day)
	bad = state.snapshot()
	bad.found.append(bad.found[0])
	ok = ok and not ConvoyState.valid(bad,state.day)
	bad = state.snapshot()
	bad.fixed.erase("randy")
	check.call(ok and not ConvoyState.valid(bad,state.day), "Bad orders, duplicate caches and an impossible reactor state fail preflight")
