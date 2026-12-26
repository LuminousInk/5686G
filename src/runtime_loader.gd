extends Node3D

const Controller = preload("res://gameplay/fps_controller.gd")
const Controls = preload("res://gameplay/player_input.gd")
const ZONE = "res://../content/zones/roundhouse_greybox.json"


func _ready() -> void:
	var path := ProjectSettings.globalize_path(ZONE)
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
	light_scene(zone)

	var player := Controller.new()
	player.name = "Player"
	player.position = vector(zone.player)
	add_child(player)
	if DisplayServer.get_name() != "headless":
		player.add_child(Controls.new())


func vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func spawn(id: String, center: Vector3, mesh: Mesh, color: Color, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.name = id
	body.position = center
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	visual.material_override = material
	body.add_child(visual)
	if shape:
		var collision := CollisionShape3D.new()
		collision.name = "Collider"
		collision.shape = shape
		body.add_child(collision)
	add_child(body)


func light_scene(zone: Dictionary) -> void:
	var world := WorldEnvironment.new()
	world.name = "Sky"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = vector(zone.sun.rotation)
	sun.light_color = Color(zone.sun.color)
	sun.light_energy = zone.sun.energy
	sun.shadow_enabled = true
	add_child(sun)

	var lamp := OmniLight3D.new()
	lamp.name = "Amber"
	lamp.position = vector(zone.amber.position)
	lamp.light_color = Color(zone.amber.color)
	lamp.light_energy = zone.amber.energy
	lamp.omni_range = zone.amber.range
	lamp.shadow_enabled = true
	add_child(lamp)
