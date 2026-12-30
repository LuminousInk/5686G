class_name Lantern
extends Node3D

# Hangs straight down from whatever is carrying it, with a little swing.
var from: Node3D
var drop := Vector3.ZERO
var lamp := OmniLight3D.new()
var clock := 0.0


func _ready() -> void:
	top_level = true
	var model := Visuals.mount(self,{"mesh_path":"res://archive/sets/lantern.gltf"})
	if not model:
		model = Visuals.mount(self,{"mesh_path":"res://afterstorm/cast/lantern.glb"})
	if model:
		model.scale = Vector3.ONE*1.5
	lamp.light_color = Color("ffb35c")
	lamp.light_energy = 2.4
	lamp.omni_range = 6
	lamp.position = Vector3(0,.2,.25)
	lamp.light_specular = .3
	lamp.light_cull_mask = 1|Visuals.BOUNCED
	add_child(lamp)
	var glow := ShotFx.sprite(.34,Color("ffb35c"),1.7)
	glow.position.y = .2
	add_child(glow)


func _process(delta: float) -> void:
	if not is_instance_valid(from):
		return
	clock += delta
	var facing := Basis(Vector3.UP,(get_parent() as Node3D).global_rotation.y)
	var size: float = (get_parent() as Node3D).global_basis.get_scale().y
	global_position = from.global_position+facing*drop*size
	global_basis = facing*Basis(Vector3.RIGHT,sin(clock*1.7)*.05)
