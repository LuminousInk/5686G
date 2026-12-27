extends NavigationRegion3D

const REPATH := 20

var game
var yard
var waves: Array
var active := false
var completed := 0
var attackers := []
var shots := 0
var lanes: Array
var routes := []


func _ready() -> void:
	yard = get_parent()
	game = yard.game
	waves = game.data("enemies/roundhouse_waves").waves
	lanes = game.data("zones/roundhouse_greybox").yard.lanes
	# Separate walkable strips keep each assault in its freight aisle.
	var mesh := NavigationMesh.new()
	var vertices := PackedVector3Array()
	for lane in lanes:
		var a := ground(lane.entry)
		var b := ground(lane.end)
		var side := (b-a).normalized().cross(Vector3.UP)*.85
		vertices.append_array([a-side,a+side,b+side,b-side])
	mesh.vertices = vertices
	for i in lanes.size():
		var j := 4*i
		mesh.add_polygon(PackedInt32Array([j,j+1,j+2,j+3]))
	navigation_mesh = mesh
	# Keep lane traffic on layer 1. Switch to the baked yard for pursuit at the apron.
	var pursuit := NavigationRegion3D.new()
	pursuit.navigation_layers = 2
	var surface := NavigationMesh.new()
	surface.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	surface.agent_height = 2
	surface.agent_radius = .5
	surface.agent_max_climb = .5
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(surface,source,game.get_parent())
	NavigationServer3D.bake_from_source_geometry_data(surface,source)
	pursuit.navigation_mesh = surface
	add_child(pursuit)


func ground(point: Array) -> Vector3:
	return Vector3(point[0],0,point[1])


func counts() -> Array:
	var totals := [0,0,0]
	for enemy in attackers:
		if is_instance_valid(enemy) and game.targets.has(enemy):
			totals[enemy.get_meta("lane")] += 1
	return totals


func start_wave() -> bool:
	if active or completed >= waves.size() or game.hp<=0:
		return false
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	routes.clear()
	for lane in lanes:
		var start := ground(lane.entry)
		var end := ground(lane.end)
		var path := NavigationServer3D.map_get_path(map,start,end,true)
		if path.size()<2 or path[0].distance_to(start)>.05 or path[-1].distance_to(end)>.05:
			return false
		routes.append(path)
	var spacing := int(waves[completed].get("spacing",30))
	for group in waves[completed].groups:
		for i in int(group.count):
			var index := attackers.size()
			var lane := (index+completed)%lanes.size()
			var enemy = game.spawn_enemy(group.enemy_id,routes[lane][0],group.get("mesh_path",""))
			enemy.set_meta("lane",lane)
			enemy.set_meta("path",routes[lane])
			enemy.set_meta("wait",floori(float(index)/lanes.size())*spacing)
			enemy.set_meta("next",1)
			enemy.set_meta("repath",REPATH)
			enemy.set_meta("attack",0)
			enemy.visible = index<lanes.size()
			enemy.collision_layer = 1 if enemy.visible else 0
			attackers.append(enemy)
	active = true
	game.notify("Wave %d   ·   East + West + South" % (completed+1))
	return true


func route_between(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map,from,to,true,2)


func advance(enemy: CharacterBody3D) -> void:
	var wait := int(enemy.get_meta("wait"))
	if wait > 0:
		enemy.set_meta("wait",wait-1)
		return
	enemy.visible = true
	enemy.collision_layer = 1
	var damage := int(game.enemies[enemy.get_meta("enemy")].game_damage)
	var cooldown := maxi(0,int(enemy.get_meta("attack"))-1)
	enemy.set_meta("attack",cooldown)
	var reach := 2.6 if enemy.get_meta("enemy")=="mutant_rammer" else 1.1
	for point in yard.placed.keys():
		if enemy.position.distance_to(point)<reach:
			if cooldown==0:
				batter(point,damage)
				enemy.set_meta("attack",45)
			return
	if not enemy.get_node("Brain").act():
		pursue(enemy)


