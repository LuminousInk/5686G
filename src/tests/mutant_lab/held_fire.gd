extends RefCounted
## Lab NPC only. Fire on the physics clock. Resolve each hit from the actual
## emitter, then let the project's visual pool draw the same shot.

const Equipment = preload("res://tests/mutant_lab/held.gd")
const Reaction = preload("res://tests/mutant_lab/armed_reaction.gd")
const Sweep = preload("res://tests/mutant_lab/sweep_action.gd")
const Session = preload("res://gameplay/session.gd")
const HZ := 60
const WINDUP := 37
const RECOVER := 50
const RELOAD := 100
const MAGAZINE := 8
const BURST := 4
const INTERVAL := 8
# Lab rhythms in physics ticks. Session and enemy data still own damage and reach.
const PATTERNS := {
	"stream": [WINDUP, BURST, INTERVAL, "rattler"],
	"charge": [58, 1, 24, "arcwell"],
	"pulse": [44, 2, 16, "zenith"],
	"double": [32, 2, 11, "ember"],
	"salvo": [39, 3, 10, "sundog"],
}

signal changed(state: StringName, tick: int)
signal fired(origin: Vector3, end: Vector3, kind: String, hit_player: bool)
signal cue(name: StringName, position: Vector3)

var game: Session
var gear: Equipment
var reaction: Reaction
var melee := Sweep.new()
var shooter: CharacterBody3D
var pool: WeaponVfxPool
var reach := 0.0
var damage := 0
var color: Color
var speed := 0.0
var state := &"idle"
var elapsed := 0
var tick := 0
var rounds := MAGAZINE
var spent := 0
var fired_at := -INTERVAL
var cooldown := 0
var windup := WINDUP
var burst := BURST
var interval := INTERVAL
var capacity := MAGAZINE
var reload_phase := 0.0
var interrupted_at := 0.0
var return_ticks := 0
var cycles := 0


func setup(session: Session, held: Equipment, actor: CharacterBody3D, vfx: WeaponVfxPool,
		profile: Dictionary, effect: Dictionary, pattern := "stream") -> bool:
	if game or not session or not session.is_inside_tree() or not held or not held.intact():
		return false
	if not actor or not actor.is_inside_tree() or not session.player or not vfx or not vfx.is_inside_tree():
		return false
	if not PATTERNS.has(pattern) or not profile.has_all(["game_damage", "range"]) or not effect.has_all(["speed", "tracer"]):
		return false
	reach = float(profile.range)
	damage = int(profile.game_damage)
	speed = float(effect.speed)
	color = Color(String(effect.tracer))
	if not is_finite(reach) or not is_finite(speed) or reach <= 0.0 or speed <= 0.0 or damage < 1:
		return false
	var rhythm: Array = PATTERNS[pattern]
	windup = rhythm[0]
	burst = rhythm[1]
	interval = rhythm[2]
	capacity = burst * 2
	rounds = capacity
	fired_at = -interval
	game = session
	gear = held
	shooter = actor
	pool = vfx
	if gear.rotor:
		gear.rotor.reset()
	_indicator()
	return true


func _indicator() -> void:
	_warning()
	if gear.meter:
		var progress := reload_phase if state == &"reload" else 0.0
		if state == &"stagger" and return_ticks > 0:
			progress = interrupted_at * (1.0 - smoothstep(0.0, float(return_ticks), float(elapsed)))
		gear.meter.show_level(rounds, capacity, cycles, progress, color)


func _warning() -> void:
	if not gear:
		return
	var age := tick - fired_at
	var level := 0.0
	if state == &"windup":
		level = float(elapsed + 1) / windup
	elif state == &"burst" and spent < burst and rounds > 0:
		level = 0.82 * clampf(float(age) / interval, 0.0, 1.0)
	if gear.meter:
		gear.meter.set_warning(level)
	if gear.finish:
		var flash := 1.0 - smoothstep(0.0, 7.0, float(age)) if state == &"burst" else 0.0
		gear.finish.drive(level, flash, color)


func _enter(next: StringName) -> void:
	state = next
	elapsed = 0
	changed.emit(state, tick)


func _origin() -> Vector3:
	return gear.wearer.visual.global_position + Vector3.UP * 1.2


func _clear(to: Vector3) -> bool:
	# A long prop can poke through a thin wall even though the muzzle ray is clear.
	var hit := game.ray(_origin(), to, [shooter.get_rid()])
	return hit.is_empty()


func _can_start() -> bool:
	var target := game.player.global_position + Vector3.UP
	var start := _origin()
	if start.distance_to(target) > reach or not _clear(gear.emitter.global_position):
		return false
	return game.ray(start, target, [shooter.get_rid()]).get("collider") == game.player


