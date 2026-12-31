extends RefCounted

# Plays act one from the first page to the last, by three different roads, saving and loading at every step.
const Talk = preload("res://tests/talker.gd")
static var game
static var check: Callable
static var steps := 0


static func run(session, tell: Callable) -> void:
	game = session
	check = tell
	var before: String = JSON.stringify(game.saves.snapshot())
	books()
	lore()
	legacy_pilot_save()
	await places()
	await guards()
	await act("held",{"power":"Clinic first","spill":"[10 Caps]","name":"Put it on the board","call":"","first":"Palo Pinto first","end":"We don't give him a drop"})
	await act("sent",{"power":"Freight","spill":"","name":"Lock it in your drawer","call":"I'm the one who's coming","first":"The yard first","end":"Send the tanker away sealed"})
	await act("relieved",{"power":"[6 Circuitry]","spill":"","turn":true,"name":"We write them","call":"[Forged order]","first":"same page","end":"I'll go out and relieve him","sides":true})
	game.saves.restore(before)
	game.modal = ""


# Every file reads, and every way out of every page goes somewhere.
static func books() -> void:
	var bad := []
	for file in DirAccess.get_files_at(game.content("story/talk")):
		var id: String = file.get_basename()
		var book: DialogueResource = game.conversation.open_book(id)
		if not book or book.lines.is_empty():
			bad.append(id)
			continue
		for line in FileAccess.get_file_as_string(game.content("story/talk/"+file)).split("\n"):
			var speech: String = line.strip_edges()
			if speech.length()>330:
				bad.append("%s: too long to say in one breath: %s" % [id,speech.left(40)])
			for word in ["can(\"","apply(\""]:
				var at := speech.find(word)
				if at>=0 and not game.story.owners.has(speech.substr(at+word.length()).get_slice("\"",0)):
					bad.append("%s: %s" % [id,speech])
	for row in game.people.cast:
		var page: Array = row.get("talk",[row.id,"start"])
		var book: DialogueResource = game.conversation.open_book(page[0])
		if not book or not book.titles.has(page[1]):
			bad.append("nothing to say: "+row.id)
	check.call(bad.is_empty(),"every conversation reads "+str(bad))


# docs/WORLD_BIBLE.md decides who the enemy is. The Horde has no trains. It wants the FEV tanker in the shed.
static func lore() -> void:
	var text := ""
	for file in ["pages","quests","fixtures","cast"]:
		text += FileAccess.get_file_as_string(game.content("story/%s.json" % file))
	for file in DirAccess.get_files_at(game.content("story/talk")):
		if file.ends_with(".dialogue"):
			text += FileAccess.get_file_as_string(game.content("story/talk/"+file))
	var bad := []
	for word in ["The Conductor","Conductor:","laying rail","new rail","timetable for","sell the timetable","wants No. 6","ispatcher","Gandy","All aboard"]:
		if word in text:
			bad.append(word)
	check.call(bad.is_empty() and "Overlord Hephaestus" in text and "Ironhide Horde" in text and "Crucible" in text and "F.E.V." in text and "Randy" in text and "stationary" in text and "I run this yard" not in text,"the story keeps to the World Bible "+str(bad))
	game.fixtures.refresh()
	check.call(game.fixtures.here.has("fev_tanker"),"the FEV tanker stands in the shed")


