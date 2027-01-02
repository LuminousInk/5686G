extends Node

const SENSITIVITY := 0.002
const EARLY_TICKS := 7
# Guns that keep going while the trigger is held.
const AUTO := ["ember","rattler"]
var trigger := 0
var held := false
# Ticks the trigger has been down. A quick click is one shot, even on the guns that keep going.
var down := 0
const SQUEEZE := 11
@onready var player: FPSController = get_parent()
@onready var game = player.get_parent().get_node("Game")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	# Nothing held survives losing the window.
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and game:
		game.armory.aiming = false
		trigger = 0
		held = false
		player.move(Vector2.ZERO)
		if game.front and game.front.thumbs:
			game.front.thumbs.release()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		held = false
	# Release ADS at raw ingress, even when a shell/front/modal owns the event.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and not event.pressed:
		game.armory.aiming = false
	if game.shell and game.shell.opened():
		trigger = 0
		held = false
		game.armory.aiming = false
		return
	if game.news.take(event):
		trigger = 0
		held = false
		game.armory.aiming = false
		get_viewport().set_input_as_handled()
		return
	if game.front and game.front.take(event):
		trigger = 0
		held = false
		game.armory.aiming = false
		get_viewport().set_input_as_handled()
		return
	# The world atlas owns raw input while visible; the paused Field Pad must not translate it.
	if game.corridor.atlas.visible:
		trigger = 0
		held = false
		game.armory.aiming = false
		game.corridor.atlas.handle(event)
		get_viewport().set_input_as_handled()
		return
	event = game.hud.screen.translate(event)
	if game.front and game.front.command(event):
		trigger = 0
		held = false
		game.armory.aiming = false
		return
	# A queued shot belongs to the current input context, not a loaded save or another gun.
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE,KEY_N,KEY_T,KEY_TAB,KEY_M,KEY_B,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_F5,KEY_F9,KEY_R,KEY_E]):
		trigger = 0
		held = false
	# Releases must clear ADS even when an overlay consumes the event.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		game.armory.aiming = false
	if event is InputEventKey and event.physical_keycode==KEY_N and event.pressed and not event.echo:
		if not get_tree().paused and not game.modal and not game.overview.visible:
			game.corridor.atlas.toggle()
		return
	for desk in [game.car.bay,game.plots.desk]:
		if desk.screen:
			if event is InputEventKey and event.pressed and not event.echo:
				desk.input_key(event.physical_keycode)
			return
	if game.car.driving and not event.is_action_pressed("ui_cancel"):
		if get_tree().paused:
			return
		if event is InputEventMouseMotion:
			game.car.look(event.screen_relative*SENSITIVITY*(game.front.feel if game.front else GameSettings.sensitivity))
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_E: game.car.exit_vehicle()
				KEY_C: game.car.toggle_camera()
				KEY_F: game.car.body.light(not game.car.body.lit)
				KEY_F5: game.notify("Get out to save")
				KEY_F9: game.notify("Get out to load")
		return
	var building: bool = game.yard.selected>=0 and not get_tree().paused and not game.modal and game.pad.tab<0 and not game.overview.visible and not game.armory.active
	if building and event.is_action_pressed("ui_cancel"):
		game.yard.hand.back()
		return
	if building and game.yard.hand.input(event):
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		game.armory.aiming = event.pressed and game.armory.can_aim()
		return
	if game.armory.active:
		if event.is_action_pressed("ui_cancel"):
			game.armory.active = false
			game.ticket.close()
		elif event is InputEventKey and event.pressed and not event.echo:
			var index: int = event.physical_keycode-KEY_1
			if index>=0 and index<game.armory.MODS.size():
				game.armory.install(game.armory.MODS.keys()[index])
		return
	if game.overview.visible:
		if event.is_action_pressed("ui_cancel"):
			game.overview.toggle()
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_M:
				game.overview.toggle()
			elif event.physical_keycode == KEY_V:
				call_wave()
			else:
				game.overview.board.input_key(event.physical_keycode)
		elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			game.overview.board.click(event.position)
		return
	if game.pad.tab >= 0:
		if event is InputEventKey and event.pressed and not event.echo:
			game.pad.input_key(event.physical_keycode)
		return
	if game.modal:
		if event.is_action_pressed("ui_cancel"):
			game.ticket.close()
		elif event is InputEventKey and event.pressed and not event.echo:
			game.ticket.choose(event.physical_keycode-KEY_0)
		return
	if event.is_action_pressed("ui_cancel"):
		if game.shell and game.shell.owns_scene():
			game.shell.open("pause")
		else:
			player.set_paused(not get_tree().paused)
	elif not get_tree().paused:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			trigger = EARLY_TICKS
			# Thumbs owns real mobile repeat/lift; its synthetic clicks have no mouse-up.
			held = not Front.touch
			pull_trigger()
		elif event is InputEventMouseMotion:
			player.look(event.screen_relative * SENSITIVITY * (game.front.feel if game.front else GameSettings.sensitivity*lerpf(1,game.armory.zoom/GameSettings.fov,game.armory.view.aim)))
		elif event is InputEventKey and event.physical_keycode == KEY_SPACE and event.pressed and not event.echo:
			player.crouch(false)
			player.jump()
		elif event is InputEventKey and event.physical_keycode == KEY_CTRL and not event.pressed:
			player.crouch(false)
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_T:
					if game.watch and "truck" not in game.convoy.fixed:
						game.notify("Repair the truck in the shed first.")
					elif player.position.distance_to(game.car.position)<4:
						game.car.bay.open("trunk")
				KEY_TAB: game.pad.open(0)
				KEY_M: game.overview.toggle()
				KEY_B: game.plots.desk.build_key()
				KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
					if GunShelf.select(game,event.physical_keycode-KEY_1):
						var hint: String = "Equipped"
						if game.rounds == 0:
							hint = "R  Reload" if game.bag.count(game.weapon.ammo_id)>0 else "No reserve ammo"
						game.notify(game.weapon.name+"   ·   "+hint)
				KEY_F5: game.notify("Saved" if game.saves.save_game() else "Cannot save now")
				KEY_F9:
					if game.watch!=null and game.watch.early_prologue_in_progress():
						game.notify("Loaded" if game.watch.retry_early_prologue() else "No valid save")
					elif game.saves.load_game():
						game.notify("Loaded")
					elif game.hp == 0:
						get_tree().reload_current_scene()
					else:
						game.notify("No valid save")
				KEY_Y: game.yard.grid.wire_action()
				KEY_V: call_wave()
				KEY_R: game.reload_weapon()
				KEY_E:
					if not game.yard.use():
						game.interact()
				KEY_H: game.heal()
				KEY_C: player.crouch(not player.wants_low)
				KEY_CTRL: player.crouch(true)
				KEY_F: player.get_parent().lighting.toggle_headlamp()
				KEY_G: player.get_parent().lighting.cycle()


