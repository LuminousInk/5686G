class_name Story
extends StoryWords

# Every quest in one place: what stage each is at, what people remember, and who thinks what of the player.
# Quests share one set of flags and one reputation. Dialogue reads and writes through this object by name.
func _init(session) -> void:
	game = session
	name = "Story"
	places = game.data("story/places").places
	for record in game.data("story/quests").quests:
		specs[record.id] = record
	blank()


func blank() -> void:
	quests.clear()
	flags = {}
	marks = {}
	reputation = {}
	regard = {}
	order.clear()
	read = {}
	tracked = ""
	for id in specs:
		var engine := QuestEngine.new()
		engine.setup(specs[id])
		engine.flags = flags
		engine.reputation = reputation
		quests[id] = engine
		for edge in specs[id].transitions:
			owners[edge.id] = id


func apply(id: String) -> bool:
	return _apply_edge(id)


# Read-only quote and fresh ephemeral result; never a new save flag.
var _pilot_rewire_ok := false


func pilot_rewire_price() -> int:
	return 3 if perk("junkyard_mechanic") else 6


func can_pay_pilot_rewire(quoted: int) -> bool:
	return can("pilot_rewire") and quoted==pilot_rewire_price() and game.bag.accepts({"caps":30,"circuitry":-quoted})


func commit_pilot_rewire(quoted: int) -> void:
	_pilot_rewire_ok = false
	if not can_pay_pilot_rewire(quoted):
		game.notify("No rewire · Check circuitry or room for 30 caps")
		return
	_pilot_rewire_ok = _apply_edge("pilot_rewire")


func pilot_rewire_succeeded() -> bool:
	return _pilot_rewire_ok


# Ordinary quest processing is unchanged. Only the exact already-paid
# First Watch Randy edge may omit its matching camp-ledger debit.
func _apply_edge(id: String, ledger_paid_randy := false, engine_report := false) -> bool:
	# The historical edge remains replayable, but only a repaired Randy can
	# advance it during ordinary play.
	if id=="pilot_tag_found" and (not engine_report or not engine_diagnostic_ready()):
		return false
	if not can(id):
		return false
	var quest: String = owners[id]
	var edge: Dictionary = quests[quest].transitions[id]
	if ledger_paid_randy:
		var cost = edge.get("cost",{})
		# JSON numbers are floats in Godot 4.6.3. Preserve exactly one
		# circuitry key and the exact integral value 3, no truncation.
		if not _convoy_randy_paid() or quest!="act1_randy_recovery" or id!="randy_reactivate" or edge.get("from")!="inspected" or edge.get("to")!="online" or not SaveManager.exact(cost,["circuitry"]) or not SaveManager.integer(cost.circuitry,3,3):
			return false
		edge = edge.duplicate(true)
		edge.erase("cost") # The same exact cost was already committed atomically by CampLedger.
	var pilot_cost := 0
	if id=="pilot_rewire":
		var cost = edge.get("cost",{})
		if quest!="act1_pilot_light" or edge.from!="report" or edge.to!="both_running" or not SaveManager.exact(cost,["circuitry"]) or not SaveManager.integer(cost.circuitry,3,3) or not SaveManager.integer(edge.reward.caps,30,30) or not edge.get("items",{}).is_empty():
			return false
		pilot_cost = pilot_rewire_price()
		if not game.bag.accepts({"caps":30,"circuitry":-pilot_cost}):
			game.notify("No rewire · Check circuitry or room for 30 caps")
			return false
		# QuestEngine advances this exact edge only after one combined exchange.
		# Keep its original metadata for save replay, but do not debit twice in settle.
		edge = edge.duplicate(true)
		edge.erase("cost")
	for need in edge.get("cost",{}):
		if game.bag.count(need)<int(edge.cost[need]):
			return false
	var caps_before: int = game.bag.count("caps")
	if not quests[quest].advance(id,game.bag,pilot_cost):
		game.notify("Pockets full")
		return false
	order.append(id)
	settle(edge)
	advertise(quest)
	moved.emit(quest,quests[quest].stage)
	fire("quest:"+edge.id)
	if finished(quest) and specs[quest].has("short"):
		fire("quest:"+specs[quest].short+"_done")
	# The starter side job completes and hands the main line its next objective
	# in the same event chain. A separate factual receipt survives that handoff.
	if quest=="act1_pilot_light" and finished(quest):
		var paid: int = game.bag.count("caps")-caps_before
		var outcome: String = {"pilot_clinic":"clinic first agreed","pilot_freight":"freight hoist first agreed","pilot_share":"alternating schedule agreed","pilot_rewire":"both feeds agreed"}.get(id,"power schedule agreed")
		game.notify("No. 6: "+outcome+("   ·   +%d caps"%paid if paid>0 else ""))
	if id=="t_followed":
		reconcile_opening_pilot()
	return true