# A historical save could reach the report before repairing Randy. Replaying
# that exact order must remain legal, without granting anything in live state.
static func legacy_pilot_save() -> void:
	var old := {"order":["t_followed","pilot_accept","t_met","pilot_tag_found","pilot_clinic","t_lit","randy_inspect","randy_reactivate"],"marks":["met_ticket","tag_read"],"regard":{},"read":[],"tracked":"act1_timetable"}
	var before: String = JSON.stringify(game.story.snapshot())
	var stock_before: Dictionary = game.bag.stock.duplicate()
	var convoy_before: Dictionary = game.convoy.snapshot()
	check.call(game.story.valid(old) and JSON.stringify(game.story.snapshot())==before,"historical paper-before-Randy save remains valid without changing live state")
	# Use the existing full game save as a valid envelope, with canonical signed
	# Day2 profile and exact historical pilot edge/flag sequence. No live state writes.
	var doc: Dictionary = game.saves.snapshot()
	var convoy := ConvoyState.new()
	convoy.profile = ConvoyState.DEFAULT.duplicate()
	convoy.profile.job = 1
	convoy.day = 2
	convoy.heard = ["nettie"]
	convoy.route = "nettie"
	var signed_story := old.duplicate(true)
	signed_story.marks += ["first_watch","origin_settlers","was_driver","met_vance"]
	signed_story.order = ["t_followed","pilot_accept","t_met","pilot_tag_found"]
	doc.day = 2
	doc.runtime.convoy = convoy.snapshot()
	doc.runtime.story = signed_story
	doc.runtime.history = ["pilot_accept","pilot_tag_found"]
	doc.runtime.flags = {"pilot_light_job_taken":true,"locomotive6_status_reported":true}
	var preflight = preload("res://gameplay/save_preflight.gd")
	var old_unrepaired: Dictionary = preflight.prepare(game,JSON.stringify(doc),false,false)
	check.call(not old_unrepaired.is_empty() and old_unrepaired.convoy.active() and "randy" not in old_unrepaired.convoy.fixed,"old signed report before Randy repair is valid, no new charge")
	convoy.fixed = ["randy"]
	doc.runtime.convoy = convoy.snapshot()
	signed_story.order = old.order.duplicate()
	doc.runtime.history = ["pilot_accept","pilot_tag_found","pilot_clinic"]
	doc.runtime.flags = {"pilot_light_job_taken":true,"locomotive6_status_reported":true,"pilot_light_resolved":true,"clinic_priority_promised":true}
	var old_repaired: Dictionary = preflight.prepare(game,JSON.stringify(doc),false,false)
	check.call(not old_repaired.is_empty() and "randy" in old_repaired.convoy.fixed,"old signed repair after clinic choice is valid without replay charge")
	var bad: Dictionary = doc.duplicate(true)
	bad.runtime.story.marks.erase("was_driver")
	check.call(preflight.prepare(game,JSON.stringify(bad),false,false).is_empty(),"old signed replay still rejects mismatched signed class marks")
	check.call(JSON.stringify(game.story.snapshot())==before and game.bag.stock==stock_before and game.convoy.snapshot()==convoy_before,"disposable legacy signed preflight does not mutate live story, stock or convoy")


# Nobody stands inside a wall, and nobody has to walk through one.
static func places() -> void:
	await game.get_tree().physics_frame
	var bad := []
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = CapsuleShape3D.new()
	probe.shape.radius = .28
	probe.shape.height = 1.3
	probe.exclude = [game.player.get_rid(),game.car.get_rid()]
	for row in game.people.cast:
		var spots: Array = row.spots+([row.raid] if row.has("raid") else [])+([row.stand] if row.has("stand") else [])
		for i in spots.size():
			var a := Vector3(spots[i].at[0],0,spots[i].at[1])
			var b := Vector3(spots[(i+1)%row.spots.size()].at[0],0,spots[(i+1)%row.spots.size()].at[1])
			if absf(a.z)>400:
				continue
			for n in 9:
				var at := a.lerp(b,n/8.0) if spots.size()>1 else a
				var high: float = 0.0 if absf(at.x)<60 and absf(at.z)<60 else game.town.streets.height(at.x,at.z)
				probe.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*(high+1.1))
				for hit in game.get_world_3d().direct_space_state.intersect_shape(probe,4):
					if hit.collider.name!=&"Bench" and not hit.collider is Person and not hit.collider.has_meta("plot"):
						bad.append("%s %d@%.1f,%.1f %s" % [row.id,i,at.x,at.z,hit.collider.name])
	check.call(bad.is_empty(),"people stand and walk in the clear (%d) %s" % [bad.size(),str(bad.slice(0,14))])


static func refreshed() -> bool:
	game.fixtures.refresh()
	return true


static func fresh() -> void:
	game.ticket.close()
	game.hp = 100
	game.story.restore({"order":[],"marks":[],"regard":{},"read":[],"tracked":""},[])
	game.bag.stock = {"caps":60,"metal_scrap":120,"wood_scrap":60,"circuitry":9,"rubber":6,"food":4,"water":2,"ammo":60}
	game.director.resume()
	game.yard.defense.completed = 0
	game.director.acting = true
	game.people.refresh()
	game.fixtures.refresh()


# Save, spoil it, load, and see that the story is where it was.
static func kept(step: String) -> void:
	steps += 1
	var at: String = game.story.quests["act1_timetable"].stage
	var text: String = JSON.stringify(game.saves.snapshot())
	var want: String = JSON.stringify(game.story.snapshot())
	game.story.blank()
	var ok: bool = game.saves.restore(text)
	game.director.acting = true
	game.people.refresh()
	game.fixtures.refresh()
	check.call(ok and JSON.stringify(game.story.snapshot())==want and game.story.at("act1_timetable",at),"save and load at "+step)


# The people with rifles are worth having.
static func guards() -> void:
	fresh()
	game.story.mark("temple_stands")
	game.people.refresh()
	game.player.position = Vector3(0,.003,-12)
	game.people.hits = 0
	game.people.armed = true
	game.yard.defense.start_custom([{"enemy_id":"ghoul","count":2}],["Front gate"],"drill")
	for i in 1500:
		await game.get_tree().physics_frame
		game.hp = 100
		if game.people.hits or not game.yard.defense.active:
			break
	for enemy in game.yard.defense.attackers.duplicate():
		if is_instance_valid(enemy) and game.targets.has(enemy):
			game.hurt(enemy,9999)
	await game.get_tree().physics_frame
	await game.get_tree().physics_frame
	game.people.armed = false
	check.call(game.people.hits>0,"defenders on the ground shoot back")


