class_name DriveInput
extends RefCounted

# One tick of driving from keys, mouse, touch and gamepad together.
static func poll(game, thumbs, axis: Vector2) -> void:
	var car = game.car
	var pedals := Vector2(-axis.x,-axis.y)
	var hand := Input.is_physical_key_pressed(KEY_SPACE)
	var boost := Input.is_physical_key_pressed(KEY_SHIFT)
	var fire := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var lob := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if thumbs:
		var down: Array = thumbs.held.values()
		pedals += thumbs.pedals()
		hand = hand or down.has("hand")
		boost = boost or down.has("boost")
		lob = lob or down.has("bomb")
		fire = fire or thumbs.fire
	for pad in Input.get_connected_joypads():
		var stick := Input.get_joy_axis(pad,JOY_AXIS_LEFT_X)
		pedals.x -= stick if absf(stick)>.14 else 0.0
		pedals.y += Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_RIGHT)-Input.get_joy_axis(pad,JOY_AXIS_TRIGGER_LEFT)
		var gaze := Vector2(Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X),Input.get_joy_axis(pad,JOY_AXIS_RIGHT_Y))
		if gaze.length()>.16:
			car.look(gaze*.045)
		hand = hand or Input.is_joy_button_pressed(pad,JOY_BUTTON_B)
		boost = boost or Input.is_joy_button_pressed(pad,JOY_BUTTON_A) or Input.is_joy_button_pressed(pad,JOY_BUTTON_LEFT_STICK)
		fire = fire or Input.is_joy_button_pressed(pad,JOY_BUTTON_RIGHT_SHOULDER)
		lob = lob or Input.is_joy_button_pressed(pad,JOY_BUTTON_LEFT_SHOULDER)
	car.boost.held = boost
	# Boost alone also drives, so a thumb can stay on one button.
	if boost and absf(pedals.y)<.1:
		pedals.y = 1
	car.drive(pedals,hand)
	if fire:
		car.fire_vehicle_weapon("roof_mount")
		car.fire_vehicle_weapon("hood_mount")
	if lob:
		car.lob.throw()
