class_name NightYard
extends Node3D

# What the yard does about the dark: a real night sky, and work lamps the crew left standing where people walk.
const LAMPS := [[6.6,25.5],[-6.8,25.0],[.2,10.8],[-7.4,2.5],[8.6,-5.0],[-5.6,-13.2]]
const WARM := Color("ffb468")
var game
var dome := MeshInstance3D.new()
var air := ShaderMaterial.new()
var lights: Array[OmniLight3D] = []
var amount := -1.0
# Out on the open road the yard's own sun is hidden, so the moon does its work there.
var moon := DirectionalLight3D.new()
# Street lamps in Temple: a few real lights that follow the player from post to post.
const STREET := 4
var posts: Array[Vector3] = []
var street: Array[OmniLight3D] = []
var beat := 0.0
# A lantern's worth of light on whoever the player is close enough to read a face on.
var lantern := OmniLight3D.new()
var lit := false


func _init(session) -> void:
	game = session
	name = "NightYard"


func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radius = 880
	ball.height = 1760
	ball.radial_segments = 32
	ball.rings = 16
	air.shader = preload("res://story/night_sky.gdshader")
	air.render_priority = -99
	ball.material = air
	dome.mesh = ball
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	for row in LAMPS:
		var post := Node3D.new()
		post.position = Vector3(row[0],0,row[1])
		post.rotation.y = atan2(-row[0],-row[1])
		add_child(post)
		Visuals.mount(post,{"mesh_path":"res://archive/build/light.gltf"})
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0,2.3,.35)
		lamp.light_color = WARM
		lamp.omni_range = 16
		lamp.omni_attenuation = 1.2
		lamp.light_specular = .4
		lamp.light_cull_mask = 1|Visuals.BOUNCED
		post.add_child(lamp)
		lights.append(lamp)
	moon.rotation_degrees = Vector3(-34,150,0)
	moon.light_color = Color("a9c2ff")
	moon.light_energy = .55
	moon.shadow_enabled = false
	for row in game.data("towns/temple").props.street_lamp:
		posts.append(Vector3(row[0],game.town.streets.height(row[0],row[1])+game.town.lift(row)+3.35,row[1]) if game.town else Vector3(row[0],3.5,row[1]))
	for i in STREET:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffc27a")
		lamp.omni_range = 17
		lamp.omni_attenuation = 1.1
		lamp.light_specular = .3
		lamp.light_cull_mask = 1|Visuals.BOUNCED
		lamp.hide()
		add_child(lamp)
		var glow := ShotFx.sprite(.9,Color("ffcf8e"),1.6)
		lamp.add_child(glow)
		street.append(lamp)
	lantern.light_color = Color("ffcf9a")
	lantern.omni_range = 3.6
	lantern.omni_attenuation = 1.3
	lantern.light_specular = .2
	lantern.light_energy = 0
	lantern.light_cull_mask = 1|Visuals.BOUNCED
	add_child(lantern)
	set_dark(0)


func show_face(at: Vector3, delta: float) -> void:
	var who: Node3D = null
	if amount>.3 and game.people:
		for body in game.people.here.values():
			if body.global_position.distance_to(at)<6.5 and (who==null or body.global_position.distance_to(at)<who.global_position.distance_to(at)):
				who = body
	lantern.light_energy = move_toward(lantern.light_energy,2.2 if who else 0.0,delta*4)
	lantern.visible = lantern.light_energy>.01
	if who:
		# Held high and to one side, so a face keeps its shape.
		var way: Vector3 = (at-who.global_position).slide(Vector3.UP).normalized()
		var spot: Vector3 = who.global_position+way*1.1+way.cross(Vector3.UP)*.8+Vector3.UP*2.0
		lantern.global_position = spot if lantern.light_energy<.2 else lantern.global_position.lerp(spot,1-exp(-6*delta))


# 0 is day, 1 is the small hours. Lamps come on before the sky is fully dark.
func set_dark(value: float) -> void:
	if is_equal_approx(value,amount):
		return
	amount = value
	air.set_shader_parameter("amount",smoothstep(.12,.95,value))
	var on := smoothstep(.2,.6,value)
	for lamp in lights:
		lamp.visible = on>.01
		lamp.light_energy = on*15


func _exit_tree() -> void:
	if not moon.is_inside_tree():
		moon.queue_free()


func _process(delta: float) -> void:
	var at: Vector3 = game.get_viewport().get_camera_3d().global_position if game.get_viewport().get_camera_3d() else game.player.global_position
	dome.visible = amount>.12 and not game.get_node("YardSet").historical_owns_sky()
	dome.global_position = at
	# The yard has one sun. The moon joins the scene only out where that sun is put away.
	var out: bool = amount>.5 and game.corridor.daylight!=null
	if out and not moon.is_inside_tree():
		add_child(moon)
	elif not out and moon.is_inside_tree():
		remove_child(moon)
	show_face(at,delta)
	beat -= delta
	if beat>0:
		return
	beat = .4
	var near := posts.duplicate()
	near.sort_custom(func(a,b): return a.distance_squared_to(at)<b.distance_squared_to(at))
	for i in street.size():
		street[i].visible = amount>.3 and i<near.size() and near[i].distance_to(at)<90
		if street[i].visible:
			street[i].position = near[i]
			street[i].light_energy = 13*smoothstep(.25,.45,amount)
	# Nobody drives this road at night without their lights on.
	if game.car.driving and amount>.6 and not lit:
		lit = true
		if not game.car.body.lit:
			game.car.body.light(true)
	elif not game.car.driving:
		lit = false
