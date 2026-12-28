extends "res://tests/mutant_lab/impact_range.gd"
## Only this opt-in scene drives a disposable target session from taps.

const Targets = preload("res://tests/mutant_lab/terminal_line.gd")
const Formation = preload("res://tests/mutant_lab/formation_line.gd")
const TerminalPanel = preload("res://tests/mutant_lab/terminal_panel.gd")
const Sound = preload("res://tests/mutant_lab/encounter_audio.gd")
const Shadows = preload("res://tests/mutant_lab/shadow_set.gd")
const ORIGIN := View.MARK + Vector3(0, 0, 2.5)
var live: Targets = Formation.new()
var score: TerminalPanel
var sound: Sound
var shadows: Shadows
var last := -1
var until := 0


func _init() -> void:
	drill = live
	line = live
	team = live


func _placement() -> Vector3:
	return ORIGIN


func _controls() -> PanelUI:
	score = TerminalPanel.new()
	return score


func _ready() -> void:
	super._ready()
	if available:
		live.health_changed.connect(_hit)
		if OS.get_environment("MUTANT_LAB_PROFILE") == "mobile":
			shadows = Shadows.new()
			if not shadows.attach(live.arsenal):
				shadows = null
				push_warning("Keeping full shadows. Check the detailed surfaces.")
			_shade()
		if OS.get_environment("MUTANT_LAB_SOUND") == "procedural":
			sound = Sound.new()
			add_child(sound)
			if not sound.attach(live):
				sound.free()
				sound = null
				push_warning("Lab sound disabled. Check the local cue settings.")


func _shade() -> void:
	if shadows and not shadows.step(get_viewport().get_camera_3d()):
		shadows = null
		push_warning("Restored full shadows after losing a caster.")


func _exit_tree() -> void:
	if shadows:
		shadows.close()


func _fail() -> void:
	if sound:
		sound.reset()
	super._fail()


func _hit(index: int, _hp: int, _terminal: bool, tick: int) -> void:
	last = index
	until = tick + 90


func _refresh() -> void:
	super._refresh()
	_shade()
	score.remaining = live.game.targets.size()
	score.maximum = live.game.opponent.max_hp
	score.retired = selected >= 0 and live.receivers[selected].stopped
	score.cooldown = maxf(0.0, float(live.next_contact - live.clock) / live.contact_delay)
	var index := last if selected < 0 and live.clock < until else selected
	score.group = index < 0
	score.subject = "Full lineup" if index < 0 else live.arsenal.items[index].wearer.label
	score.subject_hp = 0 if index < 0 else maxi(0, int(live.shooters[index].get_meta("hp")))
	if paused or panel.hp <= 0:
		return
	if score.remaining == 0 or score.retired:
		panel.choose_motion = false
		panel.armed = true
		if not panel.aiming:
			panel.status = "Range clear" if score.remaining == 0 else "Target down"
	elif live.mode == &"ready":
		panel.choose_motion = live.guns.all(func(g): return g.state in [&"idle", &"defeat"])
		if panel.choose_motion:
			panel.status = "Tap a mutant"
	if live.entries.any(func(e): return e and e.waiting):
		panel.status = "Landing blocked"


func act(command: String) -> void:
	if not available:
		return
	if command == "fire" and paused:
		command = "pause"
	if command == "fire":
		if live.game.hp <= 0 or live.game.targets.is_empty():
			command = "reset"
		elif selected >= 0 and live.receivers[selected].stopped:
			requests.clear()
			for k in live.guns.size():
				selected = (selected + 1) % live.guns.size()
				if not live.receivers[selected].stopped:
					break
			_frame()
			_refresh()
			return
	if command == "reset":
		last = -1
		until = 0
		if sound:
			sound.reset()
	super.act(command)
	if sound:
		sound.freeze(paused)


func _frame() -> void:
	if not available or eye or selected < 0:
		super._frame()
		return
	var camera := view.camera
	camera.make_current()
	var aspect := maxf(get_viewport().get_visible_rect().size.aspect(), 0.35)
	var entry := live.entries[selected]
	var gear := live.guns[selected].gear
	var forward := gear.wearer.visual.global_basis.z.normalized()
	var pivot := gear.wearer.body.global_position
	var time := float(entry.tick) / entry.track.landing if entry else 0.0
	# Pull back before the upper body tips. Follow the descent later than
	# the dropped prop so neither the crest nor the muzzle hides under a key.
	var bend := smoothstep(0.40, 1.06, time)
	var pull := smoothstep(0.08, 0.55, time) * (1.0 - smoothstep(0.59, 1.18, time))
	var center := lerpf(0.38, -0.28, smoothstep(0.24, 1.0, time))
	var height := lerpf(1.68, 0.20, bend) - 0.10 * pull
	var aim := pivot + center * forward + height * Vector3.UP
	var distance := lerpf(5.85, 6.6, smoothstep(0.0, 1.0, time))
	var offset := forward.rotated(Vector3.UP, -0.4 if aspect < 1.0 else -0.59) * distance
	offset.y = lerpf(0.25, 3.65, smoothstep(0.25, 1.05, time))
	var span := lerpf(maxf(6.1, 3.65 / aspect), maxf(4.95, 4.15 / aspect), bend) + 1.2 * pull
	camera.global_position = aim + offset
	camera.look_at(aim)
	camera.fov = clampf(rad_to_deg(2.0 * atan(span * 0.5 / distance)), 20.0, 145.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if available and not paused and not eye and selected >= 0 and live.entries[selected]:
		_frame()
	if sound and available and not paused:
		sound.step()
