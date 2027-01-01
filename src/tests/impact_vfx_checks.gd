extends RefCounted

# Run in the same live First Watch scene as work_vfx_witness.gd.
const Prefs = preload("res://first_watch/ui/preferences.gd")


static func run(game, check: Callable) -> void:
	var pool: WeaponVfxPool = game.armory.vfx
	game.player.position = Vector3(1,.003,15)
	game.player.rotation.y = 0
	game.player.camera.rotation.x = 0
	var foe = game.spawn_enemy("raider",Vector3(1,0,9))
	for i in 3:
		await game.get_tree().physics_frame
	var slot: int = pool.next.burst
	var before: int = foe.get_meta("hp")
	check.call(game.shoot() and foe.get_meta("hp")<before and pool.next.burst!=slot,"hit registers immediately")
	var count: int = pool.bursts[slot][1].amount
	check.call(count==pool.LOOK.blood.chips,"hit obeys material count, chips=%d" % count)
	check.call(pool.flare.visible and pool.flash.light_energy>0,"full motion keeps the muzzle response")
	pool.burst("metal",Vector3.UP,Vector3.UP)
	check.call(pool.glint.light_energy>0,"full metal contact glints")
	Prefs.change("motion",1,game)
	game.delay = 0
	game.rounds += 1
	slot = pool.next.round
	check.call(game.shoot() and pool.next.round!=slot and not pool.flare.visible and pool.flash.light_energy==0,
		"reduced shot keeps the tracer without a flash")
	slot = pool.next.burst
	pool.burst("metal",Vector3.UP,Vector3.UP)
	check.call(pool.glint.light_energy==0 and not pool.bursts[slot][0].visible and pool.bursts[slot][2].amount==3,
		"reduced metal contact keeps a small puff without sparks or glint")
	Prefs.change("motion",-1,game)
	for i in pool.BURSTS:
		pool.burst("metal",Vector3.UP,Vector3.UP)
	check.call(pool.bursts[slot][0].visible and not pool.bursts[slot][1].visible and pool.bursts[slot][2].amount==7,
		"pool reuse restores normal contact and hides old chips")
	for i in pool.BURSTS:
		pool.burst("wood",Vector3.UP,Vector3.UP)
	check.call(not pool.bursts[slot][0].visible and pool.bursts[slot][1].amount==pool.LOOK.wood.chips,
		"wood does not inherit metal sparks")
	pool.clear()
	check.call(pool.glint.light_energy==0 and pool.flash.light_energy==0 and not pool.flare.visible,
		"clear retires all flashes immediately")
	var clear := true
	for group in pool.bursts+[pool.smokes]:
		for node in group:
			clear = clear and not node.emitting and not node.visible
	check.call(clear,"restore clears active particle slots")
	await roof(game,check)


static func roof(game, check: Callable) -> void:
	var car = game.car
	car.mounts.roof_mount = "heavy_mg"
	game.player.position = car.position+Vector3(1.6,-.53,0)
	if not check.call(car.enter_vehicle(),"board the repaired truck"):
		return
	var pool: WeaponVfxPool = game.armory.vfx
	var slot: int = pool.next.round
	var fx: ShotFx = car.guns.fx.roof_mount
	car.guns.pitch = TruckGuns.RISE
	if not check.call(car.fire_vehicle_weapon("roof_mount") and pool.next.round!=slot,"use the mounted weapon"):
		return
	var round_fx: Dictionary = pool.rounds[slot]
	check.call(round_fx.kind.is_empty(),"shot clears the yard, surface="+round_fx.kind)
	check.call(fx.flare.visible and fx.flash.light_energy>0,"muzzle responds on the firing frame")
	fx.tick(.01)
	var extra := fx.find_children("*","CPUParticles3D",true,false).any(func(node): return node.visible and node.emitting)
	extra = extra or fx.find_children("*","OmniLight3D",true,false).any(func(node): return node.light_energy>0)
	check.call(not extra,"a clear shot has no second impact at maximum range")
	fx.clear()
	check.call(not fx.flare.visible and fx.flash.light_energy==0,"clearing a shot extinguishes the light immediately")
	var contacts := []
	var record := func(kind,at): contacts.append([kind,at])
	pool.arrived.connect(record)
	await game.get_tree().create_timer(.8).timeout
	check.call(contacts.is_empty() and not round_fx.live,"a miss retires without an arrival")
	# Turn down towards the yard. A surface should respond once, at the
	# traced point when the round lands, never at trigger time.
	car.guns.pitch = TruckGuns.DIP
	car.guns.yaw = 0
	slot = pool.next.round
	var prior: int = pool.next.burst
	var accepted: bool = car.fire_vehicle_weapon("roof_mount")
	round_fx = pool.rounds[slot]
	if not check.call(accepted and round_fx.live and not round_fx.kind.is_empty() and contacts.is_empty()
		and prior==pool.next.burst,"a real surface waits for contact"):
		pool.arrived.disconnect(record)
		return
	var point: Vector3 = round_fx.from+round_fx.way*round_fx.far
	var surface: String = round_fx.kind
	await game.get_tree().create_timer(.8).timeout
	pool.arrived.disconnect(record)
	check.call(contacts.size()==1 and contacts[0][0]==surface and contacts[0][1].is_equal_approx(point)
		and pool.next.burst==(prior+1)%pool.BURSTS,"one material response at the traced point, got "+str(contacts))
	# The shared beam path is independent of which optional authored model is installed.
	GameSettings.change(game,"motion",1.)
	fx.fire(Vector3.UP,Vector3.UP+Vector3.FORWARD,true)
	check.call(fx.ribbon.visible and not fx.flare.visible and fx.flash.light_energy==0,
		"less motion keeps beam direction without the flash")
	GameSettings.change(game,"motion",2.)
