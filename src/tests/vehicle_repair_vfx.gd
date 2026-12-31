extends "res://tests/work_vfx_witness.gd"

# Same isolated launch as work_vfx_witness.gd. Append -- --reduced to
# repeat with reduced motion. Use real salvage and approach opposite sides.
var reduced := "--reduced" in OS.get_cmdline_user_args()


func exercise() -> int:
	for id in ["tires","barrel","crate","drain"]:
		if not await focus(id):
			return -1
		press(KEY_E)
		check(id in game.convoy.found,"collected "+id)
	await create_timer(.8).timeout
	if reduced:
		Prefs.change("motion",1,game)
	await service("pickup",-1.)
	await service("outrider",1.)
	return 18


func service(id: String, side: float) -> void:
	var pool = watch.camp.pool
	var station: Node3D = watch.camp.stations[id]
	var player: FPSController = game.player
	var cam := player.camera
	player.global_position = station.to_global(Vector3(2.55*side,.003,0))
	player.velocity = Vector3.ZERO
	var to: Vector3 = watch.camp.aim_at(id)-cam.global_position
	player.rotation.y = atan2(-to.x,-to.z)
	cam.rotation.x = atan2(to.y,Vector2(to.x,to.z).length())
	await physics_frame
	if not check(watch.field.target()==id,id+" work order available from this side"):
		return
	var wheel: MeshInstance3D = pool.tires[id]
	var rest := wheel.transform
	var panel: Dictionary = game.ray(cam.global_position,cam.global_position-cam.global_basis.z*4,[player.get_rid()])
	var due := {}
	for key in ConvoyState.COSTS[id]:
		due[key] = watch.ledger.count(key)-ConvoyState.COSTS[id][key]
	press(KEY_E)
	check(watch.note.actions.has("fix") and effects().is_empty(),id+" review has no success cue")
	press(KEY_ENTER)
	var paid := due.keys().all(func(key): return watch.ledger.count(key)==due[key])
	check(paid and id in game.convoy.fixed and wheel.visible and not pool.jobs[id].visible,id+" exact stock and wheel")
	var puffs := effects()
	if reduced:
		check(puffs.is_empty(),id+" no dust under reduced motion")
		check(wheel.transform==rest,id+" wheel fitted immediately under reduced motion")
	elif check(puffs.size()==1,id+" one accepted repair, effects=%d" % puffs.size()):
		var point: Vector3 = puffs[0].global_position
		var blocked: Dictionary = game.ray(cam.global_position,point,[player.get_rid()])
		var visible := cam.is_position_in_frustum(point) and blocked.is_empty()
		check(visible and panel and panel.position.distance_to(point)<.4 and point.y<panel.position.y,
			id+" repair cue visible just below the selected panel")
	await create_timer(.8).timeout
	check(effects().is_empty() and wheel.transform==rest,id+" settles back onto the authored hub")
