extends RefCounted
# The owner's own art comes first. Where a build carries the original models or a rebuilt city, the look's own pieces were
# fitted to the plain stand-ins, so they stay away: such a place only gets the light, the sky, the ground and the road.
const ContentPath = preload("res://content_path.gd")
const SHARE := .25	# this much of a place's slots filled, and the place is theirs
const ROOTS := ["res://archive/","res://assets/archive/","res://texas_ruins/","res://owner_preview/"]
const North = preload("res://world/north/library.gd")


static func owns(world, sector: String) -> bool:
	if sector in ["mission","river_walk"] and world.relief.antone:
		return true
	if sector=="capitol" and world.relief.austin:
		return true
	if sector=="wattz" and not preload("res://world/taylor/plat.gd").candidates(world.resolver).is_empty():
		return true
	if world.resolver.mounted.is_empty():
		return false
	var file: String = ContentPath.file("zones/"+sector+".json")
	var zone: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not zone is Dictionary or zone.get("objects",[]).is_empty():
		return false
	var filled := 0
	for entry: Dictionary in zone.objects:
		if world.resolver.lookup(entry)!="":
			filled += 1
	return filled>=zone.objects.size()*SHARE


# One of their models, or a part of one.
static func theirs(part: Node) -> bool:
	if part is MeshInstance3D and part.mesh!=null and from_them(part.mesh) or part is MultiMeshInstance3D and part.multimesh!=null and part.multimesh.mesh!=null and from_them(part.multimesh.mesh):
		return true
	var node := part
	for i in 8:
		if node==null:
			return false
		if node.has_meta("source_uid") or String(node.get_meta("resolved_path",""))!="" or ROOTS.any(func(root: String) -> bool: return node.scene_file_path.begins_with(root)):
			return true
		node = node.get_parent()
	return false


static func from_them(mesh: Mesh) -> bool:
	return ROOTS.any(func(root: String) -> bool: return mesh.resource_path.begins_with(root))


# The north road of their pack has its own deck, its own stops and its own verges, from 9.5 to 14 kilometres up.
static func north_road(north: float) -> bool:
	return North.country!=null and north>9500. and north<14000.
