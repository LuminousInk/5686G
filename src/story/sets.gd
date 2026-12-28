class_name Sets
extends Node3D

# The small things people left lying about, and what they say without a word. Some come and go with the story.
# Nothing here is solid: a suitcase should never be what gets somebody killed.
const SEEN := 48.0
var game
var rows := []
var here := {}


func _init(session) -> void:
	game = session
	name = "Sets"
	rows = game.data("story/sets").sets


func _ready() -> void:
	game.story.fired.connect(func(_event): refresh.call_deferred())
	refresh()


func refresh() -> void:
	for i in rows.size():
		var row: Dictionary = rows[i]
		var due: bool = row.get("if",[]).all(game.story.has) and not row.get("unless",[]).any(game.story.has)
		if due==here.has(i):
			continue
		if due:
			here[i] = place(row)
		else:
			here[i].queue_free()
			here.erase(i)


func place(row: Dictionary) -> Node3D:
	var thing := Node3D.new()
	var at := Vector3(row.at[0],row.at[1],row.at[2])
	if absf(at.x)>60 or absf(at.z)>60:
		at.y += game.fixtures.ground(at)
	thing.position = at
	thing.rotation_degrees = Vector3(row.get("tilt",0),row.get("yaw",0),row.get("roll",0))
	add_child(thing)
	var model := Visuals.mount(thing,{"mesh_path":"res://archive/%s.gltf" % row.model})
	if model:
		model.scale = Vector3.ONE*float(row.get("scale",1))
		for part in model.find_children("*","GeometryInstance3D",true,false):
			part.visibility_range_end = SEEN
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if row.get("small",false) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if row.has("light"):
		var lamp := OmniLight3D.new()
		lamp.position.y = row.light.get("high",.5)
		lamp.light_color = Color(row.light.color)
		lamp.light_energy = row.light.energy
		lamp.omni_range = row.light.range
		lamp.light_specular = .2
		lamp.light_cull_mask = 1|Visuals.BOUNCED
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = SEEN*.8
		thing.add_child(lamp)
		if row.light.get("flicker",false):
			var fire := ShotFx.sprite(.55,Color("ff7a2a"),1.8)
			fire.position.y = row.light.get("high",.5)
			thing.add_child(fire)
			var play := thing.create_tween().set_loops()
			for level in [.8,1.05,.7,1.0]:
				play.tween_property(lamp,"light_energy",row.light.energy*level,.13)
	return thing
