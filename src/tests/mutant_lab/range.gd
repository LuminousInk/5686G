extends Node3D
## Isolated owner-asset review. No gameplay autostart, save I/O or fallback art.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Yard = preload("res://tests/mutant_lab/rail_yard.gd")
const Readout = preload("res://tests/mutant_lab/readout.gd")
const Controller = preload("res://gameplay/fps_controller.gd")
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


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(readout)
	Yard.build(self)
	add_child(player)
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
	body.position = MARK
	body.rotation = Vector3(0, PI - 0.25, 0)
	player.position = MARK + Vector3(0, 0.003, 1.69)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.camera.rotation.x = -0.405


func select(index: int) -> bool:
	var next := wrapi(index, 0, keys.size())
	var model := cast.load_actor(keys[next])
	if not model:
		readout.error(cast.problem)
		return false
	if visual:
		visual.free()
	visual = model
	body.add_child(visual)
	var costume: MeshInstance3D = visual.find_children("*", "MeshInstance3D", true, false)[0]
	costume.layers = Yard.SUBJECT_LAYER
	selected = next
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
	motion = action
	animator.play("preview/" + action, blend)
	animator.advance(0.0)
	readout.describe(cast.catalog.actors[keys[selected]], selected, motion, frozen)


func _process(delta: float) -> void:
	if animator and not frozen:
		animator.advance(delta)


func _physics_process(delta: float) -> void:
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
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.look(event.relative * 0.002)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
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
				readout.describe(cast.catalog.actors[keys[selected]], selected, motion, frozen)
		KEY_H:
			readout.visible = not readout.visible
		_:
			if event.keycode >= KEY_1 and event.keycode <= KEY_8:
				select(event.keycode - KEY_1)


func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
