class_name RoadRun
extends Node3D

# A timed run through a line of gates. begin() lights them one after another; end() clears them away.
signal passed(index: int)
signal done(time: float)
signal failed

const WIDE := 7.5
const REACH := 9.0
const MAST := "res://archive/temple/street_lamp.gltf"
var game
var points := []
var limit := 60.0
var clock := 0.0
var started := false
var next := 0
var live := true
var posts := []
var shaft: MeshInstance3D
var label := Label3D.new()
var before := Vector3.INF
var beep := -1


# The clock waits for the first gate, so nobody loses time lining up.
static func begin(session, stops: Array, seconds: float) -> RoadRun:
	var run := RoadRun.new()
	run.game = session
	run.limit = seconds
	run.name = "RoadRun"
	session.add_child(run)
	run.setup(stops)
	return run


func setup(stops: Array) -> void:
	for i in stops.size():
		var at: Vector3 = stops[i]
		at.y = surface(at)
		points.append(at)
	for i in points.size():
		var from: Vector3 = points[maxi(0,i-1)]
		var to: Vector3 = points[mini(points.size()-1,i+1)]
		var way := (to-from)*Vector3(1,0,1)
		var across := Vector3(way.z,0,-way.x).normalized() if way.length()>.1 else Vector3.RIGHT
		var pair := []
		for side in [-1,1]:
			pair.append(post(points[i]+across*WIDE*side))
		posts.append(pair)
	shaft = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 1.2
	tube.bottom_radius = 1.6
	tube.height = 34
	tube.radial_segments = 16
	tube.cap_top = false
	tube.cap_bottom = false
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_color = Color(1,.62,.18,.22)
	tube.material = glow
	shaft.mesh = tube
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	label.font = HudArt.font()
	label.font_size = 120
	label.pixel_size = .014
	label.outline_size = 24
	label.modulate = HudArt.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	add_child(label)
	game.car.towed.connect(quit)
	game.car.restored.connect(quit)
	light()


func surface(at: Vector3) -> float:
	var world = game.corridor
	var hit: Dictionary = game.ray(at+Vector3.UP*30,at-Vector3.UP*30,[game.car.get_rid(),game.player.get_rid()])
	if hit:
		return hit.position.y
	var local: Vector3 = at-world.position
	return world.position.y+world.relief.deck(local.x,local.z)


# A striped pole with a lamp on it. Not solid: clipping a gate should never end a run.
func post(at: Vector3) -> Node3D:
	at.y = surface(at)
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	for i in 5:
		game.yard.block(root,Vector3(.16,.62,.16),Vector3.UP*(.31+i*.62),Color("c9bda2") if i%2 else Color("a8381f"))
	var lamp := ShotFx.sprite(1.1,Color("ffb642"),2.6)
	lamp.name = "Lamp"
	lamp.position.y = 3.3
	root.add_child(lamp)
	return root


func light() -> void:
	for i in posts.size():
		for node in posts[i]:
			node.visible = i>=next and i<next+3
			node.get_node("Lamp").visible = i==next
	if next<points.size():
		shaft.global_position = points[next]+Vector3.UP*17
		label.global_position = points[next]+Vector3.UP*6.5


func _physics_process(delta: float) -> void:
	if not live:
		return
	if started:
		clock += delta
	var at: Vector3 = game.car.position if game.car.driving else game.player.position
	if not before.is_finite() or before.distance_to(at)>20:
		before = at
	# Closest pass this tick, so nobody can slip a gate between two frames.
	var gate: Vector3 = points[next]
	var close := Geometry3D.get_closest_point_to_segment(gate,before,at)
	before = at
	label.text = "%.1f" % maxf(0,limit-clock)
	if close.distance_to(gate)<REACH and game.car.driving:
		started = true
		passed.emit(next)
		game.sounds.cue("head")
		next += 1
		if next==points.size():
			live = false
			game.notify("Course done   ·   %.1f s" % clock)
			done.emit(clock)
			end()
			return
		light()
	var tick := ceili(limit-clock)
	if started and tick<=5 and tick!=beep:
		beep = tick
		game.sounds.cue("tick")
	if clock>=limit:
		quit()


func quit() -> void:
	if live:
		live = false
		game.notify("Course failed")
		failed.emit()
		end()


func end() -> void:
	live = false
	queue_free()