# A signed convoy may repair its actual Mr. Handy before the ordinary act
# begins. Only after dawn, replay the corresponding real quest edges;
# never charge a second time and never skip unrelated edge effects.
func _convoy_randy_paid() -> bool:
	return game.watch!=null and game.convoy.active() and game.convoy.day>=2 and ConvoyState.valid_profile(game.convoy.profile) and "randy" in game.convoy.fixed


# A signed convoy repair uses its real ledger; legacy uses the existing quest repair.
func engine_diagnostic_ready() -> bool:
	if game.watch!=null:
		return _convoy_randy_paid() and has("randy_online")
	return has("randy_online")


func diagnose_engine() -> bool:
	if not engine_diagnostic_ready() or not _apply_edge("pilot_tag_found",false,true):
		return false
	# Keep historical save vocabulary; the player receives Randy's report.
	mark("tag_read")
	mark("randy_diagnosed")
	return true


func reconcile_convoy_randy() -> bool:
	if not _convoy_randy_paid() or not quests.has("act1_randy_recovery"):
		return false
	if at("act1_randy_recovery","available") and not apply("randy_inspect"):
		return false
	if at("act1_randy_recovery","inspected") and not _apply_edge("randy_reactivate",true):
		return false
	return at("act1_randy_recovery","online") and has("randy_online")


# A player may complete the side job before approaching the hosted opening gate.
# Once the real raid is won, advance only the main line's zero-reward edges that were missed.
func reconcile_opening_pilot() -> void:
	if not has("raid_prologue"):
		return
	if at("act1_timetable","meet") and has("pilot_light_job_taken") and not at("act1_pilot_light","available"):
		apply("t_met")
	if at("act1_timetable","pilot") and has("pilot_light_resolved") and finished("act1_pilot_light"):
		apply("t_lit")


# What a step costs and gives beyond caps. A replayed save skips this: the bag was saved too.
func settle(edge: Dictionary) -> void:
	var swap := {}
	for id in edge.get("cost",{}):
		swap[id] = -int(edge.cost[id])
	for id in edge.get("items",{}):
		swap[id] = int(swap.get(id,0))+mini(int(edge["items"][id]),game.bag.limit(id)-game.bag.count(id))
	if swap:
		game.bag.exchange(swap)
	if int(edge.get("xp",0)):
		learn(int(edge.xp))


# New work is followed at once; finished work hands over to whatever is still open, the main line first.
func advertise(quest: String) -> void:
	var stage: String = quests[quest].stage
	if finished(quest):
		if tracked==quest:
			tracked = ""
	elif specs[quest].get("main",false) or tracked.is_empty() or not trackable(tracked):
		if objective(quest):
			tracked = quest
	if tracked.is_empty() or not trackable(tracked):
		for id in specs:
			if live(id):
				tracked = id
				break
	if stage!="locked" and objective(quest):
		var words := objective(guide(quest))
		if quest==tracked and is_instance_valid(game.director) and not finished(quest):
			words = String(active_guidance().get("objective",words))
		game.news.quest(specs[quest].title,words,finished(quest))


func live(quest: String) -> bool:
	return not quest.is_empty() and not finished(quest) and quests[quest].stage not in ["locked","available"]



# Randy is mentioned by the Quartermaster before inspection. Only a deliberate
# journal choice follows this offered job; the automatic queue still uses live().
func offered(quest: String) -> bool:
	return quest=="act1_randy_recovery" and quests.has(quest) and at(quest,"available") and has("met_ticket")


func trackable(quest: String) -> bool:
	return quests.has(quest) and (live(quest) or offered(quest))


