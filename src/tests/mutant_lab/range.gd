extends Node3D
## Isolated review only. No game startup, persistence or replacement meshes.

const SurfaceReview = preload("res://tests/mutant_lab/surface_review.gd")
const Cast = preload("res://tests/mutant_lab/cast.gd")
const Yard = preload("res://tests/mutant_lab/rail_yard.gd")
const Readout = preload("res://tests/mutant_lab/readout.gd")
const Controller = preload("res://gameplay/fps_controller.gd")
const MARK := Vector3(-2.3, 0.0, 10.2)

var surfaces := SurfaceReview.new()
var cast := Cast.new()
var body := CharacterBody3D.new()
var player := Controller.new()
var readout := Readout.new()
var visual: Node3D
var animator: AnimationPlayer
var clips := PackedStringArray()
var selected := 0
var frozen := false
var rate := 1.0
var elapsed := 0.0
var eye := Vector3.ZERO
var fov := 0.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(readout)
	Yard.build(self)
	add_child(player)
	eye = player.camera.position
	fov = player.camera.fov
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		var focus := CameraAttributesPractical.new()
		focus.dof_blur_far_enabled = true
		focus.dof_blur_far_distance = 4.0
		focus.dof_blur_far_transition = 14.0
		focus.dof_blur_amount = 0.018
		player.camera.attributes = focus
	body.name = "Subject"
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)
	reset_view()
	visual = cast.load_actor(surfaces)
	if not visual:
		readout.error(cast.problem)
		return
	body.add_child(visual)
	for mesh in cast.meshes:
		mesh.layers = Yard.SUBJECT_LAYER
	if surfaces.available and surfaces.select(true):
		readout.material_label = "Spec/gloss preview"
	animator = cast.animator
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	clips = animator.get_animation_list()
	play(0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func reset_view() -> void:
	body.position = MARK
	body.rotation = Vector3(0.0, PI - 0.22, 0.0)
	player.position = MARK + Vector3(0.0, 0.003, 2.56)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.move(Vector2.ZERO)
	player.camera.position = eye
	player.camera.fov = fov
	player.camera.rotation.x = -0.049


func play(index: int) -> void:
	selected = wrapi(index, 0, clips.size())
	animator.play(clips[selected], 0)
	sample(0.0)


func sample(seconds: float) -> void:
	var duration := animator.current_animation_length
	elapsed = clampf(seconds, 0.0, duration)
	animator.seek(elapsed, true)
	readout.describe(clips[selected], elapsed, duration, rate, frozen)


func step_frame(direction: int) -> void:
	frozen = true
	var tick := roundi(elapsed * Cast.RATE) + direction
	sample(fposmod(tick / Cast.RATE, animator.current_animation_length))


func compare_surfaces() -> bool:
	if not surfaces.select(not surfaces.enabled):
		return false
	readout.material_label = "Spec/gloss preview" if surfaces.enabled else "Godot import"
	sample(elapsed)
	return true


func _process(delta: float) -> void:
	if animator and not frozen:
		sample(fposmod(elapsed + rate * delta, animator.current_animation_length))


func _physics_process(delta: float) -> void:
	var turn := float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))
	body.rotate_y(turn * delta * 1.5)
	var x := float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
	var z := float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	player.move(Vector2(x, z), Input.is_key_pressed(KEY_SHIFT))
	if player.camera.attributes:
		player.camera.attributes.dof_blur_far_distance = player.position.distance_to(body.position) + 1.2
	if player.position.distance_to(MARK) > 20:
		reset_view()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.look(event.relative * 0.002)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step := -4 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 4
			player.camera.fov = clampf(player.camera.fov + step, 20.0, 88.0)
	if not event is InputEventKey or not event.pressed:
		return
	if animator and event.keycode in [KEY_LEFT, KEY_RIGHT]:
		step_frame(1 if event.keycode == KEY_RIGHT else -1)
		return
	if event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			get_tree().quit()
	if not animator:
		return
	match event.keycode:
		KEY_SPACE:
			play(selected + 1)
		KEY_T:
			rate = 0.25 if rate == 1.0 else 1.0
			sample(elapsed)
		KEY_R:
			reset_view()
		KEY_P:
			frozen = not frozen
			sample(elapsed)
		KEY_M:
			compare_surfaces()
		KEY_H:
			readout.visible = not readout.visible


func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
