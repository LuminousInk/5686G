extends RefCounted
## Share immutable geometry between wearers. Each keeps its own imported Skin,
## skeleton, animation player and material overrides. Detach before freeing.

var originals: Array[MeshInstance3D] = []
var meshes: Array[MeshInstance3D] = []
var digest := ""
var active := false
var wearer: RefCounted


static func _ready_to_attach(item: MeshInstance3D, actor) -> bool:
	if not item.skin or not item.visible or item.skin.get_bind_count() != actor.binds or \
			not item.is_inside_tree() or item.get_node_or_null(item.skeleton) != actor.skeleton:
		return false
	for i in item.get_blend_shape_count():
		if item.get_blend_shape_value(i) != 0.0:
			return false
	return true


func attach(actor, packet) -> bool:
	if not meshes.is_empty() or not packet or not actor or actor.display_instance != 0:
		return false
	var matched: Array[ArrayMesh] = packet.resolve(actor)
	if matched.is_empty():
		return false
	for item in actor.meshes:
		if not _ready_to_attach(item, actor):
			return false
	for i in matched.size():
		var original: MeshInstance3D = actor.meshes[i]
		var display := MeshInstance3D.new()
		display.name = "Detail%d" % i
		display.hide()
		display.mesh = matched[i]
		display.layers = original.layers
		display.cast_shadow = original.cast_shadow
		display.transform = original.transform
		display.skin = original.skin
		display.skeleton = original.skeleton
		display.material_override = original.get_active_material(0)
		original.get_parent().add_child(display)
		originals.append(original)
		meshes.append(display)
		if display.get_node_or_null(display.skeleton) != actor.skeleton:
			detach()
			return false
	digest = packet.digest
	wearer = actor
	wearer.display_instance = get_instance_id()
	select(true)
	return true


func select(enabled: bool) -> void:
	for i in meshes.size():
		meshes[i].visible = enabled
		originals[i].visible = not enabled
	active = enabled


func visible_on_rig() -> bool:
	if not active or meshes.is_empty() or meshes.size() != originals.size() or not wearer:
		return false
	for i in meshes.size():
		var item := meshes[i]
		var base := originals[i]
		if not is_instance_valid(item) or not is_instance_valid(base) or not item.is_visible_in_tree() or \
				base.visible or not item.mesh or item.skin != base.skin or \
				item.get_node_or_null(item.skeleton) != wearer.skeleton:
			return false
	return true


func detach() -> void:
	for mesh in meshes:
		if is_instance_valid(mesh):
			mesh.free()
	for original in originals:
		if is_instance_valid(original):
			original.show()
	originals.clear()
	meshes.clear()
	if wearer:
		wearer.display_instance = 0
		wearer = null
	digest = ""
	active = false
