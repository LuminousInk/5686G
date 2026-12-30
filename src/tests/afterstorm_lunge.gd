extends RefCounted

# Observe the final pose before the animation system restores its base clip.
const Trial = preload("res://tests/ai_checks.gd")
var body: CharacterBody3D
var brain
var rig: Skeleton3D
var feet := 0.
var reach := 0.


func sample() -> void:
	if not brain.legs.airborne():
		return
	for side: String in ["Left","Right"]:
		var ankle := rig.get_bone_global_pose(rig.find_bone(side+"Foot"))
		var finger := rig.get_bone_global_pose(rig.find_bone(side+"MiddleIntermediate"))
		feet = maxf(feet,body.to_local(rig.to_global(ankle.origin)).y)
		reach = maxf(reach,-body.to_local(rig.to_global(finger.origin)).z)


func run(host) -> void:
	var game = host.game
	var harm := []
	for dodge in [false,true]:
		game.hp = game.progress.max_hp()
		await host.place(Vector3(0,.003,19.7))
		body = Trial.lone("ghoul",Vector3(0,.003,14))
		body.rotation.y = PI
		brain = body.get_node("Brain")
		if not dodge:
			var support: Vector3 = brain.legs.landing(Vector3(.0000004,.21,18.42909))
			var empty: Vector3 = brain.legs.landing(Vector3(0.,-30.,18.),.2)
			host.expect(absf(support.y)<.01 and empty==Vector3.INF,
				"A floor seam supports an ankle and an empty drop stays open")
		brain.enter("rush")
		brain.legs.gait(brain.spec.speed)
		await host.wait(20)
		if body.has_meta("terrain_pose"):
			rig = body.get_node("VisualRoot").get_meta("anatomy")
			rig.skeleton_updated.connect(sample)
		var hp: int = game.hp
		for i in 60:
			brain.act()
			if dodge and brain.legs.airborne():
				game.player.position.x = 3.
			await host.physics_frame
		harm.append(hp-game.hp)
		host.expect(brain.open_left>0 and absf(body.position.y)<.017,
			"A lunge ends on the floor with the attacker exposed")
		if is_instance_valid(rig):
			rig.skeleton_updated.disconnect(sample)
			host.expect(feet>.279 and reach>.79,"The ghoul tucks a knee and reaches during flight")
		feet = 0.
		reach = 0.
		Trial.remove(body)
	game.hp = game.progress.max_hp()
	host.expect(harm[0]>0 and harm[1]==0,"The lunge only hurts a player who stays on its line")