# This lead follows the actual shared bag and one-time camp salvage.
# It does not reserve, grant or buy supplies.
# The intercepted radio count and the real Temple freight paper are
# separate evidence. Follow the already-open investigation on request only.
func can_follow_inez_depot() -> bool:
	return has("inez_radio_lead") and has("dealer_intel_heard") and (at("act1_brazos_rumors","trail") or at("act1_brazos_rumors","teel"))


func follow_inez_depot() -> void:
	if not can_follow_inez_depot():
		return
	tracked = "act1_brazos_rumors"
	game.news.quest(specs[tracked].title,objective(tracked),false)


func can_ask_inez_teel() -> bool:
	return has("inez_radio_lead") and has("knows_teel") and not has("inez_teel_checked")


# The real visited Mission route supports the camp water still. Doc offers
# a deliberate local priority, not a change of faction, free supplies,
# or a fictitious patient transfer to a road not yet in the game.
func mission_clinic_plan_ready() -> bool:
	return is_instance_valid(game.watch) and game.convoy.active() and game.convoy.day>1 and game.convoy.route=="vance" and game.convoy.visited


func mission_clinic_case_available() -> bool:
	return mission_clinic_plan_ready() and (can("triage_accept") or live("side_triage"))


func mission_clinic_water_available() -> bool:
	return mission_clinic_plan_ready() and is_instance_valid(game.watch.ledger) and game.watch.ledger.supported_job()=="still" and not "still" in game.convoy.fixed and is_instance_valid(game.watch.camp) and game.watch.camp.usable("still")


func mission_clinic_plan_offer() -> bool:
	return mission_clinic_case_available() or mission_clinic_water_available()


func choose_mission_clinic_case() -> void:
	if not mission_clinic_case_available():
		return
	if can("triage_accept") and not apply("triage_accept"):
		return
	if not live("side_triage"):
		return
	# Explicit new priority: ordinary Triage controls the same real arena,
	# medical case, clinic/courier branches, XP and reputation as before.
	tracked = "side_triage"
	game.convoy.tracked = ""
	game.news.quest(specs[tracked].title,objective(tracked),false)


func choose_mission_clinic_water() -> void:
	if not mission_clinic_water_available():
		return
	# The player still has to reach and approve the ordinary work order;
	# the real ledger charges the actual aided recipe once.
	game.convoy.tracked = "still"
	game.watch.notice("Tracking   /   Water still")


func inez_relay_supply() -> Dictionary:
	if not at("side_inez_relay","relay") or has("has_crystal") or has("mast_live"):
		return {}
	var count := carry("circuitry")
	if count>=4:
		return {}
	var watch = game.watch
	if not is_instance_valid(watch) or not game.convoy.active() or game.convoy.day<2:
		return {}
	var camp = watch.camp
	if not is_instance_valid(camp) or not camp.is_inside_tree():
		return {}
	var missing := 4-count
	for id in ["breaker","drain"]:
		if not camp.posts.has(id) or not camp.usable(id):
			continue
		var load_up: Dictionary = ConvoyState.FINDS[id].duplicate()
		var fuel: int = load_up.get("fuel",0)
		load_up.erase("fuel")
		if game.convoy.fuel+fuel>999 or not game.bag.accepts(load_up):
			continue
		var name_tag := "breaker box between Lyle and the pickup" if id=="breaker" else "siphon pump beside the scout car"
		return {"id":"inez_supply_"+id,"objective":"Dead Air: %d/4 circuitry. Salvage the %s (+%d), then bring four boards to Hollis." % [count,name_tag,load_up.circuitry]}
	if not is_instance_valid(watch.ledger):
		return {}
	var price: Dictionary = watch.ledger.quote("circuitry")
	var lots := ceili(float(missing)/2.0)
	if camp.posts.has("fire") and camp.usable("fire") and not price.is_empty():
		var total := {}
		for key in price:
			total[key] = int(price[key])*lots
		if game.bag.accepts(total):
			var menu := "Trade supplies, Browse regular supplies" if watch.ledger.faction_lot_ready() else "Trade supplies"
			return {"id":"inez_supply_fire","objective":"Dead Air: %d/4 circuitry. Campfire: %s, then %d circuitry (%d caps per lot)." % [count,menu,int(price.circuitry),-int(price.caps)]}
	return {"id":"","objective":"Dead Air: %d/4 circuitry. Collect or trade for %d more boards, then return to Hollis. Keep the supplies needed for the crew." % [count,missing]}


