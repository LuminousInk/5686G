extends SceneTree

const ORIGINAL := Vector3(27.0, .8, 35.0)
const PROPOSED := Vector3(29.0, .8, 32.0)

func _initialize() -> void:
	call_deferred("run")

func ticks(n: int) -> void:
	for i in range(n):
		await physics_frame

func stop(reason: String) -> void:
	print("BONEYARD_PROBE_HOLD ", reason)
	quit(2)

func collider_of(body: Node) -> CollisionShape3D:
	for child in body.get_children():
		if child is CollisionShape3D:
			return child
	return null

func overlaps(body: CollisionObject3D, shape_node: CollisionShape3D, at: Vector3, exclusions: Array[RID]) -> Array[String]:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape_node.shape
	query.transform = Transform3D(Basis.IDENTITY, at) * shape_node.transform
	query.collision_mask = body.collision_mask
	query.exclude = exclusions
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.margin = 0.0
	var result: Array[String] = []
	for hit in body.get_world_3d().direct_space_state.intersect_shape(query, 64):
		var collider: Object = hit.collider
		if collider is StaticBody3D:
			var name := str(collider.get_path())
			if not name in result:
				result.append(name)
	result.sort()
	return result

func support(game, at: Vector3, exclusions: Array[RID]) -> Dictionary:
	return game.ray(at + Vector3.UP * 3, at - Vector3.UP * 5, exclusions)

func has_services(paths: Array[String]) -> bool:
	for path in paths:
		if path.ends_with("/Services"):
			return true
	return false

func run() -> void:
	var scene := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await ticks(30)
	var game = scene.get_node("Game")
	var world = game.corridor
	var car: VehicleBody3D = game.car
	var player: CharacterBody3D = game.player
	var body_shape := collider_of(car)
	var player_shape := collider_of(player)
	if body_shape == null or player_shape == null or not body_shape.shape is BoxShape3D or not player_shape.shape is CapsuleShape3D:
		stop("unexpected source shapes")
		return
	if not body_shape.shape.size.is_equal_approx(Vector3(1.85,.86,3.8)) or not body_shape.position.is_equal_approx(Vector3(0,.32,0)):
		stop("unexpected authored car body")
		return
	if not is_equal_approx(player_shape.shape.radius,.32) or not is_equal_approx(player_shape.shape.height,1.8):
		stop("unexpected authored player capsule")
		return
	var catalog: Dictionary = world.sectors.catalog
	var row: Dictionary = catalog["boneyard"]
	if not Vector2(row.xz[0],row.xz[1]).is_equal_approx(Vector2.ZERO) or not Vector3(row.vehicle_spawn[0],row.vehicle_spawn[1],row.vehicle_spawn[2]).is_equal_approx(PROPOSED):
		stop("source catalog differs")
		return
	# Use authentic streamer publication, even when corridor is inactive at depot.
	world.refresh(Vector3.ZERO)
	for i in range(300):
		if world.sectors.loaded.has("boneyard") and not world.sectors.building.has("boneyard"):
			break
		await process_frame
	if not world.sectors.loaded.has("boneyard") or world.sectors.building.has("boneyard"):
		stop("Boneyard sector not fully published")
		return
	await ticks(3)
	var marker: Marker3D = world.sectors.loaded["boneyard"].get_node("VehicleSpawn")
	var actual_original: Vector3 = world.sectors.location("boneyard", [27,.8,35])
	if not marker.global_position.is_equal_approx(PROPOSED) or not actual_original.is_equal_approx(ORIGINAL):
		stop("original marker/location grade mismatch " + str(marker.global_position))
		return
	var actual_proposed: Vector3 = world.sectors.location("boneyard", [29,.8,32])
	var old_player: Vector3 = world.sectors.location("boneyard", [30,.5,35])
	var new_player: Vector3 = world.sectors.location("boneyard", [32,.5,32])
	if not actual_proposed.is_equal_approx(PROPOSED):
		stop("candidate local grade mismatch")
		return
	var exclusions: Array[RID] = [car.get_rid(), player.get_rid()]
	var old_hits := overlaps(car, body_shape, actual_original, exclusions)
	var old_walk := overlaps(player, player_shape, old_player, exclusions)
	var new_hits := overlaps(car, body_shape, actual_proposed, exclusions)
	var new_walk := overlaps(player, player_shape, new_player, exclusions)
	var old_support := support(game, actual_original, exclusions)
	var new_support := support(game, actual_proposed, exclusions)
	print("SOURCE_MARKER ", marker.global_position, " SOURCE_CAR_STATIC ", old_hits, " SOURCE_PLAYER_STATIC ", old_walk)
	print("CANDIDATE_MARKER ", actual_proposed, " CANDIDATE_CAR_STATIC ", new_hits, " CANDIDATE_PLAYER_STATIC ", new_walk)
	print("SOURCE_SUPPORT ", old_support.get("collider"), " CANDIDATE_SUPPORT ", new_support.get("collider"))
	if not has_services(old_hits):
		stop("original authored Services overlap not reproduced in shape query")
		return
	if not new_hits.is_empty() or not new_walk.is_empty():
		stop("candidate scene overlaps an actual static body")
		return
	if new_support.is_empty() or new_support.collider.name != &"DepotYard" or absf(new_support.position.y)>.02:
		stop("candidate lacks native permanent apron support")
		return
	# Use existing discovery verb, not a forged persisted save.
	world.discover(Vector3.ZERO)
	if not "boneyard" in game.progress.beacons or car.driving:
		stop("travel prerequisites")
		return
	# Actual source candidate should already use the synchronized new marker and index.
	if not world.travel("boneyard"):
		stop("candidate travel refused")
		return
	if not car.position.is_equal_approx(actual_proposed) or not player.position.is_equal_approx(new_player):
		stop("candidate travel pose differs")
		return
	await ticks(180)
	var car_end: Vector3 = car.position
	var player_end: Vector3 = player.position
	var final_support := support(game, car_end, exclusions)
	var final_player_support := support(game, player_end, exclusions)
	var final_hits := overlaps(car, body_shape, car_end, exclusions)
	var final_walk := overlaps(player, player_shape, player_end, exclusions)
	print("SETTLED car=",car_end," v=",car.linear_velocity," player=",player_end," v=",player.velocity," floor=",player.is_on_floor())
	print("SETTLED_STATIC car=",final_hits," player=",final_walk," support=",final_support.get("collider")," player_support=",final_player_support.get("collider"))
	# A settled body can touch support; do not misclassify contact with the floor itself.
	for hit in final_hits:
		if not hit.ends_with("/DepotYard"):
			stop("settled car penetrates non-apron static body")
			return
	for hit in final_walk:
		if not hit.ends_with("/DepotYard"):
			stop("settled player penetrates non-apron static body")
			return
	var horizontal := Vector2(car_end.x-actual_proposed.x,car_end.z-actual_proposed.z).length()
	if horizontal>.25 or car.linear_velocity.length()>.25 or final_support.is_empty() or final_support.collider.name != &"DepotYard" or not player.is_on_floor() or final_player_support.is_empty() or final_player_support.collider.name != &"DepotYard":
		stop("candidate failed stable native settling")
		return
	print("BONEYARD_SPAWN_PASS source overlap and candidate actual travel/settling reproduced; default scene only")
	quit(0)
