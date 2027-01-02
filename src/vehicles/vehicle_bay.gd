extends RefCounted

const FleetChoice=preload("res://vehicles/owner_fleet_choice.gd")

var car
var game
var terminal: StaticBody3D
var screen := ""
var cursor := 0
var owner_offer: Dictionary={}


func _init(vehicle) -> void:
	car = vehicle
	game = car.game
	var mesh := BoxMesh.new()
	mesh.size = Vector3(.68,1.28,.52)
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	game.get_parent().spawn("VehicleBay",car.HOME+Vector3(1.5,.64,-3),mesh,Color("ac7a2f"),shape)
	terminal = game.get_parent().get_node("VehicleBay")
	if Visuals.mount(terminal,{"mesh_path":"res://archive/prop/vehicle_terminal.gltf"}):
		terminal.get_node("Mesh").hide()
	else:
		game.yard.block(terminal,Vector3(.54,.34,.56),Vector3.UP*.35,Color("24454a"))


func near() -> bool:
	return not car.driving and car.position.distance_to(terminal.position)<7 and game.player.position.distance_to(terminal.position)<4


func refresh() -> void:
	var steel := Color("464748")
	for slot in car.mounts:
		var socket: Node3D = car.sockets[slot]
		for old in socket.get_children():
			if old.name!=&"Tip" and old.has_meta("mod"):
				old.free()
		var id: String = car.mounts[slot]
		if slot=="roof_mount":
			# The authored gun belongs to the machine guns. Rockets bring their own box.
			for part in car.body.gun_parts:
				part.visible = id in ["yard_mg","heavy_mg","auto_turret"]
			if id in ["yard_mg","heavy_mg","auto_turret"] and car.body.gun_parts:
				continue
		if not id:
			continue
		var kit := Visuals.pivot(socket,"Mod")
		kit.set_meta("mod",id)
		if Visuals.mount(kit,car.mods[id]):
			continue
		match slot:
			"chassis_armor":
				for x in [-1.04,1.04]:
					game.yard.block(kit,Vector3(.07,.58,1.9),Vector3.RIGHT*x,steel)
			"bumper_mount":
				game.yard.block(kit,Vector3(2.02,.34,.14),Vector3.ZERO,steel)
				for i in range(-3,4):
					game.yard.block(kit,Vector3(.09,.09,.42),Vector3(i*.27,0,.24),Color("8b5531"))
			_:
				var count := 1
				if id=="rocket_pod":
					count = 4
				elif id in ["auto_turret","twin_smg"]:
					count = 2
				game.yard.block(kit,Vector3(.5,.28,.49),Vector3.ZERO,steel)
				for i in count:
					var size := .16 if count==4 else .085
					game.yard.block(kit,Vector3(size,size,1.1),Vector3((i-(count-1)*.5)*.2,0,.46),Color("292629"))


func transfer(id: String, amount: int) -> bool:
	if game.player.position.distance_to(car.position)>4.6 or amount==0 or absi(amount)>99999:
		return false
	if not game.bag.accepts({id:-amount}) or not car.trunk.accepts({id:amount}):
		return false
	game.bag.exchange({id:-amount})
	car.trunk.exchange({id:amount})
	return true


func open(kind: String) -> void:
	screen = kind
	owner_offer={}
	if screen=="mounts" and game.watch!=null and game.convoy.active() and ("truck" in game.convoy.fixed) and car.owner_variant_marker.is_empty() and near() and not game.yard.defense.active:
		owner_offer=FleetChoice.offer()
	cursor = posmod(cursor,game.bag.catalog.size() if screen=="trunk" else car.mods.size())
	game.modal = "VEHICLE BAY / "+screen