# A signed player who took the actual No. 6 job may not have enough
# circuitry yet. Point to a real uncollected, payable camp recovery rather
# than sending them repeatedly to Randy with an impossible repair order.
func pilot_randy_supply() -> Dictionary:
	if not at("act1_pilot_light","inspect") or engine_diagnostic_ready():
		return {}
	var watch = game.watch
	if not is_instance_valid(watch) or not game.convoy.active() or game.convoy.day<2 or not is_instance_valid(watch.camp) or not is_instance_valid(watch.ledger):
		return {}
	var camp = watch.camp
	if "randy" in game.convoy.fixed or not camp.usable("randy"):
		return {}
	var cost: Dictionary = watch.ledger.cost_for("randy")
	var required: int = int(cost.get("circuitry",0))
	var held: int = carry("circuitry")
	if required<=0 or held>=required:
		return {}
	for id in ["breaker","drain"]:
		if not camp.posts.has(id) or not camp.usable(id):
			continue
		var load_up: Dictionary = ConvoyState.FINDS[id].duplicate()
		var fuel: int = load_up.get("fuel",0)
		load_up.erase("fuel")
		if game.convoy.fuel+fuel>999 or not game.bag.accepts(load_up):
			continue
		var place := "breaker box between Lyle and the pickup" if id=="breaker" else "siphon pump beside the scout car"
		return {"id":"pilot_randy_supply_"+id,"objective":"Randy: %d/%d circuitry. Salvage the %s (+%d), then wake Randy in Engine Bay 3." % [held,required,place,int(load_up.circuitry)]}
	# No fictional pickup or free stock. Follow the real work order, which
	# already offers the ordinary supply store when no recovery remains.
	return {"id":"randy","objective":"Randy: %d/%d circuitry. Check his work order for supplies; repair him before inspecting No. 6." % [held,required]}


# The Dallas receiver is an existing authored world instance, not a new
# actor, body, broadcast or simulated rescue. Source row is resolved once
# and the actual streamed collider owns interaction.
const INEZ_RECEIVER_ID := "dealey_last_coach_radio"
const INEZ_RECEIVER_TEXT := "LAST COACH DISPATCH  /  Retained paper strip\n\nInbound: iron / people. Count received. Name column: cut away.\nHandwritten: Names don't travel with the load.\n\nThe strip has no prisoner names. Nothing here confirms Inez was in this shipment."
var _inez_receiver_scanned := false
var _inez_receiver_offset: Array = []


func inez_dallas_receiver_location() -> Variant:
	if not _inez_receiver_scanned:
		_inez_receiver_scanned = true
		var source: Dictionary = game.data("zones/dealey")
		if source.get("id","")=="dealey":
			for row in source.get("objects",[]):
				if row.get("id","")=="last_coach_radio" and row.get("instance_id","")==INEZ_RECEIVER_ID and row.get("asset_tag","")=="salvage.circuitry" and row.get("collision","")=="static_box" and row.get("fallback_greybox",{}).get("label","")=="Last coach dispatch receiver":
					var pos: Array = row.get("transform",{}).get("pos",[])
					var size: Array = row.fallback_greybox.get("size",[])
					if pos.size()==3 and size.size()==3:
						_inez_receiver_offset = [float(pos[0]),float(pos[1])+float(size[1])*.5,float(pos[2])]
					break
	if _inez_receiver_offset.is_empty() or not is_instance_valid(game.corridor) or not is_instance_valid(game.corridor.sectors):
		return null
	var stream = game.corridor.sectors
	if not stream.catalog.has("dealey") or not stream.centers.has("dealey"):
		return null
	var point: Vector3 = stream.location("dealey",_inez_receiver_offset)
	return point if point.is_finite() else null


func inez_dallas_receiver_salvaged() -> bool:
	if INEZ_RECEIVER_ID in game.progress.salvaged:
		return true
	return is_instance_valid(game.saves) and game.saves.deltas.sectors.get("dealey",{}).get(INEZ_RECEIVER_ID,{}).get("kind","")=="looted"


func can_choose_inez_dallas_receiver() -> bool:
	return can("inez_dallas_receiver_offer") and not inez_dallas_receiver_salvaged() and inez_dallas_receiver_location()!=null


func choose_inez_dallas_receiver() -> bool:
	if not can_choose_inez_dallas_receiver():
		return false
	if not apply("inez_dallas_receiver_offer"):
		return false
	tracked = "side_inez_dallas_receiver"
	game.news.quest(specs[tracked].title,objective(tracked),false)
	return true


