extends Node3D

const Gate = preload("res://gameplay/boxcar_gate.gd")
const IDS := ["barricade","corrugated_wall","auto_turret","generator","light","boxcar_gate"]
const HEIGHT := [1.05,2.5,1.25,1.12,.65]
var game
var specs := {}
var placed := {}
var selected := -1
var ghost := MeshInstance3D.new()
var hint := ""
var defense
var grid
var metal: Material


func _ready() -> void:
	game = get_parent()
	grid = preload("res://gameplay/power_grid.gd").new(self)
	var path: String = game.data("assets/archive_manifest").slots.metal.local_path
	if ResourceLoader.exists(path,"Material"):
		metal = load(path)
	for spec in game.data("buildings/settlement_pieces").buildings:
		if spec.id in IDS:
			specs[spec.id] = spec
	ghost.visible = false
	ghost.mesh = BoxMesh.new()
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.material_override = mat
	add_child(ghost)
	defense = preload("res://gameplay/defense.gd").new()
	add_child(defense)


func select(index: int) -> void:
	selected = index if index >= 0 and index < IDS.size() else -1
	ghost.visible = false
	hint = ""


func cost(id: String) -> Dictionary:
	var price: Dictionary = specs[id].cost
	return InventoryState.payment(price)


func grid_offset(id: String) -> Vector3:
	# Grid rows use the minimum cell. In-game placement uses the middle of the lane.
	var cells: Dictionary = specs[id].grid_cells
	return Vector3((cells.width-1)*.5,0,(cells.depth-1)*.5)


func overlaps(a: Vector3, id: String, b: Vector3, other: String) -> bool:
	var reach := grid_offset(id)+grid_offset(other)
	return absf(a.x-b.x)<=reach.x and absf(a.z-b.z)<=reach.z


func size_of(id: String) -> Vector3:
	if id=="boxcar_gate":
		return Gate.SIZE
	return Vector3(.96,HEIGHT[IDS.find(id)],.78 if id in ["auto_turret","generator"] else .36)


func site(id: String, point: Vector3, restoring := false) -> String:
	if id not in IDS or not point.is_finite() or point.length()>31 or point.length()<8.6 or absf(point.y)>.02:
		return "Outside build area"
	if not restoring:
		for other in placed:
			if overlaps(point,id,other,placed[other].get_meta("piece")):
				return "Occupied"
	if not restoring and game.player.position.distance_to(point)>8.1:
		return "Out of reach"
	if point.distance_to(Vector3(26,0,0)) < 2:
		return "Breach reserved"
	var omitted: Array[RID] = []
	if restoring:
		for old in placed.values():
			omitted.append(old.get_rid())
	var samples := [point]
	if id=="boxcar_gate":
		for x in [-5,5]:
			for z in [-1,1]:
				var edge := point+Vector3(x,0,z)
				if edge.length()>31 or edge.length()<8.6 or edge.distance_to(Vector3(26,0,0))<2:
					return "Keep towers inside the build area"
				samples.append(edge)
	for foot in samples:
		var below: Dictionary = game.ray(foot+Vector3.UP*.3,foot-Vector3.UP*.3,omitted)
		if below.is_empty() or below.collider.name != &"DepotYard" or absf(below.position.y)>.02 or below.normal.y < .98:
			if not restoring or not placed.has(point):
				return "Requires level ground"
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size_of(id)
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY,point+Vector3.UP*(box.size.y*.5+.025))
	if restoring:
		var excluded: Array[RID] = omitted
		excluded.append(game.player.get_rid())
		if id=="boxcar_gate":
			excluded.append(game.car.get_rid())
		for enemy in game.targets:
			excluded.append(enemy.get_rid())
		query.exclude = excluded
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		return "Obstructed"
	if not restoring and not game.bag.accepts(cost(id)):
		return "Insufficient materials"
	return ""


func place(id: String, point: Vector3) -> bool:
	var snapped := point.round()
	if game.hp<=0 or absf(point.y)>.02 or site(id,snapped) != "":
		return false
	if not game.bag.exchange(cost(id)):
		return false
	construct(id,snapped,int(specs[id].max_hp))
	game.audio.cue("build.snap")
	return true


func construct(id: String, point: Vector3, health: int, opened := false) -> void:
	var body: StaticBody3D = Gate.new() if id=="boxcar_gate" else StaticBody3D.new()
	body.position = point
	body.set_meta("piece",id)
	body.set_meta("hp",health)
	body.set_meta("cooldown",0)
	if id=="boxcar_gate":
		body.setup(game.corridor.resolver,specs[id],opened)
		add_child(body)
		placed[point] = body
		return
	var size := size_of(id)
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	collision.shape.size = size
	collision.position.y = size.y/2
	body.add_child(collision)
	var visual := Visuals.pivot(body,"VisualRoot")
	var turret := id == "auto_turret"
	if not Visuals.mount(visual,specs[id],["YawPivot","PitchPivot"] if turret else []):
		block(visual,size,collision.position,Color("86563e") if id=="barricade" else Color("526062"))
		if turret:
			var yaw := Visuals.pivot(visual,"YawPivot",Vector3.UP*(size.y+.18))
			var pitch := Visuals.pivot(yaw,"PitchPivot")
			block(yaw,Vector3(.53,.36,.6),Vector3.ZERO,Color("be812e"))
			block(pitch,Vector3(.13,.13,.8),Vector3(0,0,-.55),Color("282827"))
	if turret:
		body.set_meta("yaw",visual.find_child("YawPivot",true,false))
		body.set_meta("pitch",visual.find_child("PitchPivot",true,false))
	add_child(body)
	placed[point] = body
	grid.attach(body,id)


func toggle_gate(body) -> bool:
	if not body is Gate or not placed.has(body.position) or placed[body.position]!=body:
		return false
	if not body.toggle():
		game.notify("Gate moving or passage obstructed")
		return false
	return true


func block(parent: Node3D, size: Vector3, offset: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.position = offset
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = metal if metal else mat
	parent.add_child(mesh)


func remove_piece(point: Vector3) -> void:
	var body: StaticBody3D = placed[point]
	grid.remove(point)
	placed.erase(point)
	body.collision_layer = 0
	body.queue_free()


func preview(commit := false) -> bool:
	if selected == -1:
		return false
	var eye: Camera3D = game.player.camera
	var hit: Dictionary = game.ray(eye.global_position,eye.global_position-eye.global_basis.z*8,[game.player.get_rid()])
	var id: String = IDS[selected]
	var price: Dictionary = specs[id].cost
	hint = "BUILD   "+specs[id].name+("   /   6 Gate" if id!="boxcar_gate" else "")
	for key in price:
		hint += "   %s %d/%d" % [key.capitalize(),game.bag.count(key),price[key]]
	ghost.visible = not hit.is_empty() and hit.collider.name == &"DepotYard"
	if not ghost.visible:
		hint += "   •   Aim at ground"
		return false
	var point: Vector3 = hit.position.round()
	var problem := site(id,point)
	hint += "   •   "+(problem if problem else "Click to place")
	ghost.mesh.size = size_of(id)
	ghost.position = point+Vector3.UP*size_of(id).y*.5
	ghost.material_override.albedo_color = Color("7effbc82") if not problem else Color("ff584b82")
	return commit and not problem and place(id,hit.position)


func _physics_process(_delta: float) -> void:
	if selected >= 0:
		preview()