static func survive(id: String) -> bool:
	if not game.yard.defense.active:
		return false
	for i in 900:
		game.hp = 100
		for enemy in game.yard.defense.attackers.duplicate():
			if is_instance_valid(enemy) and game.targets.has(enemy):
				game.hurt(enemy,9999)
		await game.get_tree().physics_frame
		if game.story.has(id):
			await game.get_tree().physics_frame
			return true
	return false


static func act(ending: String, way: Dictionary) -> void:
	var story: Story = game.story
	fresh()
	var ok := true
	game.director.raid("raid_prologue")
	ok = await survive("raid_prologue") and story.at("act1_timetable","meet")
	kept("the first fight")
	ok = Talk.with(game,"ticket",["Soldiers." if ending=="held" else ("Settlers." if ending=="sent" else "Religious."),"Randy check No. 6"]) and ok
	var origin := "origin_soldiers" if ending=="held" else ("origin_settlers" if ending=="sent" else "origin_religious")
	var legacy := "gunhand" if ending=="held" else ("driver" if ending=="sent" else "medic")
	ok = story.has(origin) and story.was(legacy) and ["origin_soldiers","origin_settlers","origin_religious"].filter(story.has).size()==1 and ok
	var pre_order := story.order.duplicate()
	var pre_stock: Dictionary = game.bag.stock.duplicate()
	ok = game.ticket.engine_redirect() and not story.apply("pilot_tag_found") and not game.fixtures.use("no6_tag") and story.at("act1_pilot_light","inspect") and story.order==pre_order and game.bag.stock==pre_stock and not game.modal and ok
	story.fire("tag_read")
	ok = story.at("act1_pilot_light","inspect") and story.order==pre_order and game.bag.stock==pre_stock and not story.has("tag_read") and not story.has("randy_diagnosed") and ok
	var circuitry:int = game.bag.count("circuitry")
	ok = story.apply("randy_inspect") and story.apply("randy_reactivate") and game.bag.count("circuitry")==circuitry-3 and story.engine_diagnostic_ready() and ok
	var repaired_stock: Dictionary = game.bag.stock.duplicate()
	var repaired_order := story.order.duplicate()
	ok = game.ticket.engine_redirect() and not story.apply("pilot_tag_found") and not game.ticket.randy_diagnostic(null) and story.order==repaired_order and game.bag.stock==repaired_stock and not story.has("tag_read") and ok
	ok = story.diagnose_engine() and story.has("randy_diagnosed") and story.has("tag_read") and story.order.count("pilot_tag_found")==1 and not story.diagnose_engine() and not game.ticket.randy_diagnostic(null) and game.bag.stock==repaired_stock and ok
	kept("Randy's diagnostic")
	ok = Talk.with(game,"ticket",["The report says",way.power]) and story.at("act1_timetable","build") and ok
	story.fire("built")
	ok = Talk.with(game,"deacon",["Ring it"]) and await survive("raid_640") and story.at("act1_timetable","waybill") and ok
	kept("the 6:40")
	ok = Talk.with(game,"dealer",["off a dead raider","ask at the depot"]) and ok
	ok = game.story.goals().size()>0 and ok
	if way.spill:
		ok = Talk.with(game,"cass",["waybill",way.spill]) and ok
	else:
		game.fixtures.refresh()
		ok = game.fixtures.here.has("depot_ledger") and game.fixtures.use("depot_ledger") and ok
		game.ticket.close()
	ok = Talk.with(game,"teel",["Star-shaped","Where is she","[Religious]" if way.has("turn") else "take this back"]) and story.at("act1_brazos_rumors","weigh") and ok
	kept("Teel")
	ok = Talk.with(game,"dealer",["selling our watch list",way.name]) and story.at("act1_timetable","second_bell") and ok
	ok = game.director.ring() and await survive("raid_915") and story.at("act1_timetable","scout") and ok
	kept("the 9:15")
	if way.has("sides"):
		await errands()
	ok = Talk.with(game,"jo",["What did you see","I'll read it"]) and refreshed() and game.fixtures.use("outbound_register") and story.at("act1_ranch_scout","road") and ok
	game.ticket.close()
	story.mark("camp_up")
	game.fixtures.refresh()
	ok = game.story.goals().size()>0 and ok
	kept("the road")
	if way.call:
		game.fixtures.use("call_box")
		if "Forged" not in way.call:
			ok = Talk.says(game,"This is the office") and ok
		ok = Talk.says(game,way.call) and ok
		Talk.listen(game)
		game.ticket.close()
	story.fire("reached_milepost")
	story.mark("camp_quiet")
	game.fixtures.refresh()
	ok = game.fixtures.use("camp_pen") and story.at("act1_ranch_scout","report") and ok
	game.ticket.close()
	story.mark("convoy_home")
	game.people.refresh()
	kept("Milepost 9")
	ok = Talk.with(game,"jo",["Ten of ours",way.first]) and story.at("act1_timetable","last_call") and ok
	kept("last call")
	ok = Talk.with(game,"ticket",["About the tanker",way.end]+(["Keep it away from him","It's said"] if ending=="sent" else [])) and ok
	if ending=="sent":
		game.player.position = Vector3(-1.95,.003,-14)
		game.player.rotation.y = -PI/2
		game.player.camera.rotation.x = 0
		await game.get_tree().physics_frame
		ok = not game.director.ring() and game.interact() and story.has("governor_fitted") and ok
	kept("the plan")
	ok = game.director.ring() and ok
	if ending=="relieved":
		game.people.refresh()
		ok = Talk.with(game,"conductor",["I'm your relief","quartermaster shut it","It got in","I have the watch"]) and story.has("wendell_relieved") and ok
		game.director.raid("raid_410")
	ok = await survive("raid_410") and ok
	game.director.cues.clear()
	var reactor_before := reactor_state()
	game.director.finale()
	if ending=="sent":
		# The tanker handoff must not drive away or hide the canonical stationary reactor.
		for i in 3000:
			await game.get_tree().physics_frame
			if game.news.reading():
				break
		ok = reactor_before.size()==2 and reactor_state()==reactor_before and not game.fixtures.here.has("fev_tanker") and ok

	ok = game.news.reading() and story.at("act1_timetable",ending) and story.has("act1_complete") and ok
	for i in 20:
		game.news.turn = 9
		if game.news.reading():
			game.news.next_page()
	kept("the end")
	if ending=="sent":
		ok = reactor_state()==reactor_before and not game.fixtures.here.has("fev_tanker") and ok
	check.call(ok and not game.news.reading(),"act one ends "+ending)
	if ending=="held":
		ok = game.director.ring() and await survive("raid_after")
		var before: int = game.yard.defense.completed
		ok = ok and game.director.ring() and await survive("raid_endless") and game.yard.defense.completed==before+1
		check.call(ok,"raids keep coming, and growing, after the act")


