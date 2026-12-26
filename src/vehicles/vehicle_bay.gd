extends RefCounted

var car
var game
var terminal: StaticBody3D
var screen := ""
var cursor := 0


func _init(vehicle) -> void:
	car = vehicle
	game = car.game
	var mesh := BoxMesh.new()
	mesh.size = Vector3(.68,1.28,.52)
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	game.get_parent().spawn("VehicleBay",Vector3(15.5,.64,15),mesh,Color("ac7a2f"),shape)
	terminal = game.get_parent().get_node("VehicleBay")
	game.yard.block(terminal,Vector3(.54,.34,.56),Vector3.UP*.35,Color("24454a"))


func near() -> bool:
	return not car.driving and car.position.distance_to(terminal.position)<6 and game.player.position.distance_to(terminal.position)<4


func refresh() -> void:
	var steel := Color("464748")
	for slot in car.mounts:
		var socket: Node3D = car.sockets[slot]
		for old in socket.get_children():
			old.free()
		var id: String = car.mounts[slot]
		if not id or Visuals.mount(socket,car.mods[id]):
			continue
		match slot:
			"chassis_armor":
				for x in [-.92,.92]:
					game.yard.block(socket,Vector3(.12,.65,3.74),Vector3.RIGHT*x,steel)
			"bumper_mount":
				game.yard.block(socket,Vector3(1.99,.45,.18),Vector3.ZERO,steel)
				for i in range(-3,4):
					game.yard.block(socket,Vector3(.09,.09,.47),Vector3(i*.27,0,.24),Color("8b5531"))
			_:
				var count := 1
				if id=="rocket_pod":
					count = 4
				elif id in ["auto_turret","twin_smg"]:
					count = 2
				game.yard.block(socket,Vector3(.6,.32,.49),Vector3.ZERO,steel)
				for i in count:
					var size := .16 if count==4 else .085
					game.yard.block(socket,Vector3(size,size,1.1),Vector3((i-(count-1)*.5)*.22,0,.46),Color("292629"))


func transfer(id: String, amount: int) -> bool:
	if game.player.position.distance_to(car.position)>4 or amount==0 or absi(amount)>99999:
		return false
	if not game.bag.accepts({id:-amount}) or not car.trunk.accepts({id:amount}):
		return false
	game.bag.exchange({id:-amount})
	car.trunk.exchange({id:amount})
	return true


func open(kind: String) -> void:
	screen = kind
	var lines := PackedStringArray(["VEHICLE BAY    •    Hull %d / %d" % [car.hp,car.max_hull()]])
	if screen=="trunk":
		var ids: Array = game.bag.catalog.keys()
		cursor = posmod(cursor,ids.size())
		for i in ids.size():
			lines.append("%s  %s      Pack %d     Trunk %d" % [">" if cursor==i else "",ids[i].capitalize(),game.bag.count(ids[i]),car.trunk.count(ids[i])])
		lines.append("Up / Down    Select       F   Store       G   Take")
	else:
		var ids: Array = car.mods.keys()
		cursor = posmod(cursor,ids.size())
		for i in ids.size():
			var entry: Dictionary = car.mods[ids[i]]
			var price := PackedStringArray()
			for key in entry.cost:
				price.append("%d %s" % [entry.cost[key],key.capitalize()])
			lines.append("%s %s    %s" % [">" if cursor==i else "",ids[i].capitalize(),"Installed" if car.mounts[entry.slot]==ids[i] else ", ".join(price)])
		lines.append("Up / Down    Select      Enter   Install      X   Clear slot")
		if not near():
			lines.append("Park the buggy within six metres of the terminal")
	game.modal = "\n".join(lines)+"\nR    Repair (2 metal, 1 rubber)     Esc    Leave"


func input_key(key: int) -> void:
	if key==KEY_ESCAPE:
		screen = ""
		game.modal = ""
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
	return {"pose":[p.x,p.y,p.z,r.x,r.y,r.z],"hp":car.hp,"trunk":SaveManager.rows(car.trunk),"mounts":car.mounts.duplicate()}


func valid(data, progress) -> bool:
	if data==null:
		return true
	if not SaveManager.exact(data,["pose","hp","trunk","mounts"]) or not SaveManager.exact(data.mounts,car.mounts.keys()):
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
	screen = ""
	if car.driving:
		car.leave(game.player.position)
	if data==null:
		data = {"pose":[13,.62,15,0,0,0],"hp":160,"trunk":[],"mounts":{}}
		for key in car.mounts:
			data.mounts[key] = ""
	car.mounts = data.mounts.duplicate()
	car.hp = int(data.hp)
	car.trunk = SaveManager.inventory(data.trunk,game.bag.catalog)
	car.cooldown = {"roof_mount":0,"hood_mount":0}
	car.impact_wait = 0
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	var p = data.pose
	car.position = Vector3(p[0],p[1],p[2])
	car.rotation = Vector3(p[3],p[4],p[5])
	refresh()