# Honour a click made just before the weapon is ready. Cadence stays with the session.
func pull_trigger() -> void:
	if not game.armory.can_aim():
		trigger = 0
		return
	if trigger<=0 or game.delay>0:
		return
	trigger = 0
	if game.rounds==0 and game.bag.count(game.weapon.ammo_id)>0:
		game.reload_weapon()
	else:
		game.shoot()


func _physics_process(_delta: float) -> void:
	var free: bool = (game.watch and game.watch.busy()) or get_tree().paused or (game.shell and game.shell.opened()) or game.corridor.atlas.visible or game.overview.visible or not game.hud.screen.current().is_empty()
	var thumbs = game.front.thumbs if game.front else null
	# A context change cannot restore a previously held desktop input.
	if free or (game.watch and game.watch.holstered()) or Front.touch or game.modal or game.hp<=0 or get_node("/root/LimboConsole").is_open():
		held = false
	var mode := Input.MOUSE_MODE_VISIBLE if free or thumbs else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode!=mode and not get_node("/root/LimboConsole").is_open():
		Input.mouse_mode = mode
	down = down+1 if held else 0
	if down>SQUEEZE and not free and game.weapon.id in AUTO and game.rounds>0:
		trigger = maxi(trigger,2)
	trigger = maxi(0,trigger-1) if not free and game.armory.can_aim() else 0
	if not free:
		pull_trigger()
	if free or not game.armory.can_aim() or not (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or (thumbs and thumbs.aim)):
		game.armory.aiming = false
	if get_tree().paused:
		return
	if free or game.modal or game.hp == 0 or get_node("/root/LimboConsole").is_open():
		player.move(Vector2.ZERO)
		return
	var axis := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	)
	if thumbs and not game.car.driving:
		axis = (axis+thumbs.axis).limit_length()
	if game.watch and not game.car.driving:
		axis = game.watch.controls.stick(axis,_delta)
	if game.car.driving:
		DriveInput.poll(game,thumbs,axis)
	else:
		player.move(axis,Input.is_key_pressed(KEY_SHIFT) or (thumbs and thumbs.sprint))


func call_wave() -> void:
	if game.director.acting:
		game.director.ring()
		return
	if Thumbs.in_yard(game):
		game.yard.defense.start_wave()
	else:
		game.notify("Go back to the yard to start a wave")