func is_inez_dallas_receiver(body: Variant) -> bool:
	if not is_instance_valid(body) or not body is StaticBody3D or not body.is_inside_tree():
		return false
	if body.get_meta("instance_id","")!=INEZ_RECEIVER_ID or body.get_meta("sector_id","")!="dealey" or body.get_meta("asset_tag","")!="salvage.circuitry" or body.get_meta("label","")!="Last coach dispatch receiver":
		return false
	if not is_instance_valid(game.corridor) or not is_instance_valid(game.corridor.sectors):
		return false
	var stream = game.corridor.sectors
	return stream.loaded.has("dealey") and not stream.building.has("dealey") and body.get_parent()==stream.loaded.dealey


func inez_dallas_receiver_hint(body: Variant) -> String:
	if not game.convoy.active() or game.get_parent().get_meta("debug_world",false) or not is_inez_dallas_receiver(body):
		return ""
	# Before the accepted read, this actual receiver's normal E is the paper.
	# After the one read, ordinary pre-existing circuitry salvage is available.
	return "Read Last Coach dispatch" if can("inez_dallas_receiver_read") and not inez_dallas_receiver_salvaged() else ""


func read_inez_dallas_receiver(body: Variant) -> bool:
	if game.car.driving or game.hp<=0 or game.modal or game.yard.selected>=0 or game.yard.defense.active or game.director.fighting or (game.watch and game.watch.busy()) or game.aim(3.5)!=body or inez_dallas_receiver_hint(body).is_empty():
		return false
	if can("inez_dallas_receiver_read"):
		if not apply("inez_dallas_receiver_read"):
			return false
		# Same normal signed campaign checkpoint as other actual discoveries.
		# If persistence refuses, existing UI reports unchanged checkpoint.
		if is_instance_valid(game.watch):
			game.watch.checkpoint()
	game.modal = INEZ_RECEIVER_TEXT
	return true


const INEZ_AUCTION_ID := "stockyards_syndicate_auction_files"
const INEZ_AUCTION_TEXT := "NAVARRO AUCTION INDEX  /  Transfer copy\n\nName ledger returned separately. This copy lists no passengers.\n\nThe missing names may have travelled outside the cargo records. Nothing here identifies Inez."
var _inez_auction_scanned := false
var _inez_auction_offset: Array = []


func inez_stockyards_files_location() -> Variant:
	if not _inez_auction_scanned:
		_inez_auction_scanned = true
		var source: Dictionary = game.data("zones/stockyards")
		if source.get("id","")=="stockyards":
			for row in source.get("objects",[]):
				if row.get("id","")=="syndicate_auction_files" and row.get("instance_id","")==INEZ_AUCTION_ID and row.get("asset_tag","")=="prop.waco_archive_box" and row.get("collision","")=="static_box" and row.get("fallback_greybox",{}).get("label","")=="Auction files":
					var pos: Array = row.get("transform",{}).get("pos",[])
					var size: Array = row.fallback_greybox.get("size",[])
					if pos.size()==3 and size.size()==3 and row.fallback_greybox.get("bottom_at_local_y0",false):
						_inez_auction_offset = [float(pos[0]),float(pos[1])+float(size[1])*.5,float(pos[2])]
					break
	if _inez_auction_offset.is_empty() or not is_instance_valid(game.corridor) or not is_instance_valid(game.corridor.sectors):
		return null
	var stream = game.corridor.sectors
	if not stream.catalog.has("stockyards") or not stream.centers.has("stockyards"):
		return null
	var point: Vector3 = stream.location("stockyards",_inez_auction_offset)
	return point if point.is_finite() else null


func can_choose_inez_stockyards_files() -> bool:
	return game.convoy.active() and not game.get_parent().get_meta("debug_world",false) and can("inez_stockyards_files_offer") and inez_stockyards_files_location()!=null


func choose_inez_stockyards_files() -> bool:
	if not can_choose_inez_stockyards_files() or not apply("inez_stockyards_files_offer"):
		return false
	tracked = "side_inez_stockyards_files"
	game.news.quest(specs[tracked].title,objective(tracked),false)
	return true


