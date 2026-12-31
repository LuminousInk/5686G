extends RefCounted

const Orders = preload("res://first_watch/play/commission.gd")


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
	var camp := open_ledger(game)
	check_first_repair(open_ledger(game),check)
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
