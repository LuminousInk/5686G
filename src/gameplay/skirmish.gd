class_name Skirmish
extends Node3D

# A fight away from the yard. Hostiles stand about until they see or hear the player, then fight like any raid.
# var s := Skirmish.begin(game,[{"enemy":"skitter","at":Vector3(150,0,70)}],Vector3(150,0,60),40); await s.cleared
signal cleared
signal alerted
const LAYER := 8
const STRIDE := 2.0
# Rays a tick while feeling out the ground for the map.
const SWEEP := 220
static var running := []
var game
var center := Vector3.ZERO
var radius := 40.0
var attackers := []
var squad: Squad
var region := NavigationRegion3D.new()
var heights := PackedFloat32Array()
var across := 0
var baked := false
var over := false


static func begin(session, rows: Array, around: Vector3, wide: float) -> Skirmish:
	var fight := Skirmish.new()
	fight.game = session
	fight.center = around
	fight.radius = wide
	fight.name = "Skirmish"
	session.add_child(fight)
	fight.squad = Squad.new(fight,session)
	fight.squad.alert = false
	for row in rows:
		fight.add(row.enemy,row.at)
	return fight


# Every hostile in every field fight, for the truck and anything else that asks.
static func everyone(session) -> Array:
	var all := []
	for fight in running:
		if is_instance_valid(fight) and fight.game==session:
			all += fight.attackers
	return all


func _ready() -> void:
	running.append(self)
	region.navigation_layers = LAYER
	add_child(region)
	across = ceili((radius+10)*2/STRIDE)+1


func _exit_tree() -> void:
	running.erase(self)


func add(id: String, at: Vector3) -> CharacterBody3D:
	var enemy: CharacterBody3D = game.spawn_enemy(id,foot(at))
	for pair in [["lane",0],["path",PackedVector3Array()],["wait",0],["next",1],["repath",0],["attack",0],["pursuing",true],["skirmish",self]]:
		enemy.set_meta(pair[0],pair[1])
	enemy.rotation.y = randf()*TAU
	attackers.append(enemy)
	squad.enlist(enemy.get_node("Brain"))
	return enemy


func reinforce(groups: Array) -> void:
	for group in groups:
		for i in int(group.count):
			var angle := randf()*TAU
			add(group.enemy_id,center+Vector3(cos(angle),0,sin(angle))*radius*.8)
	squad.rouse(game.player.position)


# Height of the open ground, off the collision surface when it is there and off the land's own plan when it is not.
func foot(at: Vector3) -> Vector3:
	var hit: Dictionary = game.ray(at+Vector3.UP*3,at+Vector3.DOWN*8,squad.rids+[game.player.get_rid()])
	return hit.position if hit and hit.normal.y>.6 else Vector3(at.x,plan_height(at.x,at.z),at.z)


func plan_height(x: float, z: float) -> float:
	if absf(x)<90 and absf(z)<90:
		return 0
	return game.town.streets.height(x,z)


# Take the ground's shape a few rays at a time, then bake on a worker thread.
func sweep() -> void:
	var from := center-Vector3(1,0,1)*(across-1)*STRIDE*.5
	for i in SWEEP:
		var n := heights.size()
		if n>=across*across:
			bake()
			return
		var x := from.x+(n%across)*STRIDE
		var z := from.z+(n/across)*STRIDE
		var plan := plan_height(x,z)
		var hit: Dictionary = game.ray(Vector3(x,plan+1.2,z),Vector3(x,plan-3,z),[game.player.get_rid()])
		heights.append(hit.position.y if hit and not hit.collider is CharacterBody3D else plan)


func bake() -> void:
	baked = true
	var from := center-Vector3(1,0,1)*(across-1)*STRIDE*.5
	var faces := PackedVector3Array()
	var at := func(x: int, z: int) -> Vector3: return Vector3(from.x+x*STRIDE,heights[z*across+x],from.z+z*STRIDE)
	for z in across-1:
		for x in across-1:
			faces.append_array([at.call(x,z),at.call(x+1,z),at.call(x,z+1),at.call(x+1,z),at.call(x+1,z+1),at.call(x,z+1)])
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	# Keep Recast's contour edges within four terrain samples. An unlimited
	# edge crossed the whole road cut and produced two overlapping triangles
	# with three neighbours sharing one side in the approach to the truck.
	mesh.edge_max_length = STRIDE*4.
	mesh.agent_height = 1.75
	mesh.agent_radius = .5
	mesh.agent_max_climb = .5
	mesh.filter_baking_aabb = AABB(center-Vector3(radius+10,12,radius+10),Vector3(radius+10,14,radius+10)*2)
	var source := NavigationMeshSourceGeometryData3D.new()
	source.add_faces(faces,Transform3D.IDENTITY)
	for body in solids():
		var part := NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(mesh,part,body)
		source.merge(part)
	NavigationServer3D.bake_from_source_geometry_data_async(mesh,source,func():
		if is_instance_valid(self) and is_inside_tree():
			region.navigation_mesh = mesh)


# Fixed things that stand inside the ring. The terrain and the long road strips are already in the sweep.
func solids() -> Array:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(radius*2+16,24,radius*2+16)
	query.shape = box
	query.transform.origin = center+Vector3.UP*(plan_height(center.x,center.z)+10)*Vector3(0,1,0)-Vector3(0,center.y,0)
	var found := {}
	for hit in get_world_3d().direct_space_state.intersect_shape(query,512):
		var body: Object = hit.collider
		if body is StaticBody3D and not ("Pavement" in String(body.name) or body.name==&"Streets"):
			found[body] = true
	return found.keys()


func route_between(from: Vector3, to: Vector3) -> PackedVector3Array:
	if not region.navigation_mesh:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map,from,to,true,LAYER)


func _physics_process(_delta: float) -> void:
	if over:
		return
	if not baked:
		sweep()
	squad.tick()
	for enemy in attackers.duplicate():
		if not is_instance_valid(enemy):
			# Swept away by a load or a restart, not beaten.
			attackers.erase(enemy)
			end()
			return
		if not game.targets.has(enemy):
			attackers.erase(enemy)
			if int(enemy.get_meta("hp"))>0:
				end()
				return
			continue
		advance(enemy)
	if attackers.is_empty():
		over = true
		cleared.emit()


func advance(enemy: CharacterBody3D) -> void:
	# The truck's siege holds the walk for a tick with this count.
	var wait := int(enemy.get_meta("wait"))
	if wait>0:
		enemy.set_meta("wait",wait-1)
		return
	var brain = enemy.get_node("Brain")
	var ploy: Ploy = brain.ploy
	if ploy.step<0 and not brain.legs.airborne() and squad.alert and strayed(enemy):
		brain.enter("rush")
		brain.legs.go(ploy.home,.8)
		return
	if not brain.act():
		brain.legs.go(ploy.destination(),ploy.pace,ploy.weave)


# Nobody chases past the ring. With the player well outside it everyone goes home and stands down.
func strayed(enemy: CharacterBody3D) -> bool:
	var away := Vector2(game.player.position.x-center.x,game.player.position.z-center.z).length()
	if away>radius+22:
		if squad.fresh>300:
			squad.alert = false
			squad.known = Vector3.INF
		return enemy.position.distance_to(enemy.get_node("Brain").ploy.home)>2
	return Vector2(enemy.position.x-center.x,enemy.position.z-center.z).length()>radius+6


func end() -> void:
	over = true
	for enemy in attackers:
		if is_instance_valid(enemy):
			game.targets.erase(enemy)
			enemy.queue_free()
	attackers.clear()
	queue_free()
