extends SceneTree

# Run with LONESTAR_FIRST_WATCH=1 LONESTAR_FRONT=1 LONESTAR_WORK_VFX_TEST=1
# and a fresh XDG_DATA_HOME. Real title, opening, manifest and work orders.
# Position the player at each station, then deliver the usual keys to the viewport.
const Prefs = preload("res://first_watch/ui/preferences.gd")
var game
var watch
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("WORK_VFX ", "PASS " if ok else "FAIL ",label)
	if ok:
		passed += 1
	else:
		failed += 1
	return ok


func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)


func focus(id: String) -> bool:
	var point: Vector3 = watch.camp.aim_at(id)
	var player: FPSController = game.player
	for side in [Vector3.BACK,Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD]:
		player.global_position = Vector3(point.x,.003,point.z)+side*1.95
		player.velocity = Vector3.ZERO
		var way: Vector3 = point-player.camera.global_position
		player.rotation.y = atan2(-way.x,-way.z)
		player.camera.rotation.x = atan2(way.y,Vector2(way.x,way.z).length())
		await physics_frame
		if watch.field.target()==id:
			return true
	return check(false,"target "+id+" / got "+watch.field.target())


func start() -> bool:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		return false
	await scene_changed
	await process_frame
	var beta = current_scene
	if not is_instance_valid(beta.startup) or beta.startup.title.cursor!="new":
		return false
	AudioServer.set_bus_mute(0,true)
	Prefs.options.cues = 0
	press(KEY_ENTER)
	for i in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not is_instance_valid(game) or not is_instance_valid(game.watch):
		return false
	watch = game.watch
	if not check(watch.opening.phase=="treatment","New game reaches the cot"):
		return false
	press(KEY_ENTER)
	press(KEY_ENTER)
	for i in 300:
		if not watch.opening.phase:
			break
		await physics_frame
	if not await focus("ticket"):
		return false
	press(KEY_E)
	for i in 400:
		if game.convoy.active() and not watch.busy():
			break
		if watch.creator.visible or (watch.sub.visible and (watch.sub.cue or watch.sub.answers)):
			press(KEY_ENTER)
		await physics_frame
	return check(game.convoy.active() and not watch.busy() and game.convoy.profile==ConvoyState.DEFAULT,
		"real report, power and five registration pages completed")


