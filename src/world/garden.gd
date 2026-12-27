extends RefCounted

const SETTINGS := "user://graphics.cfg"
const ROOMS := {
	"vault25_door":[Vector3(0,4,-13),Vector3(19,8,22)],
	"blast_bunker":[Vector3(0,2.5,0),Vector3(20,4.8,13)],
	"mart_shell":[Vector3(0,4,17),Vector3(47,8,31)],
	"corporate_vault":[Vector3(0,4,0),Vector3(19,8,19)],
	"reactor_control":[Vector3(0,3,0),Vector3(13,6,12)],
}
const LEVELS := ["Low","Medium","High"]
var level := 1
var active_env: Environment
var depot_env: Environment
var quality := true
var viewport: Viewport


func setup(root: Node3D, yard: Dictionary) -> void:
	viewport = root.get_viewport()
	viewport.use_occlusion_culling = true
	var config := ConfigFile.new()
	if FileAccess.file_exists(SETTINGS) and config.load(SETTINGS)==OK:
		level = clampi(config.get_value("display","level",1),0,2)
		quality = config.get_value("display","quality",true)
	apply_quality(quality)
	var angle := deg_to_rad(yard.pitch*.5)
	var mid: float = (float(yard.front)+yard.rear)*.5
	for degrees in yard.angles:
		var stall := Node3D.new()
		stall.rotation.y = -deg_to_rad(degrees)
		root.get_node("RoundhouseBays").add_child(stall)
		probe(stall,Vector3(0,3.2,-mid),Vector3(2*mid*sin(angle),6.3,yard.rear-yard.front))
		# Inscribe the occluder below the clerestory windows.
		occlude(stall,Vector3(0,1.82,-yard.rear*cos(angle)),Vector3(2*yard.rear*sin(angle)-.45,3.5,.16))


func apply_quality(enabled: bool, persist := false) -> void:
	quality = enabled
	if RenderingServer.get_current_rendering_method()=="forward_plus" and DisplayServer.get_name()!="headless":
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if enabled else Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = .7 if enabled else 1.
		viewport.use_taa = not enabled
	if persist:
		var config := ConfigFile.new()
		config.set_value("display","level",level)
		config.set_value("display","quality",enabled)
		config.save(SETTINGS)


func apply_environment(env: Environment) -> void:
	active_env = env
	if env == depot_env:
		env.sdfgi_enabled = level > 0
		env.ssr_enabled = level > 0
		env.ssil_enabled = false
		env.volumetric_fog_enabled = level > 0
		env.ssao_intensity = 2.4
		return
	env.sdfgi_enabled = level == 2
	env.ssr_enabled = level > 0
	env.ssil_enabled = level > 0
	env.volumetric_fog_enabled = level > 0
	env.ssao_enabled = true
	env.ssao_intensity = 1.5 + .2 * level


func cycle_level() -> void:
	level = (level + 1) % LEVELS.size()
	apply_environment(active_env)
	apply_quality(quality,true)


static func occlude(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var node := OccluderInstance3D.new()
	var shape := BoxOccluder3D.new()
	shape.size = size
	node.occluder = shape
	node.position = center
	parent.add_child(node)


static func probe(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var volume := preload("res://world/room_probe.gd").new()
	volume.position = center
	volume.size = size
	volume.interior = true
	volume.box_projection = true
	volume.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	volume.update_mode = ReflectionProbe.UPDATE_ONCE
	parent.add_child(volume)


static func configure(gi: LightmapGI) -> void:
	gi.interior = true
	gi.directional = false
	gi.bounces = 4
	gi.use_denoiser = true
	gi.quality = LightmapGI.BAKE_QUALITY_HIGH
	gi.max_texture_size = 2048
	gi.environment_mode = LightmapGI.ENVIRONMENT_MODE_DISABLED


static func interior(_sector: String, part: Node3D, game) -> void:
	var key: String = part.get_meta("asset_tag").get_slice(".",1)
	if key in ROOMS:
		var dims: Array = ROOMS[key]
		# Keep the lighting anchor independent of removable doors and proxy swaps.
		var anchor := preload("res://interiors/approach.gd").new()
		anchor.game = game
		anchor.key = key
		anchor.name = "Room_"+str(part.get_meta("instance_id"))
		anchor.transform = part.transform
		probe(anchor,dims[0],dims[1])
		part.get_parent().add_child(anchor)
	elif key.ends_with("_shop") or key in ["vehicle_bay","travel_store","military_hangar","wooden_hall"]:
		if key in ["mireles_shop","harkins_shop","navarro_shop"]:
			probe(part,Vector3(0,4,10),Vector3(30,8,18))
		else:
			for child in part.get_children():
				if child is CollisionShape3D and child.shape is BoxShape3D:
					probe(part,child.position,child.shape.size*.94)
					break