func is_inez_stockyards_files(body: Variant) -> bool:
	if not is_instance_valid(body) or not body is StaticBody3D or not body.is_inside_tree():
		return false
	if body.get_meta("instance_id","")!=INEZ_AUCTION_ID or body.get_meta("sector_id","")!="stockyards" or body.get_meta("asset_tag","")!="prop.waco_archive_box" or body.get_meta("label","")!="Auction files":
		return false
	if not is_instance_valid(game.corridor) or not is_instance_valid(game.corridor.sectors):
		return false
	var stream = game.corridor.sectors
	return stream.loaded.has("stockyards") and not stream.building.has("stockyards") and body.get_parent()==stream.loaded.stockyards


func inez_stockyards_files_hint(body: Variant) -> String:
	if not game.convoy.active() or game.get_parent().get_meta("debug_world",false) or not is_inez_stockyards_files(body):
		return ""
	return "Read Navarro auction files" if can("inez_stockyards_files_read") else ""


func read_inez_stockyards_files(body: Variant) -> bool:
	if game.car.driving or game.hp<=0 or game.modal or game.yard.selected>=0 or game.yard.defense.active or game.director.fighting or (game.watch and game.watch.busy()) or game.aim(3.5)!=body or inez_stockyards_files_hint(body).is_empty():
		return false
	if not apply("inez_stockyards_files_read"):
		return false
	if is_instance_valid(game.watch):
		game.watch.checkpoint()
	game.modal = INEZ_AUCTION_TEXT
	return true


# The prisoner search cannot reach Jo until the real main watch has
# unlocked him. Keep Inez selected, but give the actual next required work
# instead of a distant 9:15 instruction with no bearing.
func inez_prisoner_prerequisite() -> Dictionary:
	if not quests.has("act1_timetable") or not live("act1_timetable") or not is_instance_valid(game.director):
		return {}
	var main := "act1_timetable"
	if game.yard.defense.active or game.director.fighting:
		return {"guided_quest":main,"stage":quests[main].stage,"objective":"Finish the active yard defense first.","at":[]}
	# Day2 players may have deferred the optional first-night defense.
	# The existing real yard bell, not travel to an empty gate, starts it.
	if game.watch!=null and game.convoy.active() and game.convoy.day>1 and at(main,"wake") and game.director.due()=="raid_prologue":
		return {"guided_quest":main,"stage":"wake","objective":"Return to the yard and ring the bell to start the outstanding front gate defense.","at":["bell"]}
	var next := guide(main)
	var task := {"quest":main,"guided_quest":next,"stage":quests[next].stage,"title":specs[next].title,"objective":objective(next),"at":stage_of(next).get("at",[]).duplicate()}
	if next=="act1_pilot_light" and task.stage=="inspect":
		var supply := pilot_randy_supply()
		if not supply.is_empty():
			task.at = [supply.id]
	return game.director.opening.task(task)


func objective(quest: String) -> String:
	if quest=="side_inez_dallas_receiver" and at(quest,"receiver") and inez_dallas_receiver_salvaged():
		return "The Last Coach receiver was salvaged before the strip could be read. No dispatch record recovered."
	if quest=="side_inez_prisoner_records" and at(quest,"witness"):
		if has("gang_freed"):
			return "Find Ruth Teel in the yard and ask about Inez." if has("convoy_home") else "Leave the freed Milepost 9 gang to walk home, then find Ruth Teel in the yard."
		if at("act1_ranch_scout","locked"):
			var prerequisite := inez_prisoner_prerequisite()
			if not prerequisite.is_empty():
				return "To reach Jo Baca: "+String(prerequisite.objective)
			return "Follow First Watch through the 9:15 raid so Palo Pinto scout Jo Baca arrives."
		return objective("act1_ranch_scout")
	if quest=="side_inez_relay" and at(quest,"relay"):
		if has("mast_live"):
			return "Dead Air mast is live. Return to Hollis in Temple for Inez's next lead."
		if has("has_crystal"):
			return "Fit Hollis's crystal to the Dead Air mast by the yard water tower."
		var supply := inez_relay_supply()
		if not supply.is_empty():
			return supply.objective
		return "Dead Air: bring Hollis 4 circuitry for the transmitter, then fit his crystal."
	if quest=="act1_pilot_light" and at(quest,"inspect"):
		var supply := pilot_randy_supply()
		if not supply.is_empty():
			return supply.objective
		return "Ask Randy in Engine Bay 3 to inspect No. 6." if engine_diagnostic_ready() else "Repair Mr. Handy Randy (3 circuitry)."
	return String(quests[quest].objectives[quests[quest].stage])


