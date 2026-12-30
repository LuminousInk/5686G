extends Node3D

# A conversation is framed along the player's approach. Only a seated speaker
# keeps a fixed axis. The listener stays where they chose to stop.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Gauntlet = preload("res://first_watch/stage/gauntlet.gd")
const GIVE := 3.16
const READ := 2.42
var camp
var player_eye: Camera3D
var speaker := ""
var actor
var camera := Camera3D.new()
var device: Gauntlet
var start := Transform3D.IDENTITY
var image := Transform3D.IDENTITY
var bearing := Basis.IDENTITY
var eyes := Vector3.ZERO
var fill := SpotLight3D.new()
var clock := .0
var giving := false
var saying := false


func ready_at(place, eye: Camera3D) -> void:
	camp = place
	name = "AcrossTheFire"
	place.add_child(self)
	player_eye = eye
	add_child(camera)
	camera.near = .024
	camera.far = 85.
	fill.spot_angle = 31.
	fill.spot_range = 2.71
	fill.spot_angle_attenuation = .72
	fill.light_energy = 1.24
	fill.light_specular = .52
	fill.light_color = Color("ffe0b6")
	fill.light_volumetric_fog_energy = .0
	fill.hide()
	add_child(fill)


func meet(id: String) -> void:
	if speaker:
		close()
	clock = .0
	speaker = id
	actor = camp.actors[id]
	start = player_eye.global_transform
	var feet: Vector3 = actor.global_position
	var approach := (start.origin-feet).slide(Vector3.UP)
	var facing: Vector3 = camp.people[id].global_basis.z
	if approach.length_squared()<.02:
		approach = facing
	var direction := approach.normalized()
	if id=="nettie":
		direction = facing.rotated(Vector3.UP,clampf(facing.signed_angle_to(direction,Vector3.UP),-.66,.66))
	bearing = Basis.looking_at(-direction,Vector3.UP)
	eyes = feet+Vector3.UP*1.586 if id!="nettie" else feet+Vector3.UP*1.251-facing*.103
	var at := eyes+direction*1.318+Vector3.UP*(.132 if id=="nettie" else .032)
	var center := eyes-Vector3.UP*.157
	image = Transform3D(Basis.looking_at(at.direction_to(center),Vector3.UP),at)
	fill.global_position = at+bearing*Vector3(-.437,.21,-.064)
	fill.look_at(eyes)
	fill.show()
	camera.make_current()
	actor.reach.eyes = image.origin
	actor.reach.attention = .9
	camp.tend(id,false)
	frame(0.)


func frame(delta: float) -> void:
	clock += delta
	if not speaker or giving:
		return
	var blend := 1. if Prefs.options.motion else smoothstep(0.,.374,clock)
	camera.global_transform = start.interpolate_with(image,blend)
	camera.fov = lerpf(player_eye.fov,42.,blend)
	actor.reach.roll = .037*sin(clock*.84)
	actor.reach.lean = .039*smoothstep(.2,1.28,clock)
	actor.reach.eyes = image.origin+Vector3(.006*sin(clock*.33),.01*cos(clock*.52),0)


func speech(active: bool) -> void:
	if not speaker or saying==active:
		return
	saying = active
	if not giving:
		camp.tend(speaker,active)


func hand_over() -> void:
	if not speaker or giving:
		return
	giving = true
	actor.pose("pass",.218)
	device = Gauntlet.new()
	camera.add_child(device)
	device.build(camp.k)
	pass_at(0.)


func pass_at(t: float) -> void:
	var lift := smoothstep(.19,1.21,t)
	var offer := smoothstep(1.06,1.89,t)
	var receive := smoothstep(1.75,2.26,t)
	var take := smoothstep(2.12,GIVE,t)
	var moving: bool = not Prefs.options.motion
	var follow := smoothstep(.12,1.799,t) if moving else 1.
	var down := smoothstep(1.94,GIVE,t) if moving else 0.
	var point := eyes+bearing*Vector3(.012,-.016,1.152)
	var center := eyes-Vector3.UP*(.181+offer*.082+down*.63)
	var aim := Transform3D(Basis.looking_at(point.direction_to(center),Vector3.UP),point)
	camera.global_transform = image.interpolate_with(aim,follow)
	camera.fov = lerpf(42.,48.,follow)
	var here := Vector3(-.202,-.688,.155).lerp(Vector3(-.113,-.314,.332),lift)
	here = here.lerp(Vector3(-.032,-.261,.46),offer)
	var from := eyes+bearing*here
	var grip := Basis.from_euler(Vector3(-.09-.163*offer,.244-.141*lift,.176-.211*offer))
	var to := Transform3D(Basis.from_euler(Vector3(-.093,-.077,.103)),Vector3(-.002,.002,-.405))
	var device_world := Transform3D(bearing*grip,from)
	device.global_transform = device_world.interpolate_with(camera.global_transform*to,take)
	device.arm.visible = t>1.749
	device.arm.position = Vector3(-.31,-.293,.017)*(1.-receive)
	device.arm.rotation.z = -.456*(1.-receive)
	actor.reach.attention = .973
	actor.reach.lean = .061+offer*.221-receive*.207
	actor.reach.eyes = from.lerp(camera.global_position,.233+.717*smoothstep(.72,1.52,t))
	var palm := device_world*Vector3(-.092,-.069,.0)
	var strength := smoothstep(.0,.341,t)*(1.-smoothstep(2.172,2.74,t))
	actor.reach.curl.r = .719-.48*receive
	actor.reach.grip("r",palm,bearing*Vector3(.656,.168,.835),bearing*Vector3(-.33,-1.,.173),strength)


func boot_at(t: float) -> void:
	device.burn(t)
	if not Prefs.options.motion:
		var z := smoothstep(1.91,READ,t)
		device.position = Vector3(-.002,.002,-.405)+Vector3(.012,-.005,.223)*z
		device.rotation.z = .103*(1.-z)


func close() -> void:
	if actor:
		actor.reach.release()
		actor.talking = .0
	if is_instance_valid(device):
		device.hide()
		device.queue_free()
		device = null
	actor = null
	speaker = ""
	saying = false
	giving = false
	camp.tend("",false)
	fill.hide()
	player_eye.make_current()
