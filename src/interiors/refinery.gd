extends Node

# Optional exterior layer for Poseidon. Decorate only the unresolved resolver
# bodies once they arrive. Sector interactions, room bakes and GLBs stay separate.
const TARGETS := ["refinery_tower","flare_stack","oil_tank","catwalk","pumpjack_rusted","pump_beam"]
@export var enabled := true
@export var shapes := {}
var waiting := []
var layout := preload("res://interiors/plant_layout.gd").new()
var task := -1
var groups := {}
var jobs := []


func _ready() -> void:
	set_process(false)
	if not enabled or not get_parent().get_parent() is Marker3D:
		return
	task = WorkerThreadPool.add_task(layout.prepare)
	var sector := get_parent().get_parent().get_parent()
	for child in sector.get_children():
		enqueue(child)
	sector.child_entered_tree.connect(enqueue)


func enqueue(part: Node) -> void:
	if not part is StaticBody3D or not part.get_meta("placeholder_pending",false):
		return
	if str(part.get_meta("asset_tag","")).get_slice(".",1) in TARGETS:
		waiting.append(part)
		set_process(true)


func _exit_tree() -> void:
	if task!=-1:
		WorkerThreadPool.wait_for_task_completion(task)


func _process(_delta: float) -> void:
	if task!=-1:
		if not WorkerThreadPool.is_task_completed(task):
			return
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		return
	if jobs.is_empty() and not waiting.is_empty():
		queue_detail(waiting.pop_front())
	if not jobs.is_empty():
		jobs.pop_front().call()
	set_process(not (jobs.is_empty() and waiting.is_empty()))


func queue_detail(part: StaticBody3D) -> void:
	if not is_instance_valid(part) or not part.get_meta("placeholder_pending",false):
		return
	var key: String = part.get_meta("asset_tag").get_slice(".",1)
	if key in ["refinery_tower","flare_stack"]:
		key = str(part.get_meta("instance_id")).trim_prefix("poseidon_")
	if not layout.catalog.has(key):
		return
	var data: Dictionary = layout.catalog[key]
	var visual: Node3D = part.get_node("VisualRoot")
	for kind in data.buffers:
		jobs.append(publish.bind(visual,key,kind))
	for pose in data.signs:
		jobs.append(label.bind(visual,pose))
	jobs.append(finish.bind(part,visual,data))


func publish(visual: Node3D,key: String,kind: String) -> void:
	if not is_instance_valid(visual):
		return
	var id := key+"."+kind
	if not groups.has(id):
		var buffer: PackedFloat32Array = layout.catalog[key].buffers[kind]
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_colors = true
		group.mesh = shapes[kind]
		group.instance_count = buffer.size()/16
		group.buffer = buffer
		groups[id] = group
	var node := MultiMeshInstance3D.new()
	node.multimesh = groups[id]
	node.name = kind
	node.visibility_range_end = 900
	node.visibility_range_end_margin = 30
	visual.add_child(node)


func finish(part: StaticBody3D,visual: Node3D,data: Dictionary) -> void:
	if not is_instance_valid(visual):
		return
	visual.get_child(0).hide()
	if data.size==Vector3.ZERO:
		return
	for child in part.get_children():
		if child is CollisionShape3D:
			var box := BoxShape3D.new()
			box.size = data.size
			child.shape = box
			child.position.y = data.size.y*.5+data.bottom


func label(visual: Node3D,pose: Transform3D) -> void:
	if not is_instance_valid(visual):
		return
	var sign := Label3D.new()
	sign.transform = pose
	sign.text = "POSEIDON"
	sign.font_size = 116
	sign.pixel_size = .026
	sign.outline_size = 5
	sign.modulate = Color(3.8,.19,.065)
	sign.outline_modulate = Color("4b130d")
	sign.visibility_range_end = 720
	visual.add_child(sign)
