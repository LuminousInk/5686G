extends SceneTree

# Run after import with --headless --fixed-fps 60, a fresh XDG_DATA_HOME,
# LONESTAR_FIRST_WATCH=1 and LONESTAR_FRONT=1. Stage the walking positions,
# then use the normal prompts, key events and game physics.
var game
var car
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> bool:
	print("DRIVE_", "PASS " if ok else "FAIL ", what)
	if not ok:
		failed += 1
	return ok


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	key(code,true)
	key(code,false)
	await process_frame


func face(point: Vector3) -> void:
	var to: Vector3 = point-game.player.camera.global_position
	game.player.rotation.y = atan2(-to.x,-to.z)
	game.player.camera.rotation.x = atan2(to.y,Vector2(to.x,to.z).length())


func use_post(id: String) -> bool:
	var target: Vector3 = game.watch.camp.aim_at(id)
	for i in 12:
		var at := Vector3(target.x,.03,target.z)+Vector3(0,0,1.95).rotated(Vector3.UP,TAU*i/12)
		if not car.space.room(at):
			continue
		game.player.global_position = at
		game.player.velocity = Vector3.ZERO
		face(target)
		if game.watch.field.target()==id:
			await tap(KEY_E)
			return true
	return false


func repair() -> bool:
	var w = game.watch
	await tap(KEY_ENTER) # Skip treatment
	await tap(KEY_ENTER) # Get up
	for i in 600:
		if not w.opening.phase:
			break
		await process_frame
	if not check(not paused and await use_post("ticket") and w.opening.phase=="report","meet Mara"):
		return false
	for i in 600:
		if w.creator.visible:
			break
		if w.sub.answers:
			await tap(KEY_1)
		elif w.sub.cue:
			await tap(KEY_ENTER)
		else:
			await process_frame
	if not check(w.creator.visible,"power on and register"):
		return false
	for i in 5:
		await tap(KEY_ENTER)
	for i in 5:
		if not w.opening.phase:
			break
		await tap(KEY_ENTER)
	if not check(game.convoy.active() and not paused and not car.visible,"signed, truck still disabled"):
		return false
	for id in ["tires","barrel"]:
		if not check(await use_post(id) and id in game.convoy.found,"salvage "+id):
			return false
	if not check(await use_post("truck") and w.note.actions.has("fix"),"funded truck repair"):
		return false
	await tap(KEY_1)
	await ticks(45)
	return check("truck" in game.convoy.fixed and car.visible and car.measured_fit.is_empty(),"repaired stock truck")


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT) or OwnerFleetAssets.enabled():
		print("DRIVE_HOLD fresh isolated stock campaign required")
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	var beta = current_scene
	await process_frame
	if not check(is_instance_valid(beta.startup) and beta.startup.title.cursor=="new" and Front.wanted(),"First Watch New game with input enabled"):
		quit(2)
		return
	await tap(KEY_ENTER)
	for i in 6000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not check(is_instance_valid(game) and is_instance_valid(game.watch),"normal New game"):
		quit(2)
		return
	car = game.car
	if not await repair():
		quit(2)
		return
	await drive()
	print("DRIVE_RESULT failed=",failed)
	if failed:
		quit(1)
	else:
		await beta.shutdown()


