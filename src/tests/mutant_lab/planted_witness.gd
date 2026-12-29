extends SceneTree
## Play the same response from a series of different phases without restarting
## the cycle. Only write poses into a fresh, external scratch directory.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Planted = preload("res://tests/mutant_lab/planted_player.gd")
const Streams = preload("res://tests/mutant_lab/native_streams.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const RATE := 120
const STEP := 10

var cast := Cast.new()
var pair := Planted.new()
var visual: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or not Paths.folder(args[0]):
		push_error("Supply a private directory, pair settings and a SHA-256 pin.")
		quit(1)
		return
	var path := args[0].path_join("blends.bin")
	visual = cast.load_actor()
	var ok := false
	if visual and Paths.unused(path):
		root.add_child(visual)
		ok = pair.attach(visual, cast, args[1], args[2]) and _controls() and _sample(path)
	if not ok:
		push_error("Could not validate or sample the motion pair.")
	if visual:
		visual.free()
	await process_frame
	quit(0 if ok else 1)


func _controls() -> bool:
	if pair.advance(-1.0) or pair.advance(NAN) or pair.sample(INF, 0) or pair.sample(0, NAN):
		return false
	if not pair.request_hurt() or pair.request_hurt() or not pair.advance(0.05):
		return false
	if pair.request_hurt() or not pair.advance(pair.hurt.animation.length) or pair.response >= 0:
		return false
	if not pair.request_hurt() or not pair.advance(pair.idle.animation.length):
		return false
	return pair.response < 0 and is_equal_approx(pair.time, fposmod(
			pair.hurt.animation.length + 0.05, pair.idle.animation.length))


func _sample(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f or not Streams.surface_data(f, cast.meshes):
		return false
	if not Streams.rest_data(f, visual, pair.rig, pair.idle.skin):
		return false
	var length := roundi(pair.idle.animation.length * RATE)
	var count := roundi(pair.hurt.animation.length * RATE) + 1
	var starts := range(0, length, STEP)
	f.store_32(starts.size())
	f.store_32(count)
	f.store_32(starts.size() * count)
	for start in starts:
		for tick in count:
			if not pair.sample(float(start + tick) / RATE, float(tick) / RATE):
				return false
			if not Streams.pose(f, visual, pair.rig, pair.idle.skin):
				return false
	var ok := f.get_error() == OK
	f.close()
	print("PRIVATE phases=", starts.size(), " ticks=", count, " sampling rate=", RATE)
	return ok