func batter(point: Vector3, damage: int) -> void:
	var body: StaticBody3D = yard.placed[point]
	var hp := int(body.get_meta("hp"))-damage
	body.set_meta("hp",hp)
	if hp<=0:
		yard.remove_piece(point)


# Nearest structure with a clear line from the muzzle, or null.
func exposed(shooter: CharacterBody3D, muzzle: Vector3, reach: float):
	var points: Array = yard.placed.keys().filter(func(p): return shooter.position.distance_to(p)<=reach)
	points.sort_custom(func(a,b): return shooter.position.distance_squared_to(a)<shooter.position.distance_squared_to(b))
	for point in points:
		if game.ray(muzzle,point+Vector3.UP*.4,[shooter.get_rid()]).get("collider")==yard.placed[point]:
			return point
	return null


# Hold behind another vehicle in the same lane.
func queued(enemy: CharacterBody3D) -> bool:
	for other in attackers:
		if other==enemy:
			return false
		if is_instance_valid(other) and game.targets.has(other) and other.get_meta("lane")==enemy.get_meta("lane") \
				and game.enemies[other.get_meta("enemy")].has("mounts") and enemy.position.distance_to(other.position)<4.6:
			return true
	return false


func pursue(enemy: CharacterBody3D) -> void:
	var repath := int(enemy.get_meta("repath"))-1
	if repath <= 0 and (enemy.has_meta("pursuing") or int(enemy.get_meta("next")) >= enemy.get_meta("path").size()):
		enemy.set_meta("pursuing",true)
		enemy.set_meta("path",route_between(enemy.position,game.player.position))
		enemy.set_meta("next",1)
		repath = REPATH
	enemy.set_meta("repath",repath)
	var path: PackedVector3Array = enemy.get_meta("path")
	var next := int(enemy.get_meta("next"))
	if next >= path.size():
		return
	var goal := Vector3(path[next].x,enemy.position.y,path[next].z)
	if enemy.position.distance_to(goal)>.01:
		enemy.look_at(goal)
	enemy.position = enemy.position.move_toward(goal,enemy.get_node("Brain").spec.speed/60.0)
	# Navigation cells are coarse. Keep the feet on the actual collision surface.
	var floor_hit: Dictionary = game.ray(enemy.position+Vector3.UP*.6,enemy.position+Vector3.DOWN,[enemy.get_rid(),game.player.get_rid()])
	if not floor_hit.is_empty():
		enemy.position.y = floor_hit.position.y
	if enemy.position.distance_to(Vector3(goal.x,enemy.position.y,goal.z))<.01:
		enemy.set_meta("next",next+1)


func track(body: StaticBody3D) -> void:
	var yaw: Node3D = body.get_meta("yaw")
	var pitch: Node3D = body.get_meta("pitch")
	var origin := pitch.global_position
	var best := 12.0
	var target: CharacterBody3D
	for enemy in attackers:
		if not game.targets.has(enemy) or not enemy.visible:
			continue
		var center: Vector3 = enemy.position+Vector3.UP
		if origin.distance_to(center) >= best:
			continue
		if game.ray(origin,center,[body.get_rid()]).get("collider") == enemy:
			best = origin.distance_to(center)
			target = enemy
	var remaining := maxi(0,int(body.get_meta("cooldown"))-1)
	body.set_meta("cooldown",remaining)
	if target:
		var aim := target.global_position+Vector3.UP
		yaw.look_at(Vector3(aim.x,yaw.global_position.y,aim.z))
		pitch.look_at(aim)
		if remaining==0:
			game.hurt(target,int(yard.specs.auto_turret.defense_rating)+game.progress.bonus("turret"))
			body.set_meta("cooldown",18)
			shots += 1
			game.audio.cue("combat.turret_spinup")


func _physics_process(_delta: float) -> void:
	if not active:
		return
	for enemy in attackers.duplicate():
		if not is_instance_valid(enemy) or not game.targets.has(enemy):
			attackers.erase(enemy)
		else:
			advance(enemy)
	for body in yard.placed.values():
		if body.has_meta("yaw") and body.get_meta("powered",false):
			track(body)
	if attackers.is_empty():
		active = false
		completed += 1
		game.notify("Wave %d clear" % completed)
