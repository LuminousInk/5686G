extends SceneTree

const EXPECTED := {"mission":19.0, "river_walk":19.0, "capitol":19.0,
	"stockyards":19.0, "dealey":19.0, "wind":16.0, "engine":5.0}
const LOOP = preload("res://beta/ambience_loop.gd")
var failures := 0
var passed := 0

func _initialize() -> void:
	call_deferred("run")

func require(ok: bool, info: String) -> void:
	if not ok:
		failures += 1
		push_error(info)

func run() -> void:
	for id in EXPECTED:
		var before := failures
		var path := "res://beta/sound/%s.wav" % id
		var digest := FileAccess.get_sha256(path)
		var stream := load(path) as AudioStreamWAV
		if stream == null or digest.length() != 64:
			require(false, "missing original local generated ambience: " + id)
			continue
		var seconds: float = stream.get_length()
		var rate: int = stream.mix_rate
		var sample_frames := roundi(seconds * rate)
		var expected_frames := roundi(float(EXPECTED[id]) * rate)
		var original_data: PackedByteArray = stream.data.duplicate()
		var original_format := stream.format
		var original_stereo := stream.stereo
		var original_begin := stream.loop_begin
		var old_end := int(stream.data.size() / 2.0)
		require(rate == 24000, "source rate changed " + id)
		require(not original_stereo, "source channel count changed " + id)
		require(abs(sample_frames - expected_frames) <= 1, "source duration changed " + id)
		require(original_begin == 0, "source loop start is not zero " + id)
		LOOP.configure(stream)
		require(stream.loop_end == sample_frames, "wrong decoded sample-frame loop end " + id)
		require(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "wrong loop mode " + id)
		require(stream.loop_begin == original_begin, "loop start changed " + id)
		require(stream.data == original_data and stream.format == original_format and
			stream.stereo == original_stereo and stream.mix_rate == rate and
			stream.get_length() == seconds, "source samples or native properties changed " + id)
		require(FileAccess.get_sha256(path) == digest, "source WAV changed " + id)
		print(JSON.stringify({"id": id, "format": int(original_format), "seconds": seconds,
			"rate": rate, "bytes": original_data.size(), "old_end": old_end,
			"expected_frames": expected_frames, "native_frames": sample_frames,
			"new_end": stream.loop_end, "sha256": digest}))
		if failures == before:
			passed += 1
	print("AMBIENCE_LOOP_WITNESS %s %d/7" % ["PASS" if failures == 0 else "HOLD", passed])
	quit(0 if failures == 0 else 1)
