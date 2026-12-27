extends Node

const Dispatch = preload("res://campaign/operations.gd")
var game
var quests: Dictionary
var dialogue: Dictionary
var rivals := {}
var tracked := "throttle"
var day := 1
var clock := 0.
var current := {}
var marker := Marker3D.new()
var prompt := ""
var speaking := false
var ops := Dispatch.new()
var caption := ""
var refresh := 0.


func _ready() -> void:
	game = get_parent()
	quests = game.data("quests/campaign")
	dialogue = game.data("dialogue/campaign")
	for pair in game.data("factions/rivalries").pairs:
		rivals[pair[0]] = pair[1]
		rivals[pair[1]] = pair[0]
	ops.setup(self)
	game.corridor.sectors.instantiated.connect(retire_proxy)
	add_child(marker)
	update_step()


func retire_proxy(_id: String,part: Node3D) -> void:
	if part.get_meta("asset_tag","")=="npc.hephaestus":
		part.hide()
		part.collision_layer = 0


func has(flag: String) -> bool:
	return game.saves.deltas.sectors.get("boneyard",{}).has(flag)


func record(flag: String) -> void:
	game.saves.deltas.record("boneyard",flag,{"kind":"opened"})


func locked(id: String) -> String:
	if rivals.has(id) and has(quests[rivals[id]].steps[0].flag):
		return "Rival pact signed"
	if id=="pens" and has("vow"):
		return "Rival pact signed"
	var requirement: String = quests[id].requires
	if requirement and not has("done_"+requirement):
		return "Finish "+quests[requirement].title
	return ""


func next_step(id: String) -> Dictionary:
	for row in quests[id].steps:
		if not has(row.flag):
			return row
	return {}


func goal(row: Dictionary) -> String:
	if row.is_empty():
		return "Complete"
	if row.flag=="module" and not has("ordination") and not has("invoice"):
		if has("route_1"):
			return "Track Rite of Ignition to obtain clearance"
		if has("route_2"):
			return "Track Hostile Takeover for a service order"
		return "Defeat the Poseidon control guards"
	return row.goal


func journal(index: int) -> PackedStringArray:
	var id: String = quests.keys()[index]
	var lines := PackedStringArray(["Day %d / 60    •    Sieges %d / 12    •    %d / 13"%[day,game.yard.defense.completed,index+1]])
	for i in range(maxi(0,index-2),mini(quests.size(),index+3)):
		var key: String = quests.keys()[i]
		var state := "✓ " if has("done_"+key) else ("× " if locked(key) else "")
		lines.append(("› " if key==id else "   ")+state+quests[key].title+("   ◈" if key==tracked else ""))
	var reason := locked(id)
	lines.append(reason if reason else goal(next_step(id)))
	if id=="switch" and has("ending"):
		lines.append(ending_text())
	if id=="pens" and has("families"):
		lines.append(["Mireles controls the clinics","Harkins controls the armory","Navarro controls the pens","Cold Peace secured"][choice("families")-1])
	lines.append("↑ ↓   Browse     Enter   Track     K   Act at marker")
	return lines


func ending_text() -> String:
	return ["CALIX erased. The Horde loses its orders.","CALIX severed. The passenger lists survive.","CALIX answers to Eden. The Horde stands down."][choice("ending")-1]


func choice(flag: String) -> int:
	for i in range(1,5):
		if has(flag+"_"+str(i)):
			return i
	return 1


func track(index: int) -> void:
	var id: String = quests.keys()[index]
	if locked(id) or has("done_"+id):
		return
	tracked = id
	update_step()


func where(row: Dictionary) -> Vector3:
	var p: Array = row.pos
	if row.site=="road":
		return game.corridor.roads[0].drape(Vector3(p[0],0,p[2]))+game.corridor.position
	return game.corridor.sectors.location(row.site,p)


func update_step() -> void:
	prompt = ""
	current = next_step(tracked)
	if current.is_empty() or locked(tracked):
		caption = ""
		return
	marker.position = where(current)
	caption = current.flag.capitalize()
	if current.mode=="race":
		ops.gate = 0


func restore(value: int) -> void:
	# Pre-campaign saves already provided a working vehicle.
	if not has("campaign_v1"):
		for key in ["ambush","randy_awake","buggy","done_throttle","campaign_v1"]:
			record(key)
		game.hub.sync(game)
	day = value
	clock = 0
	ops.reset()
	speaking = false
	tracked = "throttle"
	for id in quests:
		if has("track_"+id):
			tracked = id
	if has("done_"+tracked) or locked(tracked):
		tracked = first_open()
	update_step()


