extends RefCounted

# Shed 9's doors: shut by default, slid by hand, beaten in by a raid, hung again after it.


static func run(game, check: Callable) -> void:
	var tree: SceneTree = game.get_tree()
	var door := ShedDoor.of(game)
	# The rolling door belongs to the complete optional freight replacement.
	if not YardMoves.ready():
		var zone: Node = game.get_parent()
		var original := zone.get_node_or_null("Shed9")
		var view := original.get_node_or_null("Mesh") as MeshInstance3D if original else null
		var collider := original.get_node_or_null("Collider") as CollisionShape3D if original else null
		check.call(door==null and zone.get_node_or_null("Clutter")==null,"incomplete freight leaves optional Shed 9 rolling doors unmounted")
		check.call(is_instance_valid(view) and view.is_visible_in_tree() and view.mesh!=null,"incomplete freight keeps the original Shed 9 visible")
		check.call(is_instance_valid(collider) and not collider.disabled and collider.shape!=null,"incomplete freight keeps original Shed 9 collision")
		return
	check.call(door!=null and door.shut(),"Shed 9 starts shut")
	if not door:
		return
	for i in 10:
		await tree.physics_frame
	var player: Node3D = game.player
	var home := player.position
	var outside := door.to_global(Vector3(0,.1,ShedDoor.FRONT+2.2))
	var inside := door.to_global(Vector3(0,1.4,ShedDoor.FRONT-1.5))
	var path: PackedVector3Array = game.yard.defense.route_between(outside,Siege.tap(game))
	check.call(path.size()>1 and path[-1].distance_to(Siege.tap(game))<1.2,"the way to the tanker is mapped through the doorway")
	check.call(not game.ray(outside+Vector3.UP*1.3,inside,[player.get_rid()]).is_empty(),"nothing gets through the shut doors")
	player.position = outside
	check.call(door.use() and door.opened,"the doors slide open by hand")
	for i in 130:
		await tree.physics_frame
	check.call(game.ray(outside+Vector3.UP*1.3,inside,[player.get_rid()]).is_empty(),"the doorway is clear once they are back")
	player.position = outside+Vector3(0,0,40)
	for i in 160:
		await tree.physics_frame
	check.call(door.shut(),"they roll shut behind whoever wandered off")
	var enemy: CharacterBody3D = game.spawn_enemy("stalker",outside)
	enemy.set_meta("job","tanker")
	var brain = enemy.get_node("Brain")
	check.call(door.bars(enemy),"a raider after the tanker is stopped by them")
	door.hold = 1
	door.beat(enemy,brain)
	for i in 50:
		await tree.physics_frame
	check.call(door.broken and not door.bars(enemy) and door.hint().is_empty(),"enough fists put them in")
	enemy.position = Siege.tap(game)
	var before := int(enemy.get_meta("hp"))
	var fists := int(enemy.get_node("Brain").spec.game_damage)
	var listed := int(game.enemies[enemy.get_meta("enemy")].game_damage)
	check.call(ShedDoor.drink(game,[enemy],Siege.tap(game))==1 and int(enemy.get_meta("hp"))>=before*2,"a mutant at the valve comes away bigger")
	check.call(int(enemy.get_node("Brain").spec.game_damage)>fists and int(game.enemies[enemy.get_meta("enemy")].game_damage)==listed,"it hits harder too, and only that one does")
	door.mend()
	for i in 3:
		await tree.physics_frame
	check.call(door.shut() and not game.ray(outside+Vector3.UP*1.3,inside,[player.get_rid(),enemy.get_rid()]).is_empty(),"and they are hung again afterwards")
	game.targets.erase(enemy)
	enemy.queue_free()
	player.position = home
