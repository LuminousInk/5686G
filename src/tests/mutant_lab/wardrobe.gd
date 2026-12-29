extends "res://tests/mutant_lab/range.gd"
## Inspect the same pose with and without the separate garment. Only the
## footwear lift changes when the wearable is hidden.

const Fitting = preload("res://tests/mutant_lab/fitting.gd")
const RATE := 120.0
var fit := Fitting.new()
var available := false


func _ready() -> void:
	super()
	if not animator:
		return
	frozen = true
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not fit.attach(visual, cast, args[0], args[1]):
		_error("Pass the external fitting file and its verified SHA-256 after --")
		return
	available = true
	frozen = false
	_describe()


func reset_view() -> void:
	super()
	# Leave room for the shoulder silhouette and to inspect the soles.
	player.position.z = MARK.z + 4.26
	player.camera.fov = 47.0
	player.camera.rotation.x = -0.029


func _error(reason: String) -> void:
	frozen = true
	available = false
	visual.hide()
	readout.error(reason)
	readout.title = "Fitting unavailable"


func _describe() -> void:
	var name := "Equipped" if fit.dressed else "Base mesh"
	var pair := fit.pair
	var reacting := pair.response >= 0
	var clip := pair.hurt.animation if reacting else pair.idle.animation
	elapsed = pair.response if reacting else pair.time
	var label := "Reaction" if reacting else "Idle"
	readout.describe(name + " / " + label, elapsed, clip.length, rate, frozen)
	readout.help = "Space  Reaction    G  Gear    P  Pause    Arrow keys  Step    T  Speed    R  Reset view    H  Hide"


func _process(delta: float) -> void:
	if not available or frozen:
		return
	if not fit.advance(rate * delta):
		_error("Could not sample the fitted pose.")
		return
	_describe()


func step_frame(direction: int) -> void:
	frozen = true
	var pair := fit.pair
	var step := float(direction) / RATE
	if pair.response >= 0:
		var next := clampf(pair.response + step, 0.0, pair.hurt.animation.length)
		step = next - pair.response
		pair.response = -1.0 if next >= pair.hurt.animation.length else next
	pair.time = fposmod(pair.time + step, pair.idle.animation.length)
	if not fit.sample(pair.time, pair.response):
		_error("Could not step the fitted pose.")
		return
	_describe()


func _unhandled_input(event: InputEvent) -> void:
	if not available:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			get_tree().quit()
		return
	if event is InputEventKey and event.pressed:
		var key: Key = event.keycode
		if key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_P, KEY_G, KEY_M, KEY_T]:
			if event.echo:
				return
			match key:
				KEY_SPACE:
					if fit.pair.request_hurt():
						frozen = false
				KEY_ENTER, KEY_KP_ENTER:
					fit.pair.time = 0.0
					fit.pair.response = -1.0
					frozen = false
					if not fit.advance(0.0):
						_error("Could not restart the fitting.")
						return
				KEY_P:
					frozen = not frozen
				KEY_G:
					if not fit.compare():
						_error("Lost the wearable instance.")
						return
				KEY_M:
					if surfaces.select(not surfaces.enabled):
						readout.material_label = "Spec/gloss preview" if surfaces.enabled else "Godot import"
				KEY_T:
					rate = 0.25 if rate == 1.0 else 1.0
			_describe()
			return
	super(event)