func effects() -> Array:
	return watch.camp.shop.find_children("*","CPUParticles3D",true,false).filter(
		func(node): return node.is_visible_in_tree() and not node.is_queued_for_deletion())


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if OS.get_environment("LONESTAR_WORK_VFX_TEST")!="1" or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		print("Requires a fresh isolated XDG_DATA_HOME and explicit test opt-in.")
		quit(2)
		return
	if not await start():
		print("WORK_VFX failed to launch or sign")
		quit(2)
		return
	await field_work()
	await motor_pool()
	await building()
	await impacts()
	current_scene.queue_free()
	await process_frame
	# A fixed-rate run can finish before the dummy mixer processes teardown.
	OS.delay_msec(60)
	await process_frame
	print("WORK_VFX_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed or passed!=45 else 0)


func field_work() -> void:
	var shop = watch.camp.shop
	if not await focus("randy"):
		return
	press(KEY_E)
	check(watch.note.visible and not watch.note.actions.has("fix") and effects().is_empty(),"unfunded repair has no effect")
	press(KEY_ESCAPE)
	if not await focus("breaker"):
		return
	press(KEY_E)
	check(game.bag.count("circuitry")==3 and not shop.bins.breaker.visible and shop.collision.breaker.collision_layer==0,
		"breaker is gone and credited on the same input")
	check(effects().size()==1,"one local salvage response with sound off, got %d" % effects().size())
	var first := effects()
	check(first.size()==1 and first[0].global_position.distance_to(shop.bins.breaker.global_position)<.2,
		"salvage stays at the emptied bin")
	watch.field.take("breaker")
	check(game.bag.count("circuitry")==3 and first==effects(),"a repeated collection cannot restart the effect")
	await create_timer(.8).timeout
	check(effects().is_empty(),"salvage clears")
	if not await focus("randy"):
		return
	press(KEY_E)
	check(watch.note.visible and watch.note.actions.has("fix") and effects().is_empty(),"reviewing a repair has no success accent")
	press(KEY_ENTER)
	check(game.bag.count("circuitry")==0 and "randy" in game.convoy.fixed,"Randy repaired once")
	check(effects().size()==1,"one local repair response, got %d" % effects().size())
	check(effects().size()==1 and effects()[0].scale_amount_max<.75 and effects()[0].color.a<=.25,
		"working close to the panel uses a smaller, fainter response")
	await create_timer(.8).timeout
	if not await focus("pallet"):
		return
	Prefs.options.motion = 1
	press(KEY_E)
	check(not shop.bins.pallet.visible and effects().is_empty(),"reduced motion retains empty pallet without dust")
	Prefs.options.motion = 0
	if not await focus("shelter"):
		return
	var roof: Node3D = shop.progress.shelter.get_children().filter(
		func(part): return part is MeshInstance3D and is_equal_approx(part.position.y,2.))[0]
	var original := roof.transform
	var obstruction: Transform3D = shop.collision.shelter.global_transform
	press(KEY_E)
	press(KEY_ENTER)
	check(shop.progress.shelter.visible and shop.collision.shelter.collision_layer==1 and not shop.tags.shelter.visible,
		"shelter replaces sign and blocks at commitment")
	check(roof.position.y>original.origin.y and effects().is_empty() and shop.collision.shelter.global_transform==obstruction,
		"roof seats separately, dust waits for contact and collision stays still")
	await create_timer(.24).timeout
	check(effects().size()==1,"shelter contact emits once, got %d" % effects().size())
	check(roof.transform==original,"shelter returns to its authored pose")
	await create_timer(.8).timeout
	check(effects().is_empty(),"build response clears")
	press(KEY_F9)
	await physics_frame
	check(watch.overlay.report=="Checkpoint loaded" and shop.progress.shelter.visible and effects().is_empty(),
		"checkpoint preserves work without replay")
	if not await focus("locker"):
		return
	press(KEY_E)
	var locker: Node3D = game.get_parent().get_node("SupplyLocker")
	var local: Vector3 = locker.to_local(effects()[0].global_position) if effects() else Vector3.ZERO
	check(game.looted.has("locker") and (absf(local.z)>.3 or absf(local.x)>.5),
		"locker feedback clears the solid doors")
	if not await focus("crate"):
		return
	press(KEY_E)
	if not await focus("defense"):
		return
	press(KEY_E)
	check(watch.note.actions.has("fix"),"crate covers the remaining barricade cost")
	press(KEY_ENTER)
	press(KEY_F9)
	await create_timer(.24).timeout
	check(watch.overlay.report=="Checkpoint loaded" and shop.progress.defense.visible and effects().is_empty(),
		"restore during assembly cancels the scheduled contact")


func motor_pool() -> void:
	for id in ["tires","barrel"]:
		if not await focus(id):
			return
		press(KEY_E)
		check(id in game.convoy.found and effects().size()==1,"one current response after collecting "+id)
	var wheel: MeshInstance3D = watch.camp.pool.tires.truck
	var hub := wheel.to_global(wheel.get_aabb().get_center())
	if not await focus("truck"):
		return
	press(KEY_E)
	press(KEY_ENTER)
	check("truck" in game.convoy.fixed and game.car.visible and not watch.camp.pool.rigs.truck.visible,
		"truck repair swaps to the parked car")
	check(effects().size()==1 and effects()[0].global_position.is_equal_approx(hub),
		"repair remains at the original hub")
	press(KEY_F9)
	await physics_frame
	check(watch.overlay.report=="Checkpoint loaded" and effects().is_empty() and game.car.visible,
		"restore clears an in-flight response")


func building() -> void:
	var yard = game.yard
	const SPOT := Vector3(0,0,24)
	game.player.position = SPOT+Vector3(0,.003,5)
	game.bag.capacity = 5000
	game.bag.exchange({"metal_scrap":200,"wood_scrap":50})
	await physics_frame
	if not check(yard.place("kit_shack",SPOT),"place shack"):
		return
	var bodies: Array = yard.placed.values()
	var hidden := bodies.filter(func(body): return not body.get_node("VisualRoot").visible).size()
	check(bodies.size()==19 and hidden==0,"all kit colliders have visible pieces on commit, hidden=%d" % hidden)
	await create_timer(.31).timeout
	check(bodies.all(func(body): return body.get_node("VisualRoot").position==Vector3.ZERO),"kit settles by 310 ms")
	check(yard.find_children("*","CPUParticles3D",true,false).size()==4,"four ground contacts for 19 pieces")
	for body in bodies:
		body.set_meta("hp",int(body.get_meta("hp"))-1)
	check(yard.edit.mend()==19 and yard.find_children("*","CPUParticles3D",true,false).size()<=4,
		"bulk repair respects the four-emitter budget")
	check(yard.edit.undo(),"one undo for bulk repair")
	check(yard.edit.undo(),"one undo for kit")
	await physics_frame
	await physics_frame
	check(yard.find_children("*","CPUParticles3D",true,false).is_empty(),"undo retires the kit effects")
	GameSettings.book.motion = 0.
	if check(yard.place("floor",SPOT),"place floor with motion off"):
		var visual: Node3D = yard.placed[SPOT].get_node("VisualRoot")
		check(visual.transform==Transform3D.IDENTITY and yard.placed[SPOT].find_children("*","CPUParticles3D",true,false).is_empty(),
			"no scaling, lift or dust with motion off")
		yard.edit.undo()
	GameSettings.book.motion = 2.


func impacts() -> void:
	var pool: WeaponVfxPool = game.armory.vfx
	game.player.position = Vector3(1,.003,15)
	game.player.rotation.y = 0
	game.player.camera.rotation.x = 0
	var foe = game.spawn_enemy("raider",Vector3(1,0,9))
	for i in 3:
		await physics_frame
	var slot: int = pool.next.burst
	var before: int = foe.get_meta("hp")
	check(game.shoot() and foe.get_meta("hp")<before and pool.next.burst!=slot,"hit registers immediately")
	var count: int = pool.bursts[slot][1].amount
	check(count==pool.LOOK.blood.chips,"hit obeys material count, chips=%d" % count)
	pool.burst("metal",Vector3.UP,Vector3.UP)
	check(pool.glint.light_energy>0,"full metal contact glints")
	Prefs.options.motion = 1
	slot = pool.next.burst
	pool.burst("metal",Vector3.UP,Vector3.UP)
	check(pool.glint.light_energy==0 and not pool.bursts[slot][0].visible and pool.bursts[slot][2].amount==3,
		"reduced metal contact keeps a small puff without sparks or glint")
	Prefs.options.motion = 0
	for i in pool.BURSTS:
		pool.burst("metal",Vector3.UP,Vector3.UP)
	check(pool.bursts[slot][0].visible and not pool.bursts[slot][1].visible and pool.bursts[slot][2].amount==7,
		"pool reuse restores normal contact and hides old chips")
	for i in pool.BURSTS:
		pool.burst("wood",Vector3.UP,Vector3.UP)
	check(not pool.bursts[slot][0].visible and pool.bursts[slot][1].amount==pool.LOOK.wood.chips,
		"wood does not inherit metal sparks")
	pool.clear()
	check(pool.glint.light_energy==0 and pool.flash.light_energy==0 and not pool.flare.visible,
		"clear retires all flashes immediately")
	var clear := true
	for group in pool.bursts+[pool.smokes]:
		for node in group:
			clear = clear and not node.emitting and not node.visible
	check(clear,"restore clears active particle slots")