func _shoot() -> void:
	var marker := gear.emitter
	var from := marker.global_position
	if rounds == 0 or not _clear(from):
		_enter(&"recover")
		return
	var direction := marker.global_basis.z.normalized()
	var far := from + direction * reach
	var hit := game.ray(from, far, [shooter.get_rid()])
	var to: Vector3 = hit.get("position", far)
	var target: Object = hit.get("collider")
	var player_hit := target == game.player
	var kind := "blood" if player_hit else Feel.surface(target)
	var mark := target is StaticBody3D and not target.has_meta("piece") and not target.has_meta("pickup")
	rounds -= 1
	spent += 1
	fired_at = tick
	cooldown = interval
	pool.muzzle(marker, from, color, 1.17)
	pool.shoot(from, to, hit.get("normal", Vector3.UP), kind, mark, color, speed)
	if player_hit:
		game.damage(damage)
	cue.emit(&"combat.gunshot", from)
	fired.emit(from, to, kind, player_hit)


func swing(track: Sweep.Track) -> bool:
	if not _alive() or state != &"idle" or cooldown > 0 or not track or track.gear != gear:
		return false
	if tick - fired_at < interval or not melee.begin(track, game, shooter, tick / float(HZ)):
		return false
	_enter(&"sweep")
	cue.emit(&"sweep_warn", track.point())
	return true


func interrupt(defeated: bool, frames := 21) -> void:
	if state == &"defeat":
		return
	# A second short hit cannot shorten an interruption already in progress.
	cooldown = maxi(cooldown if state == &"stagger" else 1, frames)
	if defeated:
		melee.clear()
		_enter(&"defeat")
	elif state != &"stagger":
		interrupted_at = reload_phase if state == &"reload" else 0.0
		if melee.resolved:
			cooldown = maxi(cooldown, melee.finish - elapsed)
		return_ticks = melee.cancel()
		if interrupted_at > 0.0:
			return_ticks = maxi(gear.return_path.duration(interrupted_at), mini(cooldown, 21))
		cooldown = maxi(cooldown, return_ticks)
		_enter(&"stagger")
	_warning()


func react(strong: bool) -> bool:
	if not reaction or reaction.gear != gear or state == &"defeat" or not _alive():
		return false
	if game.hp <= 0 or not game.modal.is_empty() or not shooter.is_visible_in_tree():
		return false
	var phase := clampf(float(tick - fired_at) / interval, 0.0, 1.0)
	var count := reaction.request(strong, phase)
	if count == 0:
		return false
	# Finish any previously started reload retraction before the hit pose.
	# Only the existing reload completion path can grant ammunition.
	interrupt(false, 1)
	cooldown = maxi(cooldown, maxi(0, return_ticks - elapsed) + count)
	return true


func _alive() -> bool:
	return gear and gear.ready and is_instance_valid(gear.emitter) and is_instance_valid(shooter) \
			and is_instance_valid(game) and is_instance_valid(game.player) and is_instance_valid(pool)


func _pose() -> bool:
	var distance := gear.wearer.body.global_position.distance_to(game.player.global_position)
	var seconds := tick / float(HZ)
	reload_phase = 0.0
	if melee.track:
		return melee.pose(elapsed, seconds, distance)
	if gear.reload_take:
		if state == &"reload":
			reload_phase = clampf(elapsed / float(RELOAD), 0.0, 1.0)
			return gear.refill(reload_phase, seconds, distance)
		if state == &"stagger" and interrupted_at > 0.0 and return_ticks > 0 and elapsed <= return_ticks:
			# Retrace the tested motion. A cancelled reload never grants rounds.
			reload_phase = gear.return_path.retract(interrupted_at, float(elapsed) / return_ticks)
			return gear.refill(reload_phase, seconds, distance)
	if state == &"stagger" and reaction and reaction.current:
		return reaction.step(seconds, distance)
	var phase := clampf(float(tick - fired_at) / interval, 0.0, 1.0)
	return gear.sample(phase * gear.stance.animation.length, seconds, distance)


func advance(trigger: bool) -> bool:
	if not _alive():
		return false
	if state == &"defeat" or game.hp <= 0 or not game.modal.is_empty() or not gear.wearer.body.is_visible_in_tree():
		return true
	tick += 1
	elapsed += 1
	cooldown = maxi(cooldown - 1, 0)
	if not _pose() or not gear.emitter.is_visible_in_tree():
		return false
	match state:
		&"sweep":
			var event := melee.resolve(game, shooter, damage, elapsed)
			if not event.is_empty():
				cue.emit(event, melee.track.point())
			if state == &"sweep" and elapsed >= melee.finish:
				gear.stance.begin()
				melee.clear()
				_enter(&"idle")
		&"idle":
			if rounds == 0:
				_enter(&"reload")
				cue.emit(&"combat.reload", gear.emitter.global_position)
			elif trigger and _can_start():
				_enter(&"windup")
				cue.emit(&"windup", gear.emitter.global_position)
		&"windup":
			if not trigger:
				_enter(&"idle")
			elif elapsed >= windup:
				spent = 0
				_enter(&"burst")
				_shoot()
		&"burst":
			if cooldown == 0:
				if spent == burst or rounds == 0 or not trigger:
					_enter(&"recover")
				else:
					_shoot()
		&"recover":
			if elapsed >= RECOVER:
				_enter(&"idle")
		&"reload":
			if elapsed >= RELOAD:
				rounds = capacity
				cycles += 1
				_enter(&"idle")
		&"stagger":
			if cooldown == 0:
				_enter(&"idle")
	if gear.rotor:
		gear.rotor.step(state == &"windup" or state == &"burst")
	_indicator()
	return true