func input_key(key: int) -> void:
	if key==KEY_H and screen in ["mounts","trunk"]:
		# A real persisted receiver preference, separate from volume.
		# With no installed broadcast recording, it stays honestly silent.
		GameSettings.nudge(game,"radio_receiver",1)
		return
	if key==KEY_ESCAPE:
		owner_offer={}
		screen = ""
		game.modal = ""
		return
	if key==KEY_V and screen=="mounts" and (not owner_offer.is_empty() or FleetChoice.test_mode() and OS.get_environment("LONESTAR_OWNER_FLEET")=="1"):
		var queued: bool=FleetChoice.queue_offered_bay(game,owner_offer) if not owner_offer.is_empty() else FleetChoice.queue_preconfigured_bay(game)
		owner_offer={}
		screen=""
		game.modal=""
		game.notify("Owner vehicle selected. Return to title and Continue this repaired checkpoint." if queued else "Owner vehicle unavailable or checkpoint not safe to change.")
		return
	if key==KEY_R:
		car.repair()
	elif key in [KEY_DOWN,KEY_UP]:
		cursor += 1 if key==KEY_DOWN else -1
	elif screen=="trunk" and key in [KEY_F,KEY_G]:
		transfer(game.bag.catalog.keys()[cursor],1 if key==KEY_F else -1)
	elif screen=="mounts" and key in [KEY_ENTER,KEY_X]:
		var id: String = car.mods.keys()[cursor]
		car.install_vehicle_mod(car.mods[id].slot,id if key==KEY_ENTER else "")
	open(screen)


func snapshot() -> Dictionary:
	var p: Vector3 = car.position.snappedf(.001)
	var r: Vector3 = car.rotation.snappedf(.0001)
	var data: Dictionary={"pose":[p.x,p.y,p.z,r.x,r.y,r.z],"hp":car.hp,"trunk":SaveManager.rows(car.trunk),"mounts":car.mounts.duplicate()}
	if not car.owner_variant_marker.is_empty():
		data.owner_variant=car.owner_variant_marker.duplicate(true)
	return data


func valid(data, progress) -> bool:
	if car.variant_start_failed:
		return false
	if data==null:
		return car.owner_variant_marker.is_empty()
	var keys: Array=["pose","hp","trunk","mounts"]
	if data is Dictionary and data.has("owner_variant"):
		keys.append("owner_variant")
		if not FleetChoice.marker_valid(data.owner_variant) or car.owner_variant_marker!=data.owner_variant:
			return false
	elif not car.owner_variant_marker.is_empty() and not car.allow_legacy_variant_load:
		return false
	if not SaveManager.exact(data,keys) or not SaveManager.exact(data.mounts,car.mounts.keys()):
		return false
	if not data.pose is Array or data.pose.size()!=6:
		return false
	for value in data.pose:
		if not (value is float or value is int) or not is_finite(value) or abs(value)>14200:
			return false
	if abs(data.pose[0])>2500 or abs(data.pose[1])>50 or data.pose[2]>400:
		return false
	for slot in car.mounts:
		var id = data.mounts[slot]
		if id!="" and (not car.mods.has(id) or car.mods[id].slot!=slot):
			return false
	var maximum: int = 160+progress.bonus("hull")+(80 if data.mounts.chassis_armor else 0)
	return SaveManager.integer(data.hp,0,maximum) and SaveManager.inventory(data.trunk,game.bag.catalog)!=null


func restore(data) -> void:
	# Only the first explicit repaired legacy checkpoint may seed a new
	# selected owner model. Later ordinary F5/F9 must bind exact marker.
	car.allow_legacy_variant_load=false
	screen = ""
	if car.driving:
		car.leave(game.player.position)
	if data==null:
		data = {"pose":[car.HOME.x,car.HOME.y,car.HOME.z,0,car.HOME_YAW,0],"hp":160,"trunk":[],"mounts":{}}
		for key in car.mounts:
			data.mounts[key] = ""
	car.mounts = data.mounts.duplicate()
	# Trucks saved before the starter gun existed get theirs now.
	if not car.mounts.roof_mount:
		car.mounts.roof_mount = car.STARTER
	car.hp = int(data.hp)
	car.trunk = SaveManager.inventory(data.trunk,game.bag.catalog)
	car.cooldown = {"roof_mount":0,"hood_mount":0}
	car.impact_wait = 0
	car.guns.reset()
	car.lob.clear()
	car.boost.reset()
	car.boost.meter = 1.0
	car.wreck.reset()
	car.restored.emit()
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	var p = data.pose
	car.position = Vector3(p[0],p[1],p[2])
	car.rotation = Vector3(p[3],p[4],p[5])
	car.settle()
	car.body.snap()
	car.seat = car.transform
	car.landed = 3
	refresh()