func first_open() -> String:
	for id in quests:
		if not has("done_"+id) and not locked(id):
			return id
	return "switch"


func grant(items: Dictionary) -> void:
	for key in items:
		var amount := mini(int(items[key]),game.bag.limit(key)-game.bag.count(key))
		if amount>0:
			game.bag.exchange({key:amount})


func advance(flag: String,answer := 0) -> void:
	if answer:
		record(flag+"_"+str(answer))
	record(flag)
	if flag=="contract" and answer==2:
		grant({"caps":25})
	if flag=="hijack":
		game.car.mounts.roof_mount = "heavy_mg"
		game.car.bay.refresh()
	if flag=="families":
		grant([{"food":8,"water":6},{"ammo":80},{"caps":100},{"caps":55,"food":5}][answer-1])
	if flag=="reactor":
		game.ticket.pilot.visible = true
	if flag=="ordination" and has("intel"):
		record("module")
	if flag=="ending":
		record("siege")
	if flag=="route":
		if has("ordination"):
			record("module")
		elif answer<3 and not has("invoice"):
			tracked = "ordo" if answer==1 else "wattz"
	if flag=="overlord" and not game.yard.defense.active:
		record("raid_overlord_0")
	if flag=="buggy":
		game.spawn_car()
		game.car.hp = game.car.max_hull()
	if flag=="deliverance":
		ops.flame = true
	game.progress.gain(25)
	grant({"ammo":10})
	var text := "Objective complete   /   +25 XP"
	for id in quests:
		if has("done_"+id) or locked(id) or not next_step(id).is_empty():
			continue
		record("done_"+id)
		grant(quests[id].reward)
		game.progress.gain(75)
		text = quests[id].title+"   /   Complete"
	if has("done_"+tracked) or locked(tracked):
		tracked = first_open()
	update_step()
	game.notify(ending_text() if flag=="ending" else text)


func talk() -> void:
	if not prompt or game.modal or game.hp<=0 or game.car.driving:
		return
	var row: Dictionary = dialogue[current.flag]
	var lines := PackedStringArray([row.speaker.to_upper(),"",row.text,""])
	for i in row.choices.size():
		lines.append("%d    %s"%[i+1,row.choices[i]])
	lines.append("Esc    Leave")
	game.modal = "\n".join(lines)
	speaking = true
	game.player.set_paused(true)


func answer(key: int) -> void:
	var index := key-KEY_0
	var flag: String = current.flag
	if key!=KEY_ESCAPE and (index<1 or index>dialogue[flag].choices.size()):
		return
	speaking = false
	game.modal = ""
	game.player.set_paused(false)
	if key==KEY_ESCAPE:
		return
	if flag=="buggy" and index==1 and not game.bag.exchange({"metal_scrap":-4,"rubber":-1}):
		game.notify("Need 4 metal and 1 rubber, or salvage the convoy")
		return
	if flag=="ending" and index==3 and not has("backdoor"):
		game.notify("Finish Roots in the Mainframe to hijack CALIX")
		return
	if flag=="route" and ((index==1 and has("contract")) or (index==2 and has("oath"))):
		game.notify("Your existing pact bars that route")
		return
	advance(flag,index)


func _physics_process(dt: float) -> void:
	if game.hp<=0 or game.modal:
		return
	var defense = game.yard.defense
	if not defense.active and not has("ending") and day<60:
		clock += dt
		if clock>=120 and day<(defense.completed+1)*5:
			day += 1
			clock = 0
	if not defense.active and not has("ending") and day>defense.completed*5 and day%5==0 and game.player.position.length()<60:
		defense.start_wave()
	ops.update(dt)
	refresh -= dt
	if refresh>0:
		return
	refresh = .18
	prompt = ""
	if current.is_empty():
		return
	if current.flag=="module" and has("ordination"):
		advance("module")
		return
	if has(current.flag):
		advance(current.flag)
		return
	if current.mode=="door":
		for id in game.saves.deltas.sectors.get("dealey",{}):
			if "corporate_vault" in id:
				advance("vault")
				return
	var dist: float = marker.position.distance_to(game.player.position)
	if current.mode=="fight" or (current.mode=="module" and not has("ordination") and not has("invoice")):
		ops.engage(current.flag,dist)
	elif current.mode=="drive" and game.car.driving and dist<24:
		advance(current.flag)
	elif current.mode in ["talk","module"] and dist<5.5 and not game.car.driving:
		prompt = "K    "+goal(current)
