class_name Interact
extends RefCounted

# What the thing in front of the player is called, and what happens when they use it.
var game
const RandyInteraction = preload("res://gameplay/randy_interaction.gd")


func _init(session) -> void:
	game = session


func engine_target(body) -> bool:
	return body!=null and body.name in [&"Locomotive6",&"BoilerValves"] and game.ticket.quest.stage=="inspect" and (game.watch==null or (game.convoy.active() and not game.watch.busy()))


# Shared by First Watch before its broad camp cone. Never call focus()/use()
# from this pure query, so the two normal input paths cannot recurse.
func diagnostic_hint(body = null) -> String:
	if game.car.driving or game.hp<=0 or game.modal or game.yard.selected>=0:
		return ""
	var struck = game.aim(3.5) if body==null else body
	if engine_target(struck):
		return game.ticket.engine_hint()
	if RandyInteraction.diagnostic_target(game,struck):
		return RandyInteraction.hint(game)
	return ""


# A direct narrow action, never the generic Watch/Interact dispatcher.
func diagnostic_action(body = null) -> bool:
	if game.car.driving or game.hp<=0 or game.modal or game.yard.selected>=0:
		return false
	var struck = game.aim(3.5) if body==null else body
	var engine := engine_target(struck)
	var randy := RandyInteraction.diagnostic_target(game,struck)
	if not engine and not randy:
		return false
	if game.yard.defense.active:
		game.notify("Clear the yard first.")
		return true
	return game.ticket.engine_redirect() if engine else RandyInteraction.use(game,struck)


func focus() -> String:
	if game.car.driving:
		return "Exit    C) Camera    Space) Handbrake"
	var body = game.aim(3.5)
	var diagnosis := diagnostic_hint(body)
	if not diagnosis.is_empty():
		return diagnosis
	# The optional First Watch owns its camp interactions; the ordinary campaign is unchanged.
	if game.watch != null:
		var prompt: String = game.watch.prompt()
		if not prompt.is_empty() or not game.convoy.active():
			return prompt
	var service = game.get_node_or_null("AfterstormServiceAccess")
	if is_instance_valid(service):
		var service_hint: String=service.hint(body)
		if not service_hint.is_empty():return service_hint
	if body and body.has_meta("san_antonio_resident"):
		return body.hint()
	if body and body.has_meta("san_antonio_note"):
		return body.get_meta("san_antonio_note")[0]
	if body and body.get_meta("piece","")=="boxcar_gate":
		return "Close boxcar gate" if body.get_meta("opened") else "Open boxcar gate"
	if body and body.get_meta("asset_tag","") in ["landmark.vault25_door","landmark.corporate_vault"]:
		return "Open vault"
	var wire: String = game.director.opening.wire_hint(body) if game.director and is_instance_valid(game.director.opening) else ""
	if wire:
		return wire
	if body and body.has_meta("shed_door"):
		var shed := ShedDoor.of(game)
		if is_instance_valid(shed):
			return shed.hint()
	if body and body.has_meta("climb"):
		return "Climb up" if body.get_meta("up") else "Climb down"
	var receiver: String = game.story.inez_dallas_receiver_hint(body)
	if not receiver.is_empty():
		return receiver
	var auction: String = game.story.inez_stockyards_files_hint(body)
	if not auction.is_empty():
		return auction
	if body and body.has_meta("resource_id"):
		return "Salvage "+body.get_meta("resource_id")
	if RandyInteraction.is_randy(body):
		if game.watch != null and game.convoy.active():
			return "Check Randy status" if "randy" in game.convoy.fixed else "Use the camp work order to repair Randy"
		return RandyInteraction.hint(game)
	if is_scarlet(body):
		return "Talk to Scarlet"
	if is_cutter(body):
		return "Talk to Cutter Rawls"
	if body and body.has_meta("asset_tag") and body.has_meta("label"):
		if body.get_meta("asset_tag")=="prop.reactor_core":
			return "Check "+body.get_meta("label")
	if body and body.has_meta("person"):
		return "Talk to "+casual(game.people.person_name(body.get_meta("person")))
	if body and body.has_meta("fixture"):
		return game.fixtures.hint(body.get_meta("fixture"))
	if body and body.has_meta("pickup"):
		return "Collect "+game.pad.items[body.get_meta("pickup")].name
	if body==game.car:
		return "Call for a tow    T) Repair" if game.car.wreck.offer() and game.car.hp==0 else "Drive    T) Trunk"
	if body==game.car.bay.terminal:
		return "Vehicle Bay"
	if body and body.has_meta("plot"):
		return game.plots.desk.hint(body.get_meta("plot"))
	if body==game.armory.bench:
		return "Modify weapon"
	if body and body.name in [&"Locomotive6",&"BoilerValves"]:
		if game.story.at("act1_timetable","send") and not game.story.has("governor_fitted"):
			return "Prepare the tanker departure interlock"
	# The longer ordinary ray must not offer a second payout for the camp ration chest.
	if body and body.name==&"SupplyLocker" and not game.convoy.active() and not game.looted.has("locker"):
		return "Loot supply locker"
	if game.player.position.distance_to(game.get_parent().get_node("Breach").position)<2.5 and not game.front:
		return "Preview I-20 exit"
	if is_instance_valid(game.town) and not game.town.service_sign_title(body).is_empty():
		return "Read service sign"
	return "Call for a tow" if game.car.wreck.offer() else ""