# Exact stationary source identity, visual state and collider state at the end and after load.
static func reactor_state() -> Array:
	var rows := []
	for id: String in ["Locomotive6","BoilerValves"]:
		var body: Node3D = game.get_parent().get_node_or_null(id)
		if not body or not body.visible:
			return []
		var shape_rows := []
		for col: CollisionShape3D in body.find_children("*","CollisionShape3D",true,false):
			shape_rows.append([col.get_instance_id(),col.shape.get_instance_id(),col.global_transform,col.disabled])
		rows.append([body.get_instance_id(),body.global_transform,body.visible,shape_rows])
	return rows


# Every side job, one way each.
static func errands() -> void:
	var story: Story = game.story
	game.bag.stock = {"caps":120,"metal_scrap":60,"wood_scrap":60,"circuitry":8,"rubber":6,"food":4,"water":2,"ammo":60}
	var ok := Talk.with(game,"vance",["What do you need","fetch it"])
	game.fixtures.refresh()
	ok = game.fixtures.use("medical_case") and ok
	game.ticket.close()
	ok = Talk.with(game,"vance",["got your case","[Religious]"]) and story.has("clinic_stocked") and ok
	ok = Talk.with(game,"mabel",["hit someone","have a look"]) and ok
	story.hear("locker_cleared")
	game.people.refresh()
	ok = Talk.with(game,"abernathy",["have to tell her"]) and ok
	ok = Talk.with(game,"mabel",["your brisket","[Temple friend]" if story.rep("temple")>=1 else "Skitters"]) and story.finished("side_house_special") and ok
	ok = Talk.with(game,"hollis",["put the yard on the air","find the boards"]) and Talk.with(game,"hollis",["Four boards"]) and ok
	game.fixtures.refresh()
	ok = game.fixtures.use("radio_mast") and ok
	game.ticket.close()
	ok = Talk.with(game,"hollis",["mast's live","Play the record"]) and ok
	ok = Talk.with(game,"ticket",["in the tanker","didn't send an army","does he want with it"]) and story.has("tanker_told") and ok
	ok = Talk.with(game,"ticket",["knew that voice","polite about it"]) and ok
	ok = Talk.with(game,"lottie",["holding a room","still on shift"]) and story.has("knows_wendell") and ok
	ok = Talk.with(game,"ticket",["Tell me about Wendell","full of people"]) and story.has("ticket_told") and ok
	kept("the errands")
	check.call(ok,"every errand can be done")
