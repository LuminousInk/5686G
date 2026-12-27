extends RefCounted

const SIZE := Vector3(.42,.32,.42)
const CLEARANCE := .025


# Use actual physics support, never a predicted relief height.
static func snap(game, at: Vector3) -> Variant:
	var excluded: Array[RID] = [game.player.get_rid()]
	var up := Vector3.UP*(FPSController.STEP+CLEARANCE)
	var foot: Vector3 = game.player.global_position
	var stand: Dictionary = game.ray(foot+up,foot-up,excluded)
	var minimum := cos(game.player.floor_max_angle)
	if stand.is_empty() or stand.normal.y<minimum:
		return blocked(game)
	var body = stand.get("collider")
	var terrain = game.corridor.terrain
	var terrain_rid: RID = terrain.collision.get_rid() if is_instance_valid(terrain) else RID()
	var on_terrain: bool = is_instance_valid(terrain) and (body==terrain or stand.rid==terrain_rid)
	if not on_terrain and not (body is StaticBody3D and not body.has_meta("resource_id") and not body.has_meta("dropped")):
		return blocked(game)
	var highest := -INF
	for offset in [Vector3.ZERO,Vector3(-SIZE.x*.5,0,-SIZE.z*.5),Vector3(-SIZE.x*.5,0,SIZE.z*.5),Vector3(SIZE.x*.5,0,-SIZE.z*.5),Vector3(SIZE.x*.5,0,SIZE.z*.5)]:
		var support: Dictionary = game.ray(at+offset+up,at+offset-up,excluded)
		if support.is_empty() or support.normal.y<minimum:
			return blocked(game)
		# Same RID, or actual Terrain3D identity on both supports across collision cells.
		if support.rid!=stand.rid and not (on_terrain and support.get("collider")==terrain):
			return blocked(game)
		highest = maxf(highest,support.position.y)
	at.y = highest+CLEARANCE
	return at


static func blocked(game) -> Variant:
	game.notify("Drop blocked · Face clear space")
	return null


# Exact spawned center; preserve eye reach and query mask/excluded player only.
static func can_place(game, at: Vector3) -> bool:
	var center := at+Vector3.UP*SIZE.y*.5
	var excluded: Array[RID] = [game.player.get_rid()]
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY,center)
	query.collision_mask = 1
	query.exclude = excluded
	if not game.ray(game.player.camera.global_position,center,excluded).is_empty() or not game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		blocked(game)
		return false
	return true

