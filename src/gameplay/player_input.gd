extends Node

const SENSITIVITY := 0.002
@onready var player: FPSController = get_parent()
@onready var game = player.get_parent().get_node("Game")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if game.story.speaking:
		if event is InputEventKey and event.pressed and not event.echo:
			game.story.answer(event.physical_keycode)
		return
	if game.corridor.south.speaking:
		if event is InputEventKey and event.pressed and not event.echo:
			game.corridor.south.answer(event.physical_keycode)
		return
	if game.corridor.atlas.visible:
		game.corridor.atlas.handle(event)
		get_viewport().set_input_as_handled()
		return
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
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_E: game.car.exit_vehicle()
				KEY_C: game.car.toggle_camera()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		game.armory.aiming = event.pressed and not get_tree().paused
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
		player.set_paused(not get_tree().paused)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if get_tree().paused else Input.MOUSE_MODE_CAPTURED
	elif not get_tree().paused:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if game.yard.selected >= 0:
				game.yard.preview(true)
			else:
				game.shoot()
		elif event is InputEventMouseMotion:
			player.look(event.screen_relative * SENSITIVITY)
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
					else:
						game.armory.equip(event.physical_keycode-KEY_1)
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
				KEY_H: game.heal()
				KEY_F: player.get_parent().lighting.toggle_headlamp()
				KEY_G: player.get_parent().lighting.cycle()


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	if game.overview.visible or game.modal or game.hp == 0 or get_node("/root/LimboConsole").is_open():
		player.move(Vector2.ZERO)
		return
	var axis := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	)
	if game.car.driving:
		game.car.drive(Vector2(-axis.x,-axis.y))
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			game.car.fire_vehicle_weapon("roof_mount")
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			game.car.fire_vehicle_weapon("hood_mount")
	else:
		player.move(axis,Input.is_key_pressed(KEY_SHIFT))
