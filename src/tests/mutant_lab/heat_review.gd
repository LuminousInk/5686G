extends "res://tests/mutant_lab/wardrobe.gd"
## Optional study of socket placement, pose response and distance detail.

const Heat = preload("res://tests/mutant_lab/heat_rig.gd")
const Packet = preload("res://tests/mutant_lab/detail_packet.gd")
const Display = preload("res://tests/mutant_lab/detail_display.gd")
var heat := Heat.new()
var display := Display.new()
var heat_time := 0.0
var last_distance := -1.0


func _ready() -> void:
	super()
	if not available:
		return
	var args := OS.get_cmdline_user_args()
	if args.size() not in [4, 6] or not heat.attach(fit, args[2], args[3]):
		_error("Pass the private heat file and its verified SHA-256 after the fitting arguments.")
		return
	if args.size() == 6:
		var packet := Packet.new()
		if not packet.load_packet(cast, args[4], args[5]) or not display.attach(cast, packet):
			heat.detach()
			_error("The display packet does not match this actor.")
			return
		_describe()
	_refresh()


func reset_view() -> void:
	super()
	player.position.z = MARK.z + 5.15
	player.camera.rotation.x = 0.052


func _describe() -> void:
	super()
	if display.active:
		readout.title = "Detail / " + readout.title
	readout.help = "F  Heat " + ["off", "economy", "full"][heat.quality] + "    " + readout.help


func _refresh(allow_skip := false) -> void:
	if not available:
		return
	var distance := player.camera.global_position.distance_to(body.global_position)
	if allow_skip and is_equal_approx(distance, last_distance):
		return
	last_distance = distance
	if not heat.sample(heat_time, distance):
		_error("Lost the equipment or its heat sockets.")


func _process(delta: float) -> void:
	if available and not frozen:
		heat_time += rate * delta
	super(delta)
	if available:
		_refresh(frozen)


func step_frame(direction: int) -> void:
	var previous := fit.pair.response
	super(direction)
	var advance := float(direction) / RATE
	if previous >= 0.0:
		advance = clampf(previous + advance, 0.0, fit.pair.hurt.animation.length) - previous
	heat_time += advance
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if available and event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F:
				heat.quality = wrapi(heat.quality - 1, 0, 3) as Heat.Quality
				_describe()
				_refresh()
				return
			KEY_ENTER, KEY_KP_ENTER:
				heat_time = 0.0
	super(event)
	if display.active and event is InputEventKey and event.pressed and event.keycode == KEY_M:
		for i in display.meshes.size():
			display.meshes[i].material_override = cast.meshes[i].get_active_material(0)
	if event is InputEventKey and event.pressed and not event.keycode in [KEY_LEFT, KEY_RIGHT]:
		_refresh()
