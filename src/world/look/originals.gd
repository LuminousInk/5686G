extends RefCounted
# The owner's own art comes first. Where a build carries the original models or a rebuilt city, the look's own pieces were
# fitted to the plain stand-ins, so they stay away: such a place only gets the light, the sky, the ground and the road.
const ContentPath = preload("res://content_path.gd")
const SHARE := .25	# this much of a place's slots filled, and the place is theirs
const ROOTS := ["res://archive/","res://assets/archive/","res://texas_ruins/","res://owner_preview/"]
const North = preload("res://world/north/library.gd")
const South = preload("res://world/south/roads.gd")


static func owns(world, sector: String) -> bool:
	if sector=="mission" and preload("res://world/owner_mission/kit.gd").selected():
		return true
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
static func theirs(part: Node, include_actors := false) -> bool:
	if part is MeshInstance3D and part.mesh!=null and from_them(part.mesh) or part is MultiMeshInstance3D and part.multimesh!=null and part.multimesh.mesh!=null and from_them(part.multimesh.mesh):
		return true
	var node := part
	while is_instance_valid(node):
		if node.has_meta("source_uid") or String(node.get_meta("resolved_path",""))!="" or ROOTS.any(func(root: String) -> bool: return node.scene_file_path.begins_with(root)):
			return true
		for key: StringName in node.get_meta_list():
			if str(key).begins_with("owner_original_") or str(key).begins_with("owner_derived_"):
				return true
		if include_actors:
			var tag := str(node.get_meta("asset_tag",""))
			if not str(node.get_meta("person","")).is_empty() or not str(node.get_meta("enemy","")).is_empty() or tag.begins_with("npc.") or tag.begins_with("enemy.") or tag.begins_with("mutant.") or node is CharacterBody3D or node is Skeleton3D:
				return true
			if node is MeshInstance3D and node.skin!=null:
				return true
		node = node.get_parent()
	return false

static func from_them(mesh: Mesh) -> bool:
	return ROOTS.any(func(root: String) -> bool: return mesh.resource_path.begins_with(root))


# The north road of their pack has its own deck, its own stops and its own verges, from 9.5 to 14 kilometres up.
static func north_road(north: float) -> bool:
	return North.country!=null and north>9500. and north<14000.

# Exact already-published owner road resource identity; no mount or load here.
static func road_deck(texture: Variant) -> bool:
	return texture!=null and (texture==North.country or South.maps.values().has(texture))


# Atlas -Z is northing. Test the complete transformed mesh/box interval, not
# the centre, so a long trailer cannot reach into the original road pack.
static func north_bounds(bounds: AABB) -> bool:
	return North.country!=null and -bounds.position.z>9500. and -bounds.end.z<14000.
