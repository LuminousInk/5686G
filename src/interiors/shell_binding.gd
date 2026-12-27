extends Node3D

# The shell is built in the resolver anchor's frame. Only immutable architecture
# lives in this PackedScene. The marker, door and all loot have separate lifetimes.
@export var anchor_tag: String
@export var room_size: Vector3
@export var opening: Vector2


func _ready() -> void:
	var marker := get_parent()
	if not marker is Marker3D or not marker.name.begins_with("Room_"):
		return
	for node in marker.get_children():
		if node is ReflectionProbe:
			node.position = $FloorCenter.position+Vector3.UP*room_size.y*.5
			node.size = room_size
	if anchor_tag=="blast_bunker":
		preload("res://interiors/bunker_facing.gd").new().install(self)
	var sector := marker.get_parent()
	for part in sector.get_children():
		align_part(part)
	if anchor_tag in ["mart_shell","reactor_control"]:
		sector.child_entered_tree.connect(align_part)


func align_part(part: Node) -> void:
	if not part is StaticBody3D or not part.has_meta("asset_tag") or part.has_meta("dropped"):
		return
	var key: String = part.get_meta("asset_tag").get_slice(".",1)
	if key==anchor_tag:
		if "Room_"+str(part.get_meta("instance_id"))!=get_parent().name:
			return
		match key:
			"blast_bunker":
				# Its old massing box occupies the entire bunker, including the door.
				if part.get_meta("placeholder_pending",false):
					part.get_node("VisualRoot").hide()
					part.collision_layer = 0
			"vault25_door","corporate_vault":
				fit_gate(part)
			"reactor_control":
				part.global_position = $FloorCenter.global_position
	elif anchor_tag=="mart_shell" and key in ["aisle","food","water","shopping_cart"]:
		# Keep authored aisle and pickup spacing on the raised slab. Restored
		# player drops have no transform until the delta listener receives them.
		if not str(part.get_meta("instance_id","")).begins_with("mart_"):
			return
		var p := to_local(part.global_position)
		p.y = $FloorCenter.position.y
		if key=="shopping_cart":
			p.z = $Threshold.position.z-1.3
		part.global_position = to_global(p)
	elif anchor_tag=="reactor_control" and key=="odessa":
		part.global_position = to_global($FloorCenter.position+Vector3(-2.8,0,2.4))


func fit_gate(part: StaticBody3D) -> void:
	# Preserve the interactable body and saved ID. Never edit cached shared meshes.
	part.global_position = $Threshold.global_position
	var fit := Vector3(opening.x-.04,opening.y-.03,.36)
	if part.get_meta("placeholder_pending",false):
		var size: Array = part.get_meta("fallback_greybox").size
		part.get_node("VisualRoot").scale = fit/Vector3(size[0],size[1],size[2])
	for child in part.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var shape := BoxShape3D.new()
			shape.size = fit
			child.shape = shape
			child.position = Vector3.UP*fit.y*.5
