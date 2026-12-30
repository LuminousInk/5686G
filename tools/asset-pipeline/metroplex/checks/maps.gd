extends SceneTree

# A GLB import can succeed while dropping external textures. Verify the
# actual bound GPU resources against the per-model image receipts.
const KIT := "res://archive/metroplex/"
var pool := {}
var references := 0
var failed := 0


func _initialize() -> void:
	var records: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KIT+"index.json"))
	for role in records:
		if not model(role,records[role]):
			failed += 1
			print("Bad map binding ",role)
	print("MAPS models=",records.size()," bound=",references," unique=",pool.size()," failed=",failed)
	quit(int(failed>0 or references==0 or pool.is_empty()))


func model(role: String, record: Dictionary) -> bool:
	var scene := load(KIT+role+".glb") as PackedScene
	if not scene or not record.has("images"):
		return false
	var root_node := scene.instantiate()
	var nodes := root_node.find_children("*","MeshInstance3D",true,false)
	if nodes.size()!=1:
		root_node.free()
		return false
	var source: Mesh = nodes[0].mesh
	root_node.free()
	if source.get_surface_count()!=int(record.surfaces):
		return false
	var used := {}
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as BaseMaterial3D
		if not mat:
			return false
		for slot in BaseMaterial3D.TEXTURE_MAX:
			var map := mat.get_texture(slot)
			if not map:
				continue
			var key := map.resource_path.get_file()
			if not record.images.has(key) or map.resource_path!=KIT+"maps/"+key:
				print("Unexpected map ",map.resource_path)
				return false
			if maxi(map.get_width(),map.get_height())>2048 or not map.get_rid().is_valid():
				return false
			if pool.has(key) and pool[key]!=map:
				print("Duplicate map ",key)
				return false
			pool[key] = map
			used[key] = true
			references += 1
	if used.size()!=record.images.size():
		print("Missing maps ",record.images.size()-used.size())
		return false
	return true