func drive() -> void:
	var start: Vector3 = car.global_position
	var nose: Vector3 = car.global_basis.z
	game.player.global_position = start-nose*5.0+Vector3.UP*.03
	game.player.velocity = Vector3.ZERO
	face(start-nose*2.45+Vector3.UP)
	await ticks(4)
	if not check(game.focus().begins_with("Drive") and game.player.position.distance_to(start)>4.6,"rear bumper Drive prompt"):
		return
	game.player.rotate_y(PI)
	check(not car.space.board_near(),"no extra reach when looking away")
	face(start-nose*2.45+Vector3.UP)
	key(KEY_SHIFT,true)
	await tap(KEY_E)
	if not check(car.driving,"E boards the targeted truck from the rear"):
		return
	await ticks(12)
	check(not car.boost.on and car.boost.meter==1 and car.axis==Vector2.ZERO and absf(car.pace())<.1,
		"boarding while sprinting does not launch the truck (%.2f m/s)" % car.pace())
	key(KEY_SHIFT,false)
	await ticks(26) # Let the boarding camera transition finish.
	await camera_clearance()
	if not car.driving:
		return
	await tap(KEY_C)
	await ticks(32)
	check(root.get_camera_3d().global_position.distance_to(car.body.global_transform*TruckView.HOOD)<.01,"active viewport camera reaches hood")
	check(car.view.mix==1 and car.view.shot.global_position.distance_to(car.body.global_transform*TruckView.HOOD)<.01,"C switches to the hood")
	await tap(KEY_C)
	await ticks(22)
	check(car.view.mix==0 and car.view.reach>3,"C returns to chase")
	key(KEY_S,true)
	await ticks(45)
	check(car.pace()<-.8 and car.engine.gear==-1,"S reverses from rest (%.2f m/s)" % car.pace())
	key(KEY_S,false)
	key(KEY_SPACE,true)
	await ticks(22)
	check(car.hand and absf(car.wheels[2].roll)<.2 and absf(car.wheels[3].roll)<.2,"Space brakes the rear wheels")
	key(KEY_SPACE,false)
	await ticks(45)
	start = car.global_position
	var drawn: Basis = car.body.wheels[0].basis
	key(KEY_W,true)
	await ticks(60)
	var moved: float = (car.global_position-start).dot(nose)
	check(moved>1 and car.pace()>3 and car.wheels.all(func(w): return w.roll>1 and absf(w.spin)>.01)
		and not drawn.is_equal_approx(car.body.wheels[0].basis),"W drives and spins the wheels (%.2f m, %.2f m/s)" % [moved,car.pace()])
	await tap(KEY_E)
	check(car.driving and not game.player.visible,"no exit at speed")
	key(KEY_W,false)
	await park()
	if not check(not car.driving and game.player.visible and game.player.camera.current and game.player.collision_layer==1,"E restores the driver and camera"):
		return
	await ticks(45)
	var checkpoint: Dictionary = game.saves.snapshot().runtime.vehicle
	var parked: Vector3 = car.position
	await tap(KEY_F5)
	var saved := SaveManager.decode(FileAccess.get_file_as_string(ConvoyState.SLOT))
	# Compare both sides after JSON's integer-to-float conversion.
	var expected: Dictionary = JSON.parse_string(JSON.stringify(checkpoint,"",true,true))
	check(not saved.is_empty() and saved.runtime.vehicle==expected,"F5 preserves parked vehicle data")
	face(car.position+Vector3.UP*1.3)
	await tap(KEY_E)
	if not check(car.driving,"board again at the exit point"):
		return
	key(KEY_A,true)
	key(KEY_SHIFT,true)
	await ticks(5)
	key(KEY_SHIFT,false)
	key(KEY_A,false)
	check(car.steer>.1 and car.wheels[0].steer>car.wheels[1].steer and car.wheels[2].steer==0,"A turns the inside front wheel farther than the outside")
	check(car.boost.on and car.pace()>4 and car.boost.meter<1,"fresh Shift still boosts immediately")
	await park()
	if not check(not car.driving and car.position.distance_to(parked)>1,"parked at a different spot"):
		return
	await tap(KEY_F9)
	await ticks(10)
	check(car.position.distance_to(parked)<.05 and car.bay.snapshot().mounts==checkpoint.mounts and "truck" in game.convoy.fixed,"F9 restores the repaired truck at the saved spot")
	face(car.global_position+Vector3.UP*1.3)
	await tap(KEY_E)
	if not check(car.driving,"saved truck can be driven"):
		return
	key(KEY_W,true)
	await ticks(40)
	key(KEY_W,false)
	# Reproduce a crest without altering the yard. Observe the actual wheel
	# and its drawn hub over three uninterrupted airborne physics steps.
	car.apply_central_impulse(Vector3.UP*car.mass*3.)
	await ticks(11)
	var wheel: TruckWheel = car.wheels[0]
	var spin := wheel.spin
	drawn = car.body.wheels[0].basis
	var free := not wheel.grounded and wheel.roll>1
	await ticks(3)
	check(free and not wheel.grounded and absf(angle_difference(spin,wheel.spin))>.05
		and not drawn.is_equal_approx(car.body.wheels[0].basis),"airborne wheels keep turning with the tread")


func park() -> void:
	key(KEY_S,true)
	await ticks(6)
	check(car.braking and car.engine.gear>0,"S brakes before engaging reverse")
	for i in 90:
		if car.pace()<.5:
			break
		await physics_frame
	key(KEY_S,false)
	await ticks(40)
	await tap(KEY_E)


func camera_clearance() -> void:
	var before: float = car.view.reach
	# A thin overhead beam behind the cab, close enough to catch an unsafe
	# minimum chase distance. No mesh, collision only.
	var beam := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(2,.6,.08)
	beam.add_child(shape)
	game.add_child(beam)
	beam.global_transform = car.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,3.05,-.55))
	await ticks(4)
	var camera := root.get_camera_3d()
	check(camera==game.conversation.camera and camera.current and car.view.shot.global_position.distance_to(camera.global_position)<.01,"active viewport camera follows truck shot")
	var gap: float = beam.to_local(camera.global_position).z-.04
	check(gap>=car.view.ball.radius,"chase camera stays in front of a close beam (gap %.3f m)" % gap)
	await tap(KEY_E)
	beam.queue_free()
	await ticks(5)
	face(car.global_position+Vector3.UP*1.3)
	pad_button(true)
	check(car.driving and car.view.reach>=before-.05,"A reboards at clear chase distance (%.2f of %.2f m)" % [car.view.reach,before])
	# Injected events update Godot's button state, but headless Godot has no
	# connected hardware. Supply just that device list to the real poller.
	var pads: Array[int] = [0]
	car.controls.board(pads)
	car.controls.read(car,null,Vector2.ZERO,pads)
	check(not car.boost.held and car.axis.y==0,"holding interact does not boost")
	pad_button(false)
	car.controls.read(car,null,Vector2.ZERO,pads)
	pad_button(true)
	car.controls.read(car,null,Vector2.ZERO,pads)
	check(car.boost.held and car.axis.y==1,"a fresh A press still requests boost and throttle")
	pad_button(false)
	car.controls.read(car,null,Vector2.ZERO,pads)


func pad_button(down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = JOY_BUTTON_A
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
