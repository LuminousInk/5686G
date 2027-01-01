extends Node3D

var garden := preload("res://world/garden.gd").new()
const Controller = preload("res://gameplay/fps_controller.gd")
const Controls = preload("res://gameplay/player_input.gd")
const ZONE = "zones/roundhouse_greybox.json"


func _ready() -> void:
	var regional_binding=preload("res://private_preview/owner_regional_data_binding.gd")
	if regional_binding.requested():
		var regional_guard=preload("res://private_preview/owner_regional_data_guard.gd")
		var regional_admission: int=regional_guard.prepare(true,regional_binding.trusted())
		set_meta("owner_regional_data_admission",regional_admission)
		if regional_admission==regional_guard.Admission.HOLD:
			set_meta("owner_regional_data_refusal","Regional data could not verify. Close and reopen the app; your checkpoint is unchanged.")
			return
	var path := preload("res://content_path.gd").file(ZONE)
	var parser := JSON.new()
	if not FileAccess.file_exists(path) or parser.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("Cannot load %s: %s" % [path, parser.get_error_message()])
		return
	var zone: Dictionary = parser.data
	for id in zone.boxes:
		var spec: Dictionary = zone.boxes[id]
		var mesh := BoxMesh.new()
		mesh.size = vector(spec.size)
		var shape := BoxShape3D.new()
		shape.size = mesh.size
		spawn(id, vector(spec.position), mesh, Color(spec.color), shape)

	var ticket: Dictionary = zone.ticket
	var capsule := CapsuleMesh.new()
	capsule.height = ticket.height
	capsule.radius = ticket.radius
	var collider := CapsuleShape3D.new()
	collider.height = capsule.height
	collider.radius = capsule.radius
	spawn("Ticket", vector(ticket.position), capsule, Color(ticket.color), collider)

	var marker := BoxMesh.new()
	marker.size = Vector3(0.3, 1.8, 0.3)
	spawn("Breach", vector(zone.breach), marker, Color.RED, null)
	$Breach/Mesh.position.y = marker.size.y / 2
	assemble_shell(zone.architecture)
	garden.setup(self,zone.yard)
	var dummy := preload("res://rendering/proxy.gd").new()
	dummy.position = vector(zone.proxy)
	dummy.rotation.y = 0.32
	add_child(dummy)

	var player := Controller.new()
	player.name = "Player"
	player.position = vector(zone.player)
	add_child(player)
	lighting = preload("res://rendering/lighting.gd").new()
	if lighting==null or lighting.hybrid==null:
		push_error("COMPAT_TERRAIN_HOLD graphics material initialization failed; no Game created")
		return
	if not lighting.hybrid.compat_ready:
		push_error("COMPAT_TERRAIN_HOLD exact scanned material arrays cannot be bound without losing source art")
		return
	lighting.setup(self, zone, player.camera)
	if not lighting.hybrid.compat_ready:
		push_error("COMPAT_TERRAIN_HOLD graphics surface readiness failed; no Game created")
		return
	preload("res://private_preview/optional_rail_visuals.gd").mount(self)
	var game := preload("res://gameplay/session.gd").new()
	game.name = "Game"
	add_child(game)
	game.add_child(preload("res://gameplay/cogito/reload_feedback.gd").new(game))
	# Owner-private original container art follows accepted native baked layout only.
	preload("res://private_preview/authentic_baked_containers.gd").mount(self,game)
	if get_meta("campaign_opening",false) and preload("res://private_preview/source_quartermaster.gd").enabled():
		add_child(preload("res://private_preview/source_quartermaster.gd").new())
	if preload("res://private_preview/source_randy.gd").enabled():
		add_child(preload("res://private_preview/source_randy.gd").new())
	if preload("res://private_preview/source_crane.gd").enabled():
		add_child(preload("res://private_preview/source_crane.gd").new())
	if preload("res://private_preview/source_storage_container.gd").enabled():
		add_child(preload("res://private_preview/source_storage_container.gd").new())
	if preload("res://private_preview/source_open_shelter.gd").enabled():
		add_child(preload("res://private_preview/source_open_shelter.gd").new())
	if preload("res://private_preview/source_shelter_workbench.gd").enabled():
		add_child(preload("res://private_preview/source_shelter_workbench.gd").new())
	if preload("res://private_preview/source_pickr.gd").enabled():
		add_child(preload("res://private_preview/source_pickr.gd").new())
	if preload("res://private_preview/source_temple_street.gd").enabled():
		add_child(preload("res://private_preview/source_temple_street.gd").new())
	if preload("res://private_preview/source_temple_shelter.gd").enabled():
		add_child(preload("res://private_preview/source_temple_shelter.gd").new())
	if DisplayServer.get_name() != "headless" or Front.wanted():
		player.add_child(Controls.new())
		if Front.wanted():
			var host: Script = get_parent().get_script() if get_parent() else null
			Front.new().setup(game,host!=null and host.resource_path=="res://beta/start.gd")


# Lighting allocates these three original nodes before setup parents them.
# A refused pre-Game shell owns only the still-detached lights.
func _exit_tree() -> void:
	if lighting==null:
		return
	for lamp in [lighting.sun,lighting.lamp,lighting.headlamp]:
		if is_instance_valid(lamp) and lamp.get_parent()==null:
			lamp.free()


func vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func spawn(id: String, center: Vector3, mesh: Mesh, color: Color, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.name = id
	body.position = center
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = mesh
	if mesh is PrimitiveMesh:
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		visual.material_override = material
	else:
		visual.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	body.add_child(visual)
	if shape:
		var collision := CollisionShape3D.new()
		collision.name = "Collider"
		collision.shape = shape
		body.add_child(collision)
	add_child(body)


var lighting


func assemble_shell(parts: Dictionary) -> void:
	var library := preload("res://architecture/depot.glb").instantiate()
	for id in parts:
		var part: Dictionary = parts[id]
		var source := library.find_child(part.mesh, true, false) as MeshInstance3D
		var mesh := source.mesh
		mesh.set_meta("atlas", part.mesh)
		var shape := mesh.create_trimesh_shape() if part.collision else null
		spawn(id, vector(part.position), mesh, Color.WHITE, shape)
		get_node(NodePath(id)).rotation_degrees.y = part.get("yaw",0.0)
	library.free()

