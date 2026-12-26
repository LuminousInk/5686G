extends Node

const SENSITIVITY := 0.002
@onready var player: FPSController = get_parent()
@onready var game = player.get_parent().get_node("Game")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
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
			game.shoot()
		elif event is InputEventMouseMotion:
			player.look(event.screen_relative * SENSITIVITY)
		elif event is InputEventKey and event.physical_keycode == KEY_SPACE and event.pressed and not event.echo:
			player.jump()
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_R: game.reload_weapon()
				KEY_E: game.interact()
				KEY_H: game.heal()
				KEY_F: player.get_parent().lighting.toggle_headlamp()
				KEY_G: player.get_parent().lighting.cycle()


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	if game.modal or game.hp == 0:
		player.move(Vector2.ZERO)
		return
	var axis := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	)
	player.move(axis, Input.is_key_pressed(KEY_SHIFT))
