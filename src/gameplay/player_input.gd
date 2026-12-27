extends Node

const SENSITIVITY := 0.002
const EARLY_TICKS := 7
var trigger := 0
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
		player.move(Vector2.ZERO)


func _unhandled_input(event: InputEvent) -> void:
	if game.shell.opened():
		trigger = 0
		return
	# The world atlas owns raw input while visible; the paused Field Pad must not translate it.
	if game.corridor.atlas.visible:
		trigger = 0
		game.armory.aiming = false
		game.corridor.atlas.handle(event)
		get_viewport().set_input_as_handled()
		return
	event = game.hud.screen.translate(event)
	if game.story.speaking or game.corridor.south.speaking:
		if event is InputEventKey and event.pressed and not event.echo:
			if game.story.speaking:
				game.story.answer(event.physical_keycode)
			else:
				game.corridor.south.answer(event.physical_keycode)
		return
	# A queued shot belongs to the current input context, not a loaded save or another gun.
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE,KEY_N,KEY_T,KEY_TAB,KEY_M,KEY_B,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_F5,KEY_F9,KEY_R,KEY_E]):
		trigger = 0
	# Releases must clear ADS even when an overlay consumes the event.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		game.armory.aiming = false
	if event is InputEventKey and event.physical_keycode==KEY_N and event.pressed and not event.echo:
		if not get_tree().paused and not game.modal and not game.overview.visible:
			game.corridor.atlas.toggle()
		return
	if game.car.bay.screen:
		if event is InputEventKey and event.pressed and not event.echo:
			game.car.bay.input_key(event.physical_keycode)
		return
	if game.car.driving and not event.is_action_pressed("ui_cancel"):
		if get_tree().paused:
			return
		if event is InputEventMouseMotion:
			game.car.look(event.screen_relative*SENSITIVITY*GameSettings.sensitivity)
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_E: game.car.exit_vehicle()
				KEY_C: game.car.toggle_camera()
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
				game.yard.defense.start_wave()
		return
	if not get_tree().paused and game.yard.selected >= 0 and event.is_action_pressed("ui_cancel"):
		game.yard.select(-1)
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
		if game.shell:
			game.shell.open("pause")
		else:
			player.set_paused(not get_tree().paused)
	elif not get_tree().paused:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if game.yard.selected >= 0:
				game.yard.preview(true)
			else:
				trigger = EARLY_TICKS
				pull_trigger()
		elif event is InputEventMouseMotion:
			player.look(event.screen_relative*SENSITIVITY*GameSettings.sensitivity*lerpf(1,game.armory.zoom/GameSettings.fov,game.armory.view.aim))
		elif event is InputEventKey and event.physical_keycode == KEY_SPACE and event.pressed and not event.echo:
			player.jump()
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_T:
					if player.position.distance_to(game.car.position)<4:
						game.car.bay.open("trunk")
				KEY_TAB: game.pad.open(0)
				KEY_K: game.story.talk()
				KEY_L:
					if game.story.has("deliverance"):
						game.story.ops.flame = not game.story.ops.flame
						game.notify("Deliverance" if game.story.ops.flame else game.weapon.name)
				KEY_M: game.overview.toggle()
				KEY_B: game.yard.select(0 if game.yard.selected < 0 else -1)
				KEY_6:
					if game.yard.selected >= 0:
						game.yard.select(5)
				KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
					if game.yard.selected >= 0:
						game.yard.select(event.physical_keycode-KEY_1)
					elif game.armory.equip(event.physical_keycode-KEY_1):
						var hint: String = "Equipped"
						if game.rounds == 0:
							hint = "R  Reload" if game.bag.count(game.weapon.ammo_id)>0 else "No reserve ammo"
						game.notify(game.weapon.name+"   ·   "+hint)
				KEY_F5: game.notify("Saved" if game.saves.save_game() else "Cannot save now")
				KEY_F9:
					if game.saves.load_game():
						game.notify("Loaded")
					elif game.hp == 0:
						get_tree().reload_current_scene()
					else:
						game.notify("No valid save")
				KEY_Y: game.yard.grid.wire_action()
				KEY_V: game.yard.defense.start_wave()
				KEY_R: game.reload_weapon()
				KEY_E: game.interact()
				KEY_H: game.consume("food")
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
	var free: bool = get_tree().paused or game.shell.opened() or not game.hud.screen.current().is_empty()
	var mode := Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode!=mode and not get_node("/root/LimboConsole").is_open():
		Input.mouse_mode = mode
	trigger = maxi(0,trigger-1) if game.armory.can_aim() else 0
	pull_trigger()
	if not game.armory.can_aim() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		game.armory.aiming = false
	if get_tree().paused:
		return
	if game.shell.opened() or game.overview.visible or game.modal or game.hp == 0 or get_node("/root/LimboConsole").is_open():
		player.move(Vector2.ZERO)
		return
	var axis := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	)
	if game.car.driving:
		game.car.drive(Vector2(-axis.x,-axis.y),Input.is_physical_key_pressed(KEY_SPACE))
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			game.car.fire_vehicle_weapon("roof_mount")
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			game.car.fire_vehicle_weapon("hood_mount")
	else:
		player.move(axis,Input.is_key_pressed(KEY_SHIFT))
