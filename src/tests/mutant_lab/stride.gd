extends RefCounted
## March is in place. Convert actual travel back to source time, including the
## short heel-to-toe roll. Values are measurements, not new skeleton keys.
## Reproduce from the private costume with tools/characters/mutant_motion/stride.py.

## Once per forward crossing of the source's heel strike, even at low tick rates.
signal footfall(side: StringName, at_metres: float)

const LANDING_FRAME := 8
const FRAME_RATE := 30.0
const HALF_FRAMES := 18
const FLAT_M_PER_FRAME := 0.02898333
const ROLL_M := [0.0, 0.00279, 0.00782, 0.01502, 0.02278, 0.02718, 0.02861]

var distance := 0.0
var cycle_m: float
var speed: float
var _step := PackedFloat32Array()


func _init(skeleton: Skeleton3D) -> void:
	var kit := skeleton.find_bone("Field kit")
	var depth := skeleton.get_bone_rest(kit).basis.z.length()
	for frame in HALF_FRAMES + 1:
		var extra: float = ROLL_M[clampi(frame - 6, 0, ROLL_M.size() - 1)]
		_step.append(depth * (frame * FLAT_M_PER_FRAME + extra))
	cycle_m = 2.0 * _step[-1]
	speed = cycle_m * FRAME_RATE / (2 * HALF_FRAMES)


func phase_at(metres: float) -> float:
	var stride := fposmod(metres, cycle_m)
	var offset := 0 if stride < _step[-1] else HALF_FRAMES
	var local := stride if offset == 0 else stride - _step[-1]
	var i := clampi(_step.bsearch(local), 1, HALF_FRAMES)
	var t := inverse_lerp(_step[i - 1], _step[i], local)
	return (offset + i - 1 + t) / FRAME_RATE


func frame_delta(direction: int) -> float:
	var loop := floori(distance / cycle_m)
	var frame := loop * 2 * HALF_FRAMES + roundi(phase_at(distance) * FRAME_RATE) + direction
	var step := floori(float(frame) / HALF_FRAMES)
	return step * _step[-1] + _step[posmod(frame, HALF_FRAMES)] - distance


func move(body: CharacterBody3D, requested: float, emit_steps := true) -> float:
	var start := body.position
	var forward := -body.basis.z
	body.move_and_collide(forward * requested)
	var actual := (body.position - start).dot(forward)
	var previous := distance
	distance = maxf(0.0, distance + actual)
	if emit_steps and distance > previous:
		var offset := _step[LANDING_FRAME]
		var first := 1 + floori((previous - offset) / _step[-1])
		var last := floori((distance - offset) / _step[-1])
		for i in range(first, last + 1):
			footfall.emit(&"left" if i % 2 == 0 else &"right", offset + i * _step[-1])
	return actual
