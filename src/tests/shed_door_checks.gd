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
		# Exercise the actual shop builder on its own physics map. Never
		# register a second door or change the live freight selection.
		var isolated := SubViewport.new()
		isolated.own_world_3d = true
		var heap := Node3D.new()
		isolated.add_child(heap)
		YardShop.raise(heap,game,game.data("buildings/plots").yard.shed)
		heap.get_node("Shop/ShedDoor").remove_from_group("shed_door")
		tree.root.add_child(isolated)
		for i in 8:
			await tree.physics_frame
		repair_corner(heap.get_node("Shop"),check)
		isolated.free()
		return
	check.call(door!=null and door.shut(),"Shed 9 starts shut")
	if not door:
		return
	for i in 10:
		await tree.physics_frame
	repair_corner(door.get_parent(),check)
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


static func repair_corner(shop: StaticBody3D, check: Callable) -> void:
	contact_points(shop,check)
	var space := shop.get_world_3d().direct_space_state
	# Expected top surfaces in shed coordinates, including the 9 cm slab
	# and the pallet's 11.5 cm deck below the crate.
	for top in [Vector3(-4.22,1.135,3.82),Vector3(-5.18,1.45,4.5),Vector3(-4.6,1.005,5.6)]:
		var at := shop.to_global(top)
		var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.25,at-Vector3.UP*.25)
		var hit := space.intersect_ray(ray)
		check.call(hit.get("collider")==shop and hit.position.distance_to(at)<.005,"Shed 9 repair equipment supported at %s" % top)
	var aisle := PhysicsShapeQueryParameters3D.new()
	aisle.shape = BoxShape3D.new()
	aisle.shape.size = Vector3(1.4,2.1,8.2)
	aisle.transform = shop.global_transform.translated_local(Vector3(-2.3,1.2,4.5))
	check.call(not space.intersect_shape(aisle).any(func(hit): return hit.collider==shop),"Shed 9 keeps 1.4 m clear beside the tanker")


# The wheels and the pallet share the building's meshes. Check the visible
# contact points separately from the box shapes that block player movement.
static func contact_points(shop: StaticBody3D, check: Callable) -> void:
	var rims := Vector2(INF,INF)
	var deck := -INF
	var crate := INF
	for part in shop.get_children():
		if not part is MeshInstance3D:
			continue
		for p: Vector3 in part.transform*part.mesh.get_faces():
			var at := Vector2(p.x,p.z)
			if at.distance_squared_to(Vector2(-4.22,3.82))<1.0:
				var side := int(p.x>-4.22)
				rims[side] = minf(rims[side],p.y)
			# The plank ends lie outside the crate. In pallet coordinates
			# only the crate has vertices inside the central square.
			var local := (at-Vector2(-4.6,5.6)).rotated(deg_to_rad(8))
			if absf(local.x)<.61 and absf(local.y)<.51:
				if absf(local.x)>.5:
					deck = maxf(deck,p.y)
				elif absf(local.y)<.48:
					crate = minf(crate,p.y)
	check.call(rims.distance_to(Vector2(.09,.09))<.001,"both Shed 9 wheel rims meet the slab")
	check.call(absf(deck-.205)<.001 and absf(crate-deck)<.001,"Shed 9 crate rests on the pallet boards")