func stage_of(quest: String) -> Dictionary:
	for row in specs[quest].stages:
		if row.id==quests[quest].stage:
			return row
	return {}


# Something happened in the world. Every quest waiting for it moves, and so does whatever that unlocks.
func fire(event: String) -> void:
	fired.emit(event)
	for quest in specs:
		for id in quests[quest].transitions:
			var edge: Dictionary = quests[quest].transitions[id]
			if edge.get("event","")==event and can(id):
				apply(id)
				break


# The main line hands some legs to a side job. While it does, that job says what to do and where.
func guide(quest: String) -> String:
	# During the starter job the side stage is the live authority: first
	# Randy's repair/diagnosis, then the quartermaster's decision.
	if quest=="act1_timetable" and at(quest,"pilot") and live("act1_pilot_light"):
		return "act1_pilot_light"
	if specs[quest].get("main",false) and stage_of(quest).get("at",[]).is_empty() and not finished(quest):
		for id in specs:
			if id.begins_with("act1_") and id!=quest and live(id) and stage_of(id).get("at",[]):
				return id
	return quest


# Read-only current next objective, including a valid main-line fallback for
# older or fresh states with no tracker. No flags/rewards/selection mutation.
func active_guidance() -> Dictionary:
	var quest := tracked
	if not trackable(quest):
		# A free exploration preview must not invent a pending opening raid.
		if not is_instance_valid(game.director) or not game.director.acting:
			return {}
		quest = "act1_timetable"
		if not quests.has(quest) or not live(quest):
			return {}
	var next := guide(quest)
	var now := {"quest":quest,"guided_quest":next,"stage":quests[next].stage,"title":specs[next].title,"objective":objective(next),"at":stage_of(next).get("at",[]).duplicate()}
	# The original Randy work order remains authoritative after supplies.
	if next=="act1_pilot_light" and now.stage=="inspect":
		var supply := pilot_randy_supply()
		if not supply.is_empty():
			now.at = [supply.id]
	# The existing Dead Air repair advances this same Inez lead. Follow the
	# actual next action rather than sending the player back to Hollis too early.
	if next=="side_inez_relay" and now.stage=="relay":
		now.at = ["mast"] if has("has_crystal") and not has("mast_live") else ["hollis"]
		var supply := inez_relay_supply()
		if not supply.is_empty():
			now.at = [supply.id] if not String(supply.id).is_empty() else []
	if next=="side_inez_stockyards_files" and now.stage=="files" and inez_stockyards_files_location()!=null:
		now.at = ["inez_stockyards_files"]
	if next=="side_inez_dallas_receiver" and now.stage=="receiver" and not inez_dallas_receiver_salvaged() and inez_dallas_receiver_location()!=null:
		now.at = ["inez_dallas_receiver"]
	if next=="side_inez_prisoner_records" and now.stage=="witness":
		if has("gang_freed"):
			now.at = ["ruth"] if has("convoy_home") else ["gate"]
		elif at("act1_ranch_scout","locked"):
			var prerequisite := inez_prisoner_prerequisite()
			if not prerequisite.is_empty():
				now.at = prerequisite.at.duplicate()
				# The visible selected search remains Inez. These are read-only
				# prerequisite details for the same existing safe approach.
				now.prerequisite_quest = prerequisite.guided_quest
				now.prerequisite_stage = prerequisite.stage
		else:
			now.at = stage_of("act1_ranch_scout").get("at",[]).duplicate()
	return game.director.opening.task(now) if is_instance_valid(game.director) else now


# Where the current objective is. Places are fixed points or people.
func goals() -> Array:
	var found := []
	var active := active_guidance()
	# Return on the proven clear north-side crew approach, not through the bay wall.
	if game.get_parent().get_meta("campaign_opening",false) and active.get("prerequisite_quest",active.get("guided_quest",""))=="act1_pilot_light" and active.get("prerequisite_stage",active.get("stage",""))=="report":
		var ticket = game.people.find("ticket") if game.people else null
		if is_instance_valid(ticket) and is_instance_valid(game.player):
			var eye: Vector3 = game.player.camera.global_position
			var shapes: Array[Node] = ticket.find_children("*","CollisionShape3D",true,false)
			var center: Vector3 = shapes[0].global_position if not shapes.is_empty() else ticket.global_position
			if eye.distance_to(center)>9.0 or game.ray(eye,center,[game.player.get_rid()]).get("collider")!=ticket:
				return [Vector3(-7.600661,1.9,-14.76371)]
	for id in active.get("at",[]):
		if id.ends_with("?"):
			continue
		var spot = locate(id)
		if spot!=null:
			found.append(spot)
	return found


