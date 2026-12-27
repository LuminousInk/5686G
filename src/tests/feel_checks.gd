extends RefCounted

# One pass through the gun feel: an exact first shot, kick, flash, tracer, head and kill marks, and holes that clear.


static func run(game, check: Callable) -> void:
	var arm = game.armory
	var tree: SceneTree = game.get_tree()
	var player: FPSController = game.player
	var stance := player.transform
	var pitch: float = player.camera.rotation.x
	var kept := [game.bag.count("ammo"),game.rounds,game.ap,arm.weapons.find(game.weapon)]
	player.position = Vector3(1,.003,15)
	player.rotation.y = 0
	player.camera.rotation.x = 0
	arm.equip(1)
	game.rounds = 6
	game.delay = 0
	game.ap = 100
	var foe = game.spawn_enemy("raider",Vector3(1,0,9))
	var landed := []
	arm.vfx.arrived.connect(func(kind, _at): landed.append(kind))
	for i in 3:
		await tree.physics_frame
	arm.bloom = 0
	arm.kick = 0
	player.velocity = Vector3.ZERO
	var exact: bool = is_zero_approx(arm.spread())
	var fired: bool = game.shoot()
	var skins: Array = foe.find_children("*","MeshInstance3D",true,false)
	check.call(exact and fired and game.shake.trauma>0 and arm.spread()>0,"a first shot is exact, then the reticle opens")
	check.call(arm.mark_left>0 and int(foe.get_meta("hp"))<45 and skins[0].material_overlay!=null and "blood" in landed,"a wounded enemy flashes and bleeds")
	var before := int(foe.get_meta("hp"))
	arm.confirm(foe,foe.global_position+Vector3.UP*1.8,5)
	var head: bool = arm.mark=="head" and int(foe.get_meta("hp"))==before-5
	arm.confirm(foe,foe.global_position+Vector3.UP,500)
	check.call(head and arm.mark=="kill" and not game.targets.has(foe),"head and kill marks change the cue, not the damage")
	arm.vfx.hole("stone",Vector3(1,1,9),Vector3.BACK)
	var made: int = arm.vfx.holes.multimesh.visible_instance_count
	arm.vfx.clear()
	check.call(made>0 and arm.vfx.holes.multimesh.visible_instance_count==0,"bullet holes clear with the yard")
	arm.equip(kept[3])
	game.rounds = kept[1]
	game.ap = kept[2]
	player.transform = stance
	player.camera.rotation.x = pitch
	foe.queue_free()
	await tree.physics_frame
