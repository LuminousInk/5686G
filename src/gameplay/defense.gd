extends NavigationRegion3D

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
	# The eastern service lane runs from the breach to the turntable apron.
	# Player structures intercept attackers on this lane and can be destroyed.
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([Vector3(9,0,-1),Vector3(9,0,1),Vector3(27,0,1),Vector3(27,0,-1)])
	mesh.add_polygon(PackedInt32Array([0,1,2,3]))
	navigation_mesh = mesh


func start_wave() -> bool:
	if active or completed >= waves.size() or game.hp<=0:
		return false
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var origin: Vector3 = game.get_parent().get_node("Breach").position
	route = NavigationServer3D.map_get_path(map,origin,Vector3(9,0,0),true)
	if route.size() < 2:
		return false
	for group in waves[completed].groups:
		for i in int(group.count):
			var enemy = game.spawn_enemy(group.enemy_id,route[0])
			enemy.set_meta("wait",attackers.size()*28)
			enemy.set_meta("next",1)
			enemy.set_meta("attack",0)
			enemy.visible = attackers.is_empty()
			enemy.collision_layer = 1 if enemy.visible else 0
			attackers.append(enemy)
	active = true
	game.notify("Wave %d   ·   East breach" % (completed+1))
	return true


func advance(enemy: CharacterBody3D) -> void:
	var wait := int(enemy.get_meta("wait"))
	if wait > 0:
		enemy.set_meta("wait",wait-1)
		return
	enemy.visible = true
	enemy.collision_layer = 1
	var next := int(enemy.get_meta("next"))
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
	if enemy.position.distance_to(game.player.position)<1.35 or next >= route.size():
		if cooldown==0:
			game.damage(damage)
			enemy.set_meta("attack",60)
		return
	enemy.position = enemy.position.move_toward(route[next],.052)
	if enemy.position.is_equal_approx(route[next]):
		enemy.set_meta("next",next+1)


func track(body: StaticBody3D) -> void:
	var pivot := body.get_node("Swivel") as Node3D
	var origin := pivot.global_position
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
		pivot.look_at(target.global_position+Vector3.UP)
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
		if body.has_node("Swivel"):
			track(body)
	if attackers.is_empty():
		active = false
		completed += 1
		game.notify("Wave %d clear" % completed)
