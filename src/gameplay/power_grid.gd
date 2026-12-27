extends RefCounted

const LIMIT := 14.0
var yard
var links := {}
var selected := Vector3.INF


func _init(owner) -> void:
	yard = owner


func attach(body: StaticBody3D, id: String) -> void:
	var spec: Dictionary = yard.specs[id]
	if spec.power_used+spec.power_produced==0:
		return
	body.set_meta("powered",id=="generator")
	var height := 3.3 if id=="generator" else 2.5
	var mount := Visuals.pivot(body,"Socket",Vector3(.31,height,-.1))
	yard.block(body,Vector3(.055,height,.055),mount.position-Vector3.UP*height*.5,Color("31271e"))
	if id=="light":
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.position = mount.position
		lamp.light_color = Color("ffcc86")
		lamp.omni_range = 10
		lamp.light_energy = 4
		lamp.hide()
		body.add_child(lamp)
		yard.block(body,Vector3(.52,.22,.35),mount.position,Color("f1cd8f"))


func can_link(source: Vector3, target: Vector3, types: Dictionary, current: Dictionary) -> bool:
	if types.get(source)!="generator" or types.get(target) not in ["auto_turret","light"]:
		return false
	if source.distance_to(target)>LIMIT or current.has(target):
		return false
	var load_watts := int(yard.specs[types[target]].power_used)
	for end in current:
		if current[end]==source:
			load_watts += int(yard.specs[types[end]].power_used)
	return load_watts<=yard.specs.generator.power_produced


func piece_types() -> Dictionary:
	var types := {}
	for point in yard.placed:
		types[point] = yard.placed[point].get_meta("piece")
	return types


func connect_wire(source: Vector3, target: Vector3) -> bool:
	if not can_link(source,target,piece_types(),links):
		return false
	attach_wire(source,target)
	return true


# Transfer only after validating the complete proposed grid. No failed move cuts power.
func transfer_wire(source: Vector3, target: Vector3) -> bool:
	if not links.has(target) or links[target]==source:
		return false
	var proposed := links.duplicate()
	proposed.erase(target)
	if not can_link(source,target,piece_types(),proposed):
		return false
	disconnect_wire(target)
	attach_wire(source,target)
	return true


func attach_wire(source: Vector3, target: Vector3) -> void:
	var consumer: StaticBody3D = yard.placed[target]
	var wire := Catenary.new()
	wire.name = "Wire"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1,.042,.042)
	mesh.subdivide_width = 32
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("231d16")
	mesh.material = rubber
	wire.mesh = mesh
	wire.swing_angle = .03
	wire.track_target = false
	wire.target_node = yard.placed[source].get_node("Socket")
	wire.length = wire.target_node.global_position.distance_to(consumer.get_node("Socket").global_position)+.09
	consumer.get_node("Socket").add_child(wire)
	links[target] = source
	consumer.set_meta("powered",true)
	if consumer.has_node("Lamp"):
		consumer.get_node("Lamp").show()


func disconnect_wire(target: Vector3) -> void:
	var body: StaticBody3D = yard.placed[target]
	body.get_node("Socket/Wire").free()
	body.set_meta("powered",false)
	if body.has_node("Lamp"):
		body.get_node("Lamp").hide()
	links.erase(target)


func remove(point: Vector3) -> void:
	for target in links.keys():
		if target==point or links[target]==point:
			disconnect_wire(target)
	if selected==point:
		selected = Vector3.INF


func wire_action() -> void:
	var game = yard.game
	var body = game.aim(8)
	if not body or not body.has_meta("piece"):
		selected = Vector3.INF
		game.notify("Aim at generator, then turret or light")
	elif body.get_meta("piece")=="generator":
		selected = body.position
		game.notify("Power source selected   •   Y to connect or transfer")
	elif links.has(body.position):
		if selected != Vector3.INF and selected != links[body.position]:
			game.notify("Power transferred" if transfer_wire(selected,body.position) else "Transfer blocked   ·   Existing wire kept")
		else:
			disconnect_wire(body.position)
			game.notify("Disconnected")
	else:
		game.notify("Powered" if connect_wire(selected,body.position) else "Check generator, range and load")


func snapshot() -> Array:
	var rows := []
	for end in links:
		rows.append([int(links[end].x),int(links[end].z),int(end.x),int(end.z)])
	return rows


func valid(rows, sites: Dictionary) -> bool:
	if not rows is Array:
		return false
	var types := {}
	var temp := {}
	for point in sites:
		types[point] = sites[point].building_id
	for row in rows:
		if not row is Array or row.size()!=4:
			return false
		for value in row:
			if not SaveManager.integer(value,-32,31):
				return false
		var a := Vector3(row[0],0,row[1])
		var b := Vector3(row[2],0,row[3])
		if not can_link(a,b,types,temp):
			return false
		temp[b] = a
	return true
