class_name Visuals
extends RefCounted

# Render layer lit by the soft bounce lights.
const BOUNCED := 2
const OwnerYard = preload("res://private_preview/owner_derived_yard.gd")


# Mount an optional authored scene. Return null when the caller must draw primitives.
static func mount(root: Node3D, spec: Dictionary, required: Array = []) -> Node3D:
	var path = spec.get("mesh_path")
	if not path is String or not path.begins_with("res://"):
		return null
	var instance: Node
	if OwnerYard.handles(path):
		instance = OwnerYard.make(path)
	else:
		if not ResourceLoader.exists(path,"PackedScene"):
			return null
		instance = (load(path) as PackedScene).instantiate()
	if not instance is Node3D:
		if instance:
			instance.free()
		return null
	var model := instance as Node3D
	for id in required:
		if not model.find_child(id,true,false) is Node3D:
			model.free()
			if OwnerYard.handles(path):OwnerYard.fail("required scene node "+str(id)+" absent from "+path)
			return null
	for part in model.find_children("*","GeometryInstance3D",true,false):
		part.layers |= BOUNCED
	root.add_child(model)
	return model


static func pivot(parent: Node3D, id: String, offset := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = id
	node.position = offset
	parent.add_child(node)
	return node