func use() -> bool:
	if game.yard.selected>=0 or game.hp==0 or game.modal:
		return false
	if not game.car.driving:
		var struck = game.aim(3.5)
		if not diagnostic_hint(struck).is_empty():
			return diagnostic_action(struck)
	if game.watch != null:
		if game.watch.use():
			return true
		if not game.convoy.active():
			return false
	var doing := focus()
	var body = game.aim(3.5)
	var service = game.get_node_or_null("AfterstormServiceAccess")
	if is_instance_valid(service) and service.owns(body):
		return service.use(body)
	if body and body.has_meta("san_antonio_resident"):
		return body.use(game)
	if body and body.has_meta("san_antonio_note"):
		game.modal = body.get_meta("san_antonio_note")[1]
		return true
	if body and body.get_meta("piece","")=="boxcar_gate":
		return game.yard.toggle_gate(body)
	if body and body.has_meta("shed_door"):
		var shed := ShedDoor.of(game)
		return shed.use() if is_instance_valid(shed) else false
	if body and body.has_meta("climb") and doing.begins_with("Climb "):
		return YardNests.climb(game,body)
	if doing=="Open vault":
		return game.saves.open_door(body)
	if doing in ["Take the wire","Wire up the gate gun"]:
		if not game.director or not is_instance_valid(game.director.opening) or game.director.opening.wire_hint(body)!=doing:
			return false
		game.yard.grid.wire_action()
		game.notify("Now the gun" if doing=="Take the wire" else "Gate gun live")
		return true
	if doing.begins_with("Salvage "):
		return game.saves.salvage(body)
	if RandyInteraction.is_randy(body):
		if game.watch != null and game.convoy.active():
			game.notify("Randy online" if "randy" in game.convoy.fixed else "Repair Randy through the camp work order.")
			return true
		return RandyInteraction.use(game,body)
	if doing.begins_with("Check "):
		game.notify("No. 6   ·   Brazos Boneyard   /   Reactor "+str(game.ticket.quest.stage)+"   /   Assaults held "+str(game.yard.defense.completed))
		return true
	if doing.begins_with("Collect "):
		return game.pad.collect(body.get_meta("pickup"))
	if doing=="Preview I-20 exit":
		if not game.progress.discovered:
			game.progress.discovered = true
			game.progress.gain(40)
		game.destination = game.data("zones/i20_corridor")
		game.notify("I-20 Corridor   ·   Route surveyed")
		return game.destination.has("player") and game.destination.has("boxes")
	if doing.begins_with("Talk to"):
		if game.yard.defense.active and Thumbs.in_yard(game):
			game.notify("Not during a raid")
			return false
		return talk(body)
	if body and body.has_meta("fixture"):
		return game.fixtures.use(body.get_meta("fixture"))
	if doing=="Read Last Coach dispatch":
		return game.story.read_inez_dallas_receiver(body)
	if doing=="Read Navarro auction files":
		return game.story.read_inez_stockyards_files(body)
	if doing=="Read service sign":
		return game.town.read_service_notice(body)
	if doing.begins_with("Call for a tow"):
		return game.car.wreck.call_tow()
	if body==game.car:
		return game.car.enter_vehicle()
	if body==game.car.bay.terminal:
		game.car.bay.open("mounts")
		return true
	if body and body.has_meta("plot"):
		return game.plots.desk.open(body.get_meta("plot"))
	if doing=="Modify weapon":
		game.armory.open()
		return true
	if doing=="Prepare the tanker departure interlock":
		game.story.mark("governor_fitted")
		game.notify("Interlock ready   ·   Ring the bell")
		return true
	if doing=="Loot supply locker" and game.bag.exchange({"ammo":12,"metal_scrap":8,"food":1}):
		game.looted["locker"] = true
		game.notify("+12 Ammo   +8 Metal   +1 Food")
		return true
	return false


# Some people share a book with others and have a page of their own in it.
func talk(body: Node3D) -> bool:
	if is_scarlet(body):
		return game.conversation.start("scarlet",body)
	if is_cutter(body):
		return game.conversation.start("cutter_rawls",body)
	var page: Array = body.spec.get("talk",[body.spec.id,"start"]) if body is Person else [body.get_meta("person"),"start"]
	return game.conversation.start(page[0],body,page[1])


# Scarlet is the fixed Eden resident, not Wren or a Roundhouse actor.
static func is_scarlet(body: Node) -> bool:
	return body != null and body.get_meta("asset_tag","")=="npc.scarlet" and body.get_meta("instance_id","")=="eden_scarlet_16"


# "Talk to a woman with a cart", but "Talk to Jo Baca".
static func casual(name: String) -> String:
	return name[0].to_lower()+name.substr(1) if name.get_slice(" ",0) in ["A","An","The"] else name


# Authored Comanche leader at Nuk-ee's, not Dutch or a regional model substitute.
static func is_cutter(body: Node) -> bool:
	return body is StaticBody3D and body.get_meta("asset_tag","")=="npc.cutter_rawls" and body.get_meta("instance_id","")=="nukees_cutter_rawls_130" and body.get_meta("sector_id","")=="nukees"
