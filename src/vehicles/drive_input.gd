class_name DriveInput
extends RefCounted

# Even a trace of pedal input releases the hill hold and requests a gear.
const TRIGGER_REST := .04
var waiting_shift := false
var waiting_a: Array[int] = []
var view_held: Array[int] = []


# Sprint and First Watch's interact button also mean boost behind the wheel.
# Ignore only the presses carried in from on foot, until each is released.
func board(pads: Array[int]) -> void:
	waiting_shift = Input.is_physical_key_pressed(KEY_SHIFT)
	waiting_a.clear()
	view_held.clear()
	for pad in pads:
		if Input.is_joy_button_pressed(pad,JOY_BUTTON_A):
			waiting_a.append(pad)
		if Input.is_joy_button_pressed(pad,JOY_BUTTON_RIGHT_STICK):
			view_held.append(pad)


# One tick of driving from keys, mouse, touch and gamepad together.
static func poll(game, thumbs, axis: Vector2) -> void:
	game.car.controls.read(game.car,thumbs,axis,Input.get_connected_joypads())


func read(car, thumbs, axis: Vector2, pads: Array[int]) -> void:
	var pedals := Vector2(-axis.x,-axis.y)
	var hand := Input.is_physical_key_pressed(KEY_SPACE)
	var shift := Input.is_physical_key_pressed(KEY_SHIFT)
	waiting_shift = waiting_shift and shift
	var boost := shift and not waiting_shift
	var fire := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var lob := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if thumbs:
		var down: Array = thumbs.held.values()
		pedals += thumbs.pedals()
		hand = hand or down.has("hand")
		boost = boost or down.has("boost")
		lob = lob or down.has("bomb")
		fire = fire or thumbs.fire
	for pad in pads:
		var stick := Input.get_joy_axis(pad,JOY_AXIS_LEFT_X)
		pedals.x -= stick if absf(stick)>.14 else 0.0
		pedals.y += pedal(pad,JOY_AXIS_TRIGGER_RIGHT)-pedal(pad,JOY_AXIS_TRIGGER_LEFT)
		var gaze := Vector2(Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X),Input.get_joy_axis(pad,JOY_AXIS_RIGHT_Y))
		if gaze.length()>.16:
			car.look(gaze*.045)
		# Clicking the look stick uses the same view switch and model limits as C.
		if not Input.is_joy_button_pressed(pad,JOY_BUTTON_RIGHT_STICK):
			view_held.erase(pad)
		elif not view_held.has(pad):
			view_held.append(pad)
			car.toggle_camera()
		hand = hand or Input.is_joy_button_pressed(pad,JOY_BUTTON_B)
		var a := Input.is_joy_button_pressed(pad,JOY_BUTTON_A)
		if not a:
			waiting_a.erase(pad)
		boost = boost or (a and not waiting_a.has(pad)) or Input.is_joy_button_pressed(pad,JOY_BUTTON_LEFT_STICK)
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


static func pedal(pad: int, trigger: JoyAxis) -> float:
	var value := Input.get_joy_axis(pad,trigger)
	return value if value>TRIGGER_REST else 0.0
