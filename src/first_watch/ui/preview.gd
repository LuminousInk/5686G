extends SubViewport

# The same articulated actor displayed at the fire. No images of preset builds.
const Actor = preload("res://first_watch/actors/actor.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")
var actor := Actor.new()
var camera := Camera3D.new()
var spin := .22
var portrait := true
var initialized := false
var stage := Node3D.new()
var record := {}


func _ready() -> void:
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2i(512,740)
	msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d3e1ff")
	env.ambient_light_energy = .48
	camera.environment = env
	camera.near = .025
	camera.far = 8
	add_child(camera)
	add_child(stage)
	_light(Vector3(-26,-40,0),"ffdeb4",1.5)
	_light(Vector3(-12,42,0),"b7dffe",.43)
	_light(Vector3(-32,138,0),"ffedca",2.7)
	_light(Vector3(-15,-124,0),"94d4ff",1.8)
	_disc(.424,.036,-.051,"28271f",.34)
	_disc(.416,.011,-.029,"e4af61",.48)
	_disc(.414,.019,-.015,"383736",.42)
	_disc(.357,.004,-.002,"44423e",.15)
	add_child(actor)
	initialized = true


func _disc(radius: float, h: float, y: float, color: String, metal: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.height = h
	mesh.bottom_radius = radius
	mesh.top_radius = radius
	mesh.radial_segments = 56
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.metallic = metal
	mat.roughness = .67
	mesh.material = mat
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position.y = y
	stage.add_child(piece)


func _light(angles: Vector3, tint: String, intensity: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = Color(tint)
	light.light_energy = intensity
	add_child(light)


func present(look: Dictionary, near_view: bool) -> void:
	if not initialized:
		return
	if record != look:
		record = look.duplicate()
		actor.dress(look)
	portrait = near_view
	actor.anim.speed_scale = 0 if Prefs.options.motion else .68
	actor.facial_motion = not Prefs.options.motion
	stage.visible = not portrait
	var x := -.022
	if portrait:
		# Both authored rigs carry their eyes above the Head joint. Keep
		# their hair in frame without tracking the breathing loop.
		var h := 1.58 if look.body==0 else 1.535
		camera.position = Vector3(x,h+.106,1.39)
		camera.look_at(Vector3(x,h,0))
		camera.fov = 23.8
	else:
		camera.position = Vector3(x,1.36,4.32)
		camera.look_at(Vector3(x,.865,0))
		camera.fov = 27.3
	turn(0.)
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func idle() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	if initialized and actor.anim:
		actor.anim.speed_scale = 0
		actor.facial_motion = false


func turn(delta: float) -> void:
	spin = wrapf(spin + delta,-PI,PI)
	actor.rotation.y = spin
	if actor.reach:
		# Keep a natural gaze at the lens head-on. Release it smoothly as
		# the player turns the rig to inspect hair or the back of an outfit.
		actor.reach.eyes = camera.position
		actor.reach.attention = .78*(1.-smoothstep(.18,.90,absf(spin))) if portrait else 0.
