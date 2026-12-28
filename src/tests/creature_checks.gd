extends RefCounted

# Every imported creature stands, runs, strikes on its beat and dies with its own clips, and every held gun works.


static func run(game, check: Callable) -> void:
	var tree: SceneTree = game.get_tree()
	var full: int = game.hp
	for id in Creatures.FORMS:
		var foe: CharacterBody3D = game.spawn_enemy(id,Vector3(0,.003,44))
		var brain = foe.get_node("Brain")
		foe.set_meta("path",PackedVector3Array())
		game.player.position = foe.position+Vector3(0,0,1.7)
		await tree.physics_frame
		var shape: CapsuleShape3D = foe.get_child(0).shape
		var ok: bool = absf(foe.get_child(0).position.y-shape.height*.5)<.06 and shape.height>=shape.radius*2
		var animator: AnimationPlayer = null
		var players := foe.find_children("*","AnimationPlayer",true,false)
		if not players.is_empty() and FileAccess.file_exists(game.enemies[id].mesh_path):
			animator = players[0]
			for clip in ["stand","run","attack","pain",brain.form.die]:
				ok = ok and Array(animator.get_animation_list()).any(func(found): return String(found).begins_with(clip) or clip=="stand" and found=="idle")
		game.hp = full
		brain.act()
		var beats := 0
		while game.hp==full and beats<60:
			brain.act()
			beats += 1
		ok = ok and beats==int(brain.form.windup)
		game.hp = full
		game.hurt(foe,5000)
		ok = ok and foe.get_meta("state")=="dead" and not game.targets.has(foe)
		if animator:
			ok = ok and animator.current_animation==brain.form.die
		check.call(ok,"%s stands, strikes on its beat and dies" % id)
		foe.queue_free()
		await tree.physics_frame
	var arm = game.armory
	var kept: Array = [game.weapon,game.rounds,game.ap,game.delay]
	game.player.position = Vector3(0,.003,40)
	for i in arm.weapons.size():
		arm.equip(i)
		game.rounds = 3
		game.ap = 100
		game.delay = 0
		await tree.process_frame
		var ok: bool = arm.view.muzzle!=null and game.shoot() and game.rounds==2
		if RiggedGun.FITS.has(arm.weapons[i].id) and FileAccess.file_exists(arm.weapons[i].mesh_path):
			ok = ok and arm.view is Viewmodel and arm.view.rigged!=null
		if arm.view is Viewmodel and arm.view.rigged:
			ok = ok and arm.view.rigged.clips.current_animation=="fire" and (arm.view.hands==null or arm.view.hands.get_parent()==null)
			arm.view.begin_reload()
			ok = ok and arm.view.rigged.clips.current_animation=="reload" and is_equal_approx(arm.view.reload_left,arm.view.rigged.spec.reload)
			check.call(ok,"%s fires with its own hands and clips" % arm.weapons[i].name)
		else:
			var view = arm.view
			ok = ok and (view is ViewmodelRig or view is Viewmodel) and view.calm>0
			view.begin_reload()
			var duration: float = view.reload_time if view is Viewmodel else ViewmodelRig.RELOAD
			ok = ok and is_equal_approx(view.reload_left,duration)
			check.call(ok,"%s uses its existing non-rigged presentation and reload" % arm.weapons[i].name)
	# A shotgun's pellets together deal its listed damage up close.
	arm.equip(2)
	var post = game.spawn_enemy("dragoon",Vector3(0,.003,37))
	game.player.rotation.y = 0
	game.player.camera.rotation.x = -.12
	game.rounds = 1
	game.ap = 100
	game.delay = 0
	await tree.physics_frame
	game.shoot()
	var lost: int = int(game.enemies.dragoon.max_hp)-int(post.get_meta("hp"))
	check.call(lost>game.gun_damage()/2 and lost<=game.gun_damage()+9,"Sundog pellets share its damage (%d)" % lost)
	game.targets.erase(post)
	post.queue_free()
	arm.equip(arm.weapons.find(kept[0]))
	game.rounds = kept[1]
	game.ap = kept[2]
	game.delay = kept[3]
	await tree.physics_frame
