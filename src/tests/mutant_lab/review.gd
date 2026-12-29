extends "res://tests/mutant_lab/range.gd"
## Explicit opt-in pose review in the FPS range. Always start on the take.
## The original viewer never opens an external adaptation automatically.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Packet = preload("res://tests/mutant_lab/detail_packet.gd")
const Display = preload("res://tests/mutant_lab/detail_display.gd")
const TITLES := {&"idle": "Idle", &"hurt": "Hit reaction", &"strike": "Strike", &"hold": "Equipment hold"}
const REST_SECONDS := 0.55
var take := Take.new()
var display := Display.new()
var available := false
var reviewing := false
var repeating := true
var hold := 0.0
var cursor := 0.0


func _ready() -> void:
	super()
	if not animator:
		return
	frozen = true
	var args := OS.get_cmdline_user_args()
	var ok := args.size() in [2, 3, 4, 5]
	if ok and args.size() >= 4:
		var packet := Packet.new()
		ok = packet.load_packet(cast, args[2], args[3]) and display.attach(cast, packet)
	if not ok or not take.attach(visual, cast, args[0], args[1]):
		visual.hide()
		readout.error("Check the external take, optional display and their SHA-256 pins.")
		readout.title = "Private review unavailable"
		return
	available = true
	replay()


func replay() -> void:
	take.begin()
	reviewing = true
	hold = 0.0
	frozen = false
	sample(0.0)


func compare_reference() -> void:
	frozen = true
	hold = 0.0
	reviewing = not reviewing
	if reviewing:
		take.begin()
		sample(cursor)
	else:
		cursor = elapsed
		take.reset_reference()
		selected = clips.find(take.reference)
		sample(take.tick / Cast.RATE)


func sample(seconds: float) -> void:
	if reviewing:
		elapsed = clampf(seconds, 0.0, take.animation.length)
		take.seek(elapsed)
		var title: String = TITLES[take.action]
		if display.active:
			title = "Detail · " + title
		readout.describe(title, elapsed, take.animation.length, rate, frozen)
	else:
		super(seconds)
	if not available:
		return
	var toggle := "Source" if reviewing else "Take"
	var mode := "Loop on" if repeating else "Loop off"
	var surface_key := "   M  Material" if readout.material_label else ""
	readout.help = "Enter  Replay    Space  %s    L  %s    P  Pause    ← / →  Step    T  Speed%s    H  Hide" % [
		toggle, mode, surface_key]


func step_frame(direction: int) -> void:
	if not reviewing:
		super(direction)
		return
	frozen = true
	hold = 0.0
	sample(float(roundi(elapsed * Take.RATE) + direction) / Take.RATE)


func compare_surfaces() -> bool:
	if not super():
		return false
	for i in display.meshes.size():
		display.meshes[i].material_override = display.originals[i].get_active_material(0)
	return true


func repeat_delay() -> float:
	return 0.0 if take.action == &"idle" else REST_SECONDS


func _process(delta: float) -> void:
	if not available or frozen:
		return
	if not reviewing:
		super(delta)
		return
	if hold > delta:
		hold -= delta
		return
	var clock := (elapsed / rate + delta) if hold <= 0 else delta - hold
	hold = 0.0
	var duration := take.animation.length / rate
	if repeating:
		var period := duration + repeat_delay()
		clock = fposmod(clock, period)
		if clock >= duration:
			hold = period - clock
	elif clock >= duration:
		frozen = true
	sample(clock * rate)


func _unhandled_input(event: InputEvent) -> void:
	if not available:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			get_tree().quit()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				replay()
				return
			KEY_SPACE:
				compare_reference()
				return
			KEY_L:
				repeating = not repeating
				if hold > 0 and not repeating:
					frozen = true
					hold = 0
				sample(elapsed)
				return
			KEY_P:
				if reviewing and frozen and is_equal_approx(elapsed, take.animation.length):
					replay()
					return
	super(event)
