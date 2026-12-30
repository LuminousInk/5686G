class_name Visuals
extends RefCounted

# Render layer lit by the soft bounce lights.
const BOUNCED := 2


# Installed archive scenes take priority. The redistributable set uses
# identical pivots, in metres. Unknown archive paths keep their old fallback.
const BUNDLED := "res://afterstorm/workshop/"
const SHOP := {
	"weapon/ember.glb":"ember.gltf",
	"weapon/rattler.glb":"rattler.gltf",
	"weapon/sundog.glb":"sundog.gltf",
	"weapon/arcwell.glb":"arcwell.gltf",
	"weapon/zenith.glb":"zenith.gltf",
	"viewmodel/handcraft_preview.glb":"gloves.glb",
	"viewmodel/wrist_unit.gltf":"wrist_unit.gltf",
	"vehicle/truck.gltf":"truck.gltf",
	"prop/locker.gltf":"locker.gltf",
	"prop/workbench.gltf":"workbench.gltf",
	"prop/vehicle_terminal.gltf":"vehicle_terminal.gltf",
	"prop/cot.gltf":"cot.gltf",
	"prop/breach_sign.gltf":"breach_sign.gltf",
	"prop/salvage_crate.gltf":"salvage_crate.gltf"
}


static func source(path: Variant) -> String:
	if not path is String or not path.begins_with("res://"):
		return ""
	if ResourceLoader.exists(path,"PackedScene"):
		return path
	var key: String = path.trim_prefix("res://archive/")
	if SHOP.has(key) and ResourceLoader.exists(BUNDLED+SHOP[key],"PackedScene"):
		return BUNDLED+SHOP[key]
	return ""


# Mount an optional authored scene. Return null when the caller must draw primitives.
static func mount(root: Node3D, spec: Dictionary, required: Array = []) -> Node3D:
	var path := source(spec.get("mesh_path"))
	if path.is_empty():
		return null
	var model := (load(path) as PackedScene).instantiate() as Node3D
	if not model:
		return null
	for id in required:
		if not model.find_child(id,true,false) is Node3D:
			model.free()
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