func locate(id: String):
	var parts: PackedStringArray = id.split("!")
	if parts.size()>1 and has(parts[1]):
		return null
	id = parts[0]
	if id=="inez_stockyards_files" and at("side_inez_stockyards_files","files"):
		return inez_stockyards_files_location()
	if id=="inez_dallas_receiver" and at("side_inez_dallas_receiver","receiver"):
		return inez_dallas_receiver_location()
	if id.begins_with("pilot_randy_supply_"):
		var supply := pilot_randy_supply()
		if supply.get("id","")!=id:
			return null
		return game.watch.camp.aim_at(id.trim_prefix("pilot_randy_supply_"))
	if id.begins_with("inez_supply_"):
		# Only resolve the presently viable post.
		var supply := inez_relay_supply()
		if supply.get("id","")!=id:
			return null
		return game.watch.camp.aim_at(id.trim_prefix("inez_supply_"))
	if id.begins_with("gate_"):
		return game.director.opening.locate(id)
	# The sign at the edge of the first plot, not the wreckage in the middle of it.
	if id=="plot" and is_instance_valid(game.plots.bodies[0]):
		for shape in game.plots.bodies[0].find_children("*","CollisionShape3D",true,false):
			return shape.global_position+Vector3.UP
	if game.people:
		var person = game.people.find(id)
		if person:
			return person.global_position+Vector3.UP*1.9
	if places.has(id):
		var row: Array = places[id].at
		var high: float = game.corridor.relief.grade(row[0]-game.corridor.position.x,row[2]-game.corridor.position.z) if absf(row[0])>60 or absf(row[2])>60 else 0.0
		return Vector3(row[0],row[1]+high,row[2])
	return null


func snapshot() -> Dictionary:
	return {"order":order.duplicate(),"marks":marks.keys(),"regard":regard.duplicate(),"read":read.keys(),"tracked":tracked}


# Replay the saved steps on a clean set. Returns false, changing nothing, when they do not follow.
func valid(data) -> bool:
	if data==null:
		return true
	if not SaveManager.exact(data,["order","marks","regard","read","tracked"]) or not data.order is Array or not data.marks is Array or not data.regard is Dictionary or not data.read is Array or not data.tracked is String:
		return false
	if data.order.size()>400 or data.marks.size()>400 or data.read.size()>200 or data.regard.size()>20:
		return false
	for list in [data.marks,data.read]:
		for item in list:
			if not item is String or item.length()>48:
				return false
	for who in data.regard:
		if not who is String or not SaveManager.integer(data.regard[who],-20,20):
			return false
	return replay(data,true)


func replay(data: Dictionary, trial: bool) -> bool:
	var kept := [quests.duplicate(),flags,marks,reputation,regard,order.duplicate(),read,tracked]
	blank()
	var scratch := InventoryState.new()
	scratch.catalog = game.bag.catalog
	for id in data.marks:
		marks[id] = true
	var ok := true
	for id in data.order:
		if not id is String or not can(id) or not quests[owners[id]].advance(id,scratch):
			ok = false
			break
		scratch.stock.clear()
		order.append(id)
	regard = data.regard.duplicate()
	for who in regard:
		regard[who] = int(regard[who])
	for id in data.read:
		read[id] = true
	tracked = data.tracked if quests.has(data.tracked) else ""
	if trial or not ok:
		quests = kept[0]
		flags = kept[1]
		marks = kept[2]
		reputation = kept[3]
		regard = kept[4]
		order = kept[5]
		read = kept[6]
		tracked = kept[7]
	return ok


func restore(data, history: Array) -> void:
	if replay(data if data!=null else {"order":history,"marks":["old_save"],"regard":{},"read":[],"tracked":""},false):
		reconcile_opening_pilot()
	fired.emit("restored")
