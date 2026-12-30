extends "res://gameplay/defense.gd"

# Assaults around built pieces. Hostiles walk a map that knows the walls, and break through when no way is left.
const HARD := ["barricade","corrugated_wall","auto_turret","generator","light"]
const LOOK := 6
var walls := NavigationRegion3D.new()
var ground_faces := NavigationMeshSourceGeometryData3D.new()
var changed := true
var baking := false
var pending_region := -1
var pending_map := -1
var tick := 0


func _ready() -> void:
	super()
	walls.navigation_layers = 4
	add_child(walls)
	NavigationServer3D.parse_source_geometry_data(surface(),ground_faces,game.get_parent())


func surface() -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_height = 1.75
	mesh.agent_radius = .25
	mesh.agent_max_climb = .5
	mesh.filter_baking_aabb = AABB(Vector3(-40,-1,-40),Vector3(80,16,80))
	return mesh


# Runs off the main thread. Only an active assault pays for it.
func bake() -> void:
	if baking:
		changed = true
		return
	changed = false
	if yard.placed.is_empty() and not yard.game.plots.standing():
		walls.navigation_mesh = null
		return
	baking = true
	var source := NavigationMeshSourceGeometryData3D.new()
	source.merge(ground_faces)
	for body in yard.placed.values()+yard.game.plots.bodies.filter(is_instance_valid):
		if body.get_meta("piece","")=="campfire" or body.get_meta("open",false):
			continue
		for shape in body.find_children("*","CollisionShape3D",false,false):
			if shape.disabled or shape.shape==null:
				continue
			source.add_faces(shape.shape.get_debug_mesh().get_faces() if shape.shape is ConvexPolygonShape3D else box_faces(shape.shape.size),body.transform*shape.transform)
	var mesh := surface()
	NavigationServer3D.bake_from_source_geometry_data_async(mesh,source,func():
		if not is_inside_tree():
			baking = false
			return
		pending_region = NavigationServer3D.region_get_iteration_id(walls.get_rid())
		pending_map = NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map)
		walls.navigation_mesh = mesh)


# Godot builds the new region and the map containing it asynchronously. Completing
# the mesh job alone still leaves the old doorway visible to path queries.
func publish_routes() -> void:
	if pending_region<0 or NavigationServer3D.region_get_iteration_id(walls.get_rid())==pending_region:
		return
	if NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map)==pending_map:
		return
	pending_region = -1
	baking = false
	for actor in attackers:
		if is_instance_valid(actor):
			actor.set_meta("repath",0)
			actor.remove_meta("barrier")
	if changed:
		bake()


static func box_faces(size: Vector3) -> PackedVector3Array:
	var box := BoxMesh.new()
	box.size = size
	return box.get_faces()


func begin(groups: Array, open: Array) -> bool:
	yard.hand.drop()
	if not super(groups,open):
		return false
	yard.edit.history.clear()
	bake()
	yard.game.plots.guards.muster(yard.game.plots)
	return true


func route_between(from: Vector3, to: Vector3) -> PackedVector3Array:
	if walls.navigation_mesh:
		var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map,from,to,true,4)
		if path.size()>1 and path[-1].distance_to(to)<1.2:
			return path
	return super(from,to)


func on_lane(at: Vector3) -> bool:
	if at.y>1:
		return false
	for lane in lanes:
		var points := way(lane)
		for n in points.size()-1:
			if Geometry3D.get_closest_point_to_segment(at,points[n],points[n+1]).distance_to(at)<1.6:
				return true
	return false


func advance(enemy: CharacterBody3D) -> void:
	if int(enemy.get_meta("wait"))>0 or yard.placed.is_empty():
		super(enemy)
		return
	show_up(enemy)
	enemy.set_meta("attack",maxi(0,int(enemy.get_meta("attack"))-1))
	# A hostile knocked off balance, in the air or in the middle of a move cannot hit a wall either.
	var brain = enemy.get_node("Brain")
	if brain.stagger>0 or brain.legs.airborne() or brain.ploy.step>=0:
		enemy.get_node("Brain").act()
		return
	if (tick+enemy.get_index())%LOOK==0 or not enemy.has_meta("barrier"):
		enemy.set_meta("barrier",barrier(enemy))
	var point: Vector3 = enemy.get_meta("barrier")
	if yard.placed.has(point):
		enemy.get_node("Brain").face(point)
		if int(enemy.get_meta("attack"))==0:
			enemy.set_meta("attack",45)
			brain.enter("attack")
			if brain.bulk:
				brain.swing()
			yard.damage(point,int(game.enemies[enemy.get_meta("enemy")].game_damage))
		return
	if not enemy.get_node("Brain").act():
		pursue(enemy)


# The piece in this hostile's way, if any.
func barrier(enemy: CharacterBody3D) -> Vector3:
	var bulk: float = enemy.get_node("Brain").bulk
	for point in yard.placed:
		if enemy.position.distance_to(point)<1.1+bulk and yard.placed[point].get_meta("piece") in HARD:
			return point
	var path: PackedVector3Array = enemy.get_meta("path")
	var next := int(enemy.get_meta("next"))
	if next>=path.size():
		# Out of path under a player on an upper floor: bring down whatever holds it up.
		if enemy.has_meta("pursuing") and game.player.position.y-enemy.position.y>1.5:
			var best := 2.4
			var found := Vector3.INF
			for point in yard.placed:
				if absf(point.y-enemy.position.y)<1 and point.distance_to(enemy.position)<best:
					best = point.distance_to(enemy.position)
					found = point
			return found
		return Vector3.INF
	var way := path[next]-enemy.position
	way.y = 0
	if way.length()<.05:
		return Vector3.INF
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.14+bulk,1.05,minf(.55+bulk,way.length()))
	query.shape = box
	query.transform = Transform3D(Basis.looking_at(way),enemy.position+way.normalized()*(.1+box.size.z*.5)+Vector3.UP*1.05)
	query.exclude = [enemy.get_rid(),game.player.get_rid()]
	for hit in get_world_3d().direct_space_state.intersect_shape(query,6):
		if hit.collider.has_meta("piece"):
			return hit.collider.get_meta("at")
	return Vector3.INF


func track(body: StaticBody3D) -> void:
	if body.visible:
		super(body)


func _physics_process(delta: float) -> void:
	if baking:
		publish_routes()
	if not active:
		return
	tick += 1
	if changed and not baking and tick%30==0:
		bake()
	super(delta)
	if not active:
		yard.uses.pump()
		PlotHarvest.harvest(yard.game.plots)
