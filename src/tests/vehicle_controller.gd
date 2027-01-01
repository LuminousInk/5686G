extends "res://tests/vehicle_first_watch.gd"


# Headless Godot tracks injected buttons and axes without listing hardware.
# Run the production device reader with the injected ID after normal input.
class SimulatedPad:
	extends Node
	var car
	var pads: Array[int] = [0]

	func _physics_process(_delta: float) -> void:
		if car.driving:
			car.controls.read(car,null,Vector2.ZERO,pads)


func axis(id: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = id
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func button(id: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = id
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func drive() -> void:
	var spot: Vector3 = car.space.step_out()
	if not check(spot.is_finite(),"clear initial door"):
		return
	game.player.global_position = spot
	game.player.velocity = Vector3.ZERO
	await ticks(8)
	face(car.global_position+Vector3.UP*1.3)
	button(JOY_BUTTON_RIGHT_STICK,true)
	pad_button(true)
	pad_button(false)
	if not check(car.driving,"board with A"):
		return
	var pad := SimulatedPad.new()
	pad.car = car
	car.controls.board(pad.pads)
	game.player.add_child(pad)
	await ticks(30)
	check(not car.view.hood and car.view.mix==0,"holding the look stick button on entry preserves chase")
	button(JOY_BUTTON_RIGHT_STICK,false)
	await ticks(3)
	var active := root.get_camera_3d()
	button(JOY_BUTTON_RIGHT_STICK,true)
	await ticks(35)
	check(car.view.hood and car.view.mix==1 and active.global_position.distance_to(car.body.global_transform*TruckView.HOOD)<.02,
		"a held right stick click switches to hood exactly once")
	button(JOY_BUTTON_RIGHT_STICK,false)
	await ticks(3)
	check(car.view.hood,"releasing the stick leaves the selected camera active")
	button(JOY_BUTTON_RIGHT_STICK,true)
	await ticks(2)
	button(JOY_BUTTON_RIGHT_STICK,false)
	await ticks(25)
	check(not car.view.hood and car.view.mix==0 and active.global_position.distance_to(car.view.shot.global_position)<.02,
		"a second right stick click restores chase")
	var initial: Vector3 = car.position
	axis(JOY_AXIS_TRIGGER_LEFT,.025)
	await ticks(20)
	check(Input.get_joy_axis(0,JOY_AXIS_TRIGGER_LEFT)>.02 and car.axis.y==0 and car.engine.gear==1 and car.braking,
		"trigger at rest retains hill hold and forward gear (axis %.3f gear %d brake %s)" % [car.axis.y,car.engine.gear,car.braking])
	for i in 15:
		axis(JOY_AXIS_TRIGGER_LEFT,.02 if i%2 else 0)
		axis(JOY_AXIS_TRIGGER_RIGHT,0 if i%2 else .02)
		await ticks(2)
	check(car.engine.gear==1 and car.engine.shifting==0 and car.position.distance_to(initial)<.05,"idle trigger noise cannot shift repeatedly")
	axis(JOY_AXIS_TRIGGER_LEFT,.025)
	axis(JOY_AXIS_TRIGGER_RIGHT,.08)
	await ticks(3)
	check(absf(car.axis.y-.08)<.001,"light deliberate throttle keeps its original strength")
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	axis(JOY_AXIS_TRIGGER_RIGHT,1.)
	await ticks(65)
	check(car.axis.y==1 and car.pace()>3 and car.wheels[0].roll>1,"right trigger accelerates")
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	button(JOY_BUTTON_B,true)
	await ticks(15)
	check(not paused and car.hand and car.driving and not game.watch.busy(),"B sets the handbrake without opening a menu")
	button(JOY_BUTTON_B,false)
	axis(JOY_AXIS_TRIGGER_LEFT,1.)
	await ticks(6)
	check(car.braking and car.engine.gear>0,"left trigger brakes first")
	for i in 100:
		if car.pace() < -1.0:
			break
		await ticks(1)
	check(car.engine.gear==-1 and car.pace() < -1.0,"left trigger engages reverse at low speed")
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	await ticks(60)
	button(JOY_BUTTON_START,true)
	button(JOY_BUTTON_START,false)
	await ticks(3)
	check(paused and game.watch.pause.visible,"Start pauses")
	button(JOY_BUTTON_B,true)
	button(JOY_BUTTON_B,false)
	await ticks(3)
	check(not paused and car.driving and not game.watch.busy(),"B dismisses menu")
	button(JOY_BUTTON_X,true)
	button(JOY_BUTTON_X,false)
	await ticks(5)
	check(not car.driving and game.player.is_on_floor(),"exit via X")
	pad.queue_free()
