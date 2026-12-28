extends Node3D
## Isolated owner-asset review. No gameplay autostart, save I/O or fallback art.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Yard = preload("res://tests/mutant_lab/rail_yard.gd")
const Readout = preload("res://tests/mutant_lab/readout.gd")
const Controller = preload("res://gameplay/fps_controller.gd")
const Stride = preload("res://tests/mutant_lab/stride.gd")
const CYCLES := 4
const MARK := Vector3(-2.3, 0.0, 10.2)

var cast := Cast.new()
var keys: Array = cast.catalog.actors.keys()
var body := CharacterBody3D.new()
var player := Controller.new()
var readout := Readout.new()
var visual: Node3D
var animator: AnimationPlayer
var selected := -1
var motion := "Watch"
var frozen := false
var stride
var travelling := false
var rate := 1.0
var low_view := false
var eye_position: Vector3
var eye_fov: float


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(readout)
	Yard.build(self)
	add_child(player)
	eye_position = player.camera.position
	eye_fov = player.camera.fov
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		var focus := CameraAttributesPractical.new()
		focus.dof_blur_far_enabled = true
		focus.dof_blur_far_distance = 3.0
		focus.dof_blur_far_transition = 12.0
		focus.dof_blur_amount = 0.033
		player.camera.attributes = focus
	body.name = "Subject"
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)
	reset_view()
	if select(0) and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func reset_view() -> void:
	travelling = false
	low_view = false
	player.camera.position = eye_position
	player.camera.fov = eye_fov
	body.position = MARK
	body.rotation = Vector3(0, PI - 0.25, 0)
	player.position = MARK + Vector3(0, 0.003, 1.69)
	player.velocity = Vector3.ZERO
	player.move(Vector2.ZERO)
	player.rotation = Vector3.ZERO
	player.camera.rotation.x = -0.405
	_describe()


func select(index: int) -> bool:
	var next := wrapi(index, 0, keys.size())
	var model := cast.load_actor(keys[next])
	if not model:
		readout.error(cast.problem)
		return false
	if travelling:
		reset_view()
	if visual:
		visual.free()
	visual = model
	body.add_child(visual)
	var costume: MeshInstance3D = visual.find_children("*", "MeshInstance3D", true, false)[0]
	costume.layers = Yard.SUBJECT_LAYER
	selected = next
	stride = Stride.new(costume.get_node(costume.skeleton))
	animator = visual.find_children("*", "AnimationPlayer", true, false)[0]
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var preview := AnimationLibrary.new()
	for clip: String in ["Watch", "March"]:
		var loop: Animation = animator.get_animation(clip).duplicate()
		loop.loop_mode = Animation.LOOP_LINEAR
		preview.add_animation(clip, loop)
	animator.add_animation_library("preview", preview)
	play(motion, 0)
	return true


func play(action: String, blend := 0.18) -> void:
	if not animator or action not in ["Watch", "March"]:
		return
	if travelling:
		reset_view()
	motion = action
	if frozen or blend == 0.0:
		animator.stop(true)
		blend = 0.0
	animator.play("preview/" + action, blend)
	animator.advance(0.0)
	_describe()


func _describe() -> void:
	if not animator:
		return
	var phase := roundi(animator.current_animation_position * 30.0)
	var info := motion
	if travelling:
		info += "  /  boots" if low_view else "  /  ground"
	if frozen:
		info += "    ·    frame %03d" % phase
	elif rate != 1.0:
		info += "    ·    %.2f×" % rate
	readout.describe(cast.catalog.actors[keys[selected]], selected, info, frozen, travelling)
	if travelling:
		readout.track(animator.current_animation_position, stride.distance)


func ground_pass() -> void:
	if not animator:
		return
	reset_view()
	play("March", 0.0)
	travelling = true
	frozen = false
	body.rotation.y = -PI / 2.0
	body.position.x -= 0.5 * CYCLES * stride.cycle_m
	player.move(Vector2.ZERO)
	player.position = body.position + Vector3(0.25, 0.003, 1.98)
	player.camera.rotation.x = -0.35
	stride.distance = 0.0
	animator.seek(0.0, true)
	_describe()


func toggle_boot_view() -> void:
	if not travelling:
		return
	low_view = not low_view
	# Shift the tracking lens back from its full-body lead. Keep the measured
	# boot sweep inside narrower viewports without moving either capsule.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var boot_fov := clampf(rad_to_deg(2.0 * atan(0.36 / aspect)), 28.0, 76.0)
	player.camera.position = Vector3(-0.20, 0.36, 0.0) if low_view else eye_position
	player.camera.fov = boot_fov if low_view else eye_fov
	player.camera.rotation.x = -0.063 if low_view else -0.35
	_describe()


func advance_ground(metres: float) -> void:
	var left: float = CYCLES * stride.cycle_m - stride.distance
	var moved: float = stride.move(body, clampf(metres, -stride.distance, left), not frozen)
	animator.seek(stride.phase_at(stride.distance), true)
	player.position.x += moved
	readout.track(animator.current_animation_position, stride.distance)
	if left - moved < 0.00001 and metres > 0.0:
		frozen = true
		_describe()


func step_frame(direction: int) -> void:
	if not animator:
		return
	frozen = true
	if travelling:
		advance_ground(stride.frame_delta(direction))
	else:
		var seconds := (roundi(animator.current_animation_position * 30.0) + direction) / 30.0
		# Seeking alone keeps any live crossfade and gives a mixed pose.
		play(motion, 0.0)
		animator.seek(fposmod(seconds, animator.current_animation_length), true)
	_describe()


func _process(delta: float) -> void:
	if animator and not frozen and not travelling:
		animator.advance(delta * rate)


func _physics_process(delta: float) -> void:
	if travelling:
		if not frozen:
			advance_ground(delta * rate * stride.speed)
		return
	var turn := float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))
	body.rotate_y(turn * delta * 1.5)
	var x := float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
	var z := float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	player.move(Vector2(x, z), Input.is_key_pressed(KEY_SHIFT))
	if player.camera.attributes:
		var distance := player.position.distance_to(body.position)
		player.camera.attributes.dof_blur_far_distance = distance + 1.3
	if player.position.distance_to(MARK) > 20:
		reset_view()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not travelling and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.look(event.relative * 0.002)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not event is InputEventKey or not event.pressed:
		return
	if event.keycode in [KEY_LEFT, KEY_RIGHT]:
		step_frame(1 if event.keycode == KEY_RIGHT else -1)
		return
	if event.echo:
		return
	match event.keycode:
		KEY_B:
			toggle_boot_view()
		KEY_G:
			ground_pass()
		KEY_T:
			rate = 0.25 if rate == 1.0 else 1.0
			_describe()
		KEY_ESCAPE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				get_tree().quit()
		KEY_R:
			reset_view()
		KEY_TAB:
			select(selected + (-1 if event.shift_pressed else 1))
		KEY_SPACE:
			play("March" if motion == "Watch" else "Watch")
		KEY_P:
			if animator:
				frozen = not frozen
				_describe()
		KEY_H:
			readout.visible = not readout.visible
		_:
			if event.keycode >= KEY_1 and event.keycode <= KEY_8:
				select(event.keycode - KEY_1)


func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
