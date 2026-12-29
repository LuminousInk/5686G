extends "res://tests/mutant_lab/terminal_range.gd"
## The lab can drive one complete bout without touching player inventory,
## player combat input, game UI or saved progress.

const Fight = preload("res://tests/mutant_lab/clash_line.gd")
const Clock = preload("res://tests/mutant_lab/clash_panel.gd")
var fight := Fight.new()
var clock: Clock
var marker_tick := -99
var flash_tick := -99


func _init() -> void:
	live = fight
	drill = fight
	line = fight
	team = fight
	eye = true


func _controls() -> PanelUI:
	clock = Clock.new()
	score = clock
	return clock


func _ready() -> void:
	super._ready()
	if available:
		fight.cue.connect(_mark)
		fight.contacted.connect(_contact)


func _flash(message: String, clear: bool) -> void:
	clock.recent = message
	clock.escaped = clear
	flash_tick = fight.clock


func _shot(i: int, start: Vector3, end: Vector3, kind: String, hit: bool) -> void:
	super._shot(i, start, end, kind, hit)
	_flash("PLAYER   −%d HP" % fight.guns[i].damage if hit else "SHOT EVADED", not hit)


func _mark(i: int, event: StringName, _point: Vector3) -> void:
	if event == &"sweep_hit":
		_flash("PLAYER   −%d HP" % fight.guns[i].damage, false)
	elif event == &"sweep_miss":
		_flash("SWING EVADED", true)


func _contact(i: int, at: Vector3, _normal: Vector3, _kind: StringName, _metal: bool) -> void:
	var hp := maxi(0, int(fight.shooters[i].get_meta("hp")))
	clock.dealt = maxi(0, score.subject_hp - hp)
	flash_tick = -99
	var camera := get_viewport().get_camera_3d()
	if camera and not camera.is_position_behind(at):
		marker_tick = fight.clock
		clock.hit_marker = camera.unproject_position(at)


func _frame() -> void:
	if not available:
		return
	selected = fight.opponent
	if not eye:
		super._frame()
		return
	var visor := fight.player.camera
	visor.make_current()
	var gear := fight.guns[selected].gear
	var body := gear.wearer.body.global_position
	var forward := gear.wearer.visual.global_basis.z.normalized()
	var distance := body.distance_to(fight.player.global_position)
	var aspect := maxf(0.35, get_viewport().get_visible_rect().size.aspect())
	var near := 1.0 - smoothstep(2.2, 4.1, distance)
	var entry := fight.entries[selected]
	var fall := float(entry.tick) / entry.track.landing if entry else 0.0
	var low := smoothstep(0.33, 1.0, fall)
	var target := body + forward * lerpf(0.41, -0.28, low)
	target.y += lerpf(1.77 + 0.26 * near, 0.22, low)
	visor.look_at(target)
	var span := lerpf(2.83, 2.95, smoothstep(4.1, 6.8, distance))
	var tangent := lerpf(span / maxf(2.1, distance), 1.02, near) + 0.06 * low
	tangent *= maxf(1.0, lerpf(0.63, 0.78, near) / aspect)
	visor.fov = minf(135.0, rad_to_deg(2.0 * atan(tangent)))


func _refresh() -> void:
	super._refresh()
	var gun := fight.guns[selected]
	var entry := fight.entries[selected]
	var foot := fight.foot
	clock.capacity = gun.capacity
	clock.rounds = gun.rounds
	clock.paused = paused
	clock.selecting = fight.phase == &"ready"
	clock.finished = panel.hp <= 0 or (entry and entry.settled)
	clock.close = not foot.arrived()
	clock.stepping = false
	var at := foot.local().x
	panel.lane = (at - foot.station.x) * 2.0 / foot.EDGE - 1.0 if clock.close else at / foot.SPREAD
	panel.lane = clampf(panel.lane, -1.0, 1.0)
	clock.hit_alpha = clampf(1.0 - (fight.clock - marker_tick) / 10.0, 0, 1)
	clock.flash = clampf(1.0 - (fight.clock - flash_tick) / 28.0, 0, 1)
	panel.choose_motion = clock.selecting and not paused
	panel.armed = paused or clock.finished
	if paused or panel.hp <= 0 or entry or fight.blocked:
		return
	if clock.selecting:
		panel.status = "Walk or rush"
	elif gun.state == &"sweep":
		if gun.elapsed < gun.melee.warning:
			panel.status = "Dodge right"
			panel.aiming = true
			panel.progress = float(gun.elapsed) / gun.melee.warning
			clock.stepping = at - foot.station.x < 0.08
		else:
			panel.status = "Counter now"
	elif fight.phase == &"retreat" and gun.state == &"idle":
		panel.status = "Backing away"
	elif fight.phase == &"ranged" and gun.state == &"idle":
		panel.status = "Taking aim"


func act(command: String) -> void:
	if not available or command in ["flinch", "stagger"]:
		return
	if command == "fire" and (not clock.selecting or paused):
		command = "reset" if clock.finished else "pause"
	if command in ["previous", "next"]:
		if paused or not (clock.selecting or clock.finished):
			return
		if clock.finished:
			act("reset")
		var to := wrapi(selected + (-1 if command == "previous" else 1), 0, fight.guns.size())
		if not fight.focus(to):
			_fail()
			return
		contacts.clear()
		requests.clear()
		shift = 0
		_frame()
		_refresh()
		return
	if command == "reset":
		marker_tick = -99
		flash_tick = -99
		shift = 0
	if command == "camera":
		marker_tick = -99
	super.act(command)
