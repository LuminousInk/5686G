extends RefCounted

# One draw per baked submesh, even when a batch covers many placements.
# Track actual mesh resources so two copies of one part cannot stand in
# for two different submeshes of the same scene.
var pending := {}


func expect(key: String, scene: PackedScene) -> bool:
	if not scene or pending.has(key):
		return false
	var state := scene.get_state()
	var meshes: Array[ArrayMesh] = []
	for i in range(1,state.get_node_count()):
		if state.get_node_type(i)!=&"MeshInstance3D":
			continue
		for j in state.get_node_property_count(i):
			if state.get_node_property_name(i,j)==&"mesh":
				var mesh := state.get_node_property_value(i,j) as ArrayMesh
				if not mesh:
					return false
				meshes.append(mesh)
				break
	if meshes.is_empty():
		return false
	pending[key] = meshes
	return true


func claim(key: String, mesh: Mesh) -> bool:
	if not pending.has(key) or mesh not in pending[key]:
		return false
	pending[key].erase(mesh)
	if pending[key].is_empty():
		pending.erase(key)
	return true
