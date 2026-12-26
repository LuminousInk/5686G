extends NavigationRegion3D

const MELEE := 2.5
const REPATH := 20

var game
var yard
var waves: Array
var active := false
var completed := 0
var attackers := []
var shots := 0
var route := PackedVector3Array()


func _ready() -> void:
	yard = get_parent()
	game = yard.game
	waves = game.data("enemies/roundhouse_waves").waves
	# Bake walkable ground from the static colliders so attackers route around walls.
	# Player structures are absent from the bake. Attackers stop and destroy them.
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_height = 2
	mesh.agent_radius = .5
	mesh.agent_max_climb = .5
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh,source,game.get_parent())
	NavigationServer3D.bake_from_source_geometry_data(mesh,source)
	navigation_mesh = mesh


func start_wave() -> bool:
	if active or completed >= waves.size() or game.hp<=0:
		return false
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var origin: Vector3 = game.get_parent().get_node("Breach").position
	route = find_route(origin)
	if route.size() < 2:
		return false
	for group in waves[completed].groups:
		for i in int(group.count):
			var enemy = game.spawn_enemy(group.enemy_id,origin,group.get("mesh_path",""))
			enemy.set_meta("wait",attackers.size()*28)
			enemy.set_meta("path",route)
			enemy.set_meta("next",1)
			enemy.set_meta("repath",REPATH)
			enemy.set_meta("attack",0)
			enemy.visible = attackers.is_empty()
			enemy.collision_layer = 1 if enemy.visible else 0
			attackers.append(enemy)
	active = true
	game.notify("Wave %d   ·   East breach" % (completed+1))
	return true


func find_route(from: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map,from,game.player.position,true)


func can_strike(enemy: CharacterBody3D) -> bool:
	return enemy.position.distance_to(game.player.position)<=MELEE and game.ray(
		enemy.position+Vector3.UP,game.player.position+Vector3.UP,[enemy.get_rid()]).get("collider")==game.player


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
	for point in yard.placed.keys():
		if enemy.position.distance_to(point)<1.1:
			if cooldown==0:
				var body: StaticBody3D = yard.placed[point]
				var hp := int(body.get_meta("hp"))-damage
				body.set_meta("hp",hp)
				if hp<=0:
					yard.remove_piece(point)
				enemy.set_meta("attack",45)
			return
	if can_strike(enemy):
		if cooldown==0:
			game.damage(damage)
			enemy.set_meta("attack",60)
		return
	pursue(enemy)


func pursue(enemy: CharacterBody3D) -> void:
	var repath := int(enemy.get_meta("repath"))-1
	if repath <= 0:
		enemy.set_meta("path",find_route(enemy.position))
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
	enemy.position = enemy.position.move_toward(goal,.052)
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
			game.hurt(target,int(yard.specs.auto_turret.defense_rating))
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
		if body.has_meta("yaw"):
			track(body)
	if attackers.is_empty():
		active = false
		completed += 1
		game.notify("Wave %d clear" % completed)
