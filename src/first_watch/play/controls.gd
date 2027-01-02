extends RefCounted

# The beta host offers each event here before the existing unhandled-input
# path. Releasing a key never confirms a new panel that just opened.
var w
var game
var pad := -1


func setup(director) -> void:
	w = director
	game = w.game


func dispatch(event: InputEvent) -> bool:
	if event is InputEventJoypadButton and event.pressed:
		pad = event.device
		w.overlay.pad = true
	if event is InputEventKey or event is InputEventMouseMotion and event.relative.length_squared()>5.:
		w.overlay.pad = false
	var key: int = (event.physical_keycode if event.physical_keycode else event.keycode) if event is InputEventKey and event.pressed and not event.echo else 0
	var button: int = event.button_index if event is InputEventJoypadButton and event.pressed else -1
	if w.pause.visible:
		w.pause.handle(w.pause.logical_event(event))
		return true
	if w.creator.visible:
		if key==KEY_F1 or button==JOY_BUTTON_START:
			w.take_break()
		else:
			w.creator.handle(w.creator.logical_event(event))
		return true
	for overlay in [w.logbook,w.note,w.sub]:
		if overlay.visible:
			if key==KEY_F1 or button==JOY_BUTTON_START:
				w.take_break()
			else:
				overlay.handle(overlay.logical_event(event))
			return true
	# The selected early wave's F9 must use the same exact pre-wave restore
	# as the real Pause Load, before a legacy page can route it elsewhere.
	if key==KEY_F9 and not LimboConsole.is_open() and w.early_prologue_in_progress():
		if not w.retry_early_prologue():
			w.notice("Couldn’t load the checkpoint.")
		return true
	if w.legacy() or LimboConsole.is_open():
		return false
	if key in [KEY_ESCAPE,KEY_F1] or button==JOY_BUTTON_START:
		w.take_break()
		return true
	if game.car.driving:
		if button==JOY_BUTTON_X:
			game.car.exit_vehicle()
			return true
		return false
	if key==KEY_E or button==JOY_BUTTON_A:
		if w.use():
			return true
		if button==JOY_BUTTON_A:
			game.interact()
			return true
	if button==JOY_BUTTON_X:
		game.player.jump()
		return true
	if not game.convoy.active():
		if event is InputEventMouseMotion:
			return false
		return key not in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT,KEY_F,KEY_SPACE]
	if key==KEY_F5:
		w.notice("Saved" if w.checkpoint() else "Can’t save right now.")
		return true
	if key==KEY_F9:
		if not game.saves.load_game():
			w.notice("Couldn’t load the checkpoint.")
		return true
	if key==KEY_TAB or button==JOY_BUTTON_BACK:
		w.open_record()
		return true
	if key==KEY_I or button==JOY_BUTTON_Y:
		game.pad.open(0)
		return true
	if key==KEY_L:
		w.open_record(1)
		return true
	if game.convoy.day==1:
		match key:
			KEY_B:
				w.open_record(2)
				return true
			KEY_V:
				# Same existing Bell action from touch release or keyboard.
				if game.director.ready_to_ring():
					game.director.ring()
				else:
					w.notice("The watch changes at the fire.")
				return true
			KEY_G,KEY_F3,KEY_F2:
				w.open_record(0)
				return true
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				w.notice("Your "+game.weapon.name+" is issued for tonight. The armory opens at dawn.")
				return true
	if w.holstered():
		if key==KEY_R:
			return true
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			return true
	return false


func stick(axis: Vector2, delta: float) -> Vector2:
	for joy in Input.get_connected_joypads():
		var walk := Vector2(Input.get_joy_axis(joy,JOY_AXIS_LEFT_X),Input.get_joy_axis(joy,JOY_AXIS_LEFT_Y))
		var gaze := Vector2(Input.get_joy_axis(joy,JOY_AXIS_RIGHT_X),Input.get_joy_axis(joy,JOY_AXIS_RIGHT_Y))
		if walk.length()>.21:
			axis += walk.normalized()*remap(walk.length(),.21,1.,0.,1.)
			w.overlay.pad = true
			pad = joy
		if gaze.length()>.18:
			var strength: float = pow(clampf(remap(gaze.length(),.18,1.,0.,1.),0,1),1.64)
			game.player.look(gaze.normalized()*strength*delta*2.64*GameSettings.sensitivity)
			w.overlay.pad = true
			pad = joy
	return axis.limit_length()
