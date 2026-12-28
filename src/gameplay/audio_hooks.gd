extends Node

signal triggered(id: String)
var slots := {}
var unresolved := {}
var counts := {}


func _ready() -> void:
	for slot in get_parent().data("audio/sfx_manifest").assets:
		slots[slot.id] = slot


func cue(id: String) -> void:
	if not slots.has(id):
		return
	counts[id] = counts.get(id,0)+1
	triggered.emit(id)
	var score = get_parent().get("score")
	if score and score.answer(id,null,1.0):
		return
	var slot: Dictionary = slots[id]
	var stream := resolve_stream(id, slot)
	if not stream:
		return
	if get_child_count()>=8:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = slot.gain_db+(6.0 if synthesized.has(id) else 0.0)
	if AudioServer.get_bus_index(slot.bus)>=0:
		player.bus = slot.bus
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


var emitters := {}


func spatial(id: String, point: Vector3, pitch := 1.0) -> void:
	if not slots.has(id):
		return
	counts[id] = counts.get(id,0)+1
	triggered.emit(id)
	var score = get_parent().get("score")
	if score and score.answer(id,point,pitch):
		return
	var slot: Dictionary = slots[id]
	if not emitters.has(id):
		var source := SpatialAudio3D.new()
		source.volume_db = slot.gain_db
		source.stream = resolve_stream(id, slot)
		if synthesized.has(id) or id in ["combat.gunshot","combat.enemy_shot"]:
			# Short fictional action cue stays dry, including a licensed local stream.
			# This avoids an uninitialized reverb player on immediate first playback.
			source.reverb_enabled = false
		if synthesized.has(id):
			source.volume_db += 8.0
		if not source.stream:
			source.reverb_enabled = false
			source.process_mode = Node.PROCESS_MODE_DISABLED
		emitters[id] = source
		add_child(source)
	var emitter: SpatialAudio3D = emitters[id]
	emitter.global_position = point
	if emitter.stream:
		emitter.pitch_scale = pitch*Feel.jitter()
		emitter.do_play()


# Original abstract, deliberately non-realistic electronic game feedback.
# No sampled audio and no music. Existing local approved streams take precedence.
const FALLBACK_RATE := 24000
const FALLBACK_LENGTHS := {
	"combat.gunshot": 0.14,
	"combat.enemy_shot": 0.42,
	"combat.reload": 0.24,
	"combat.hit_confirm": 0.09,
}
var fallback_streams := {}
var synthesized := {}


func fallback_stream(id: String) -> AudioStreamWAV:
	if not FALLBACK_LENGTHS.has(id):
		return null
	if fallback_streams.has(id):
		return fallback_streams[id]
	var duration: float = FALLBACK_LENGTHS[id]
	var frames := roundi(duration * FALLBACK_RATE)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	var state: int = 17309
	for i in frames:
		var t := float(i) / FALLBACK_RATE
		var x := t / duration
		var edge := minf(1.0, minf(t / 0.004, (duration - t) / 0.009))
		var sample := 0.0
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var grain := float(state) / 1073741823.5 - 1.0
		match id:
			"combat.gunshot":
				# Clearly electronic, descending energy chirrup rather than a firearm recording.
				sample = (0.52 * sin(TAU * (740.0*t - 1350.0*t*t)) +
					0.18 * sin(TAU * (1110.0*t - 800.0*t*t)) +
					0.10 * grain) * exp(-5.0*x)
			"combat.enemy_shot":
				# Synthesized noise crack over a falling thump, with a short tail.
				sample = (0.80 * grain * exp(-34.0*x) + 0.62 * sin(TAU * (128.0*t - 120.0*t*t)) * exp(-9.0*x) +
					0.16 * grain * exp(-5.0*x))
			"combat.reload":
				# An abstract reset stutter, not a recording of physical mechanisms.
				var pulse := maxf(0.0, 1.0 - absf(t - 0.035) / 0.035)
				pulse += 0.65 * maxf(0.0, 1.0 - absf(t - 0.14) / 0.045)
				sample = (0.38 * sin(TAU * 420.0*t) + 0.16 * grain) * pulse
			"combat.hit_confirm":
				sample = (0.42 * sin(TAU * (970.0*t - 950.0*t*t)) +
					0.12 * grain) * exp(-4.0*x)
		var value := roundi(clampf(sample * edge, -0.88, 0.88) * 32767.0)
		bytes.encode_s16(i * 2, value)
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = FALLBACK_RATE
	wave.stereo = false
	wave.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wave.data = bytes
	fallback_streams[id] = wave
	return wave


func resolve_stream(id: String, slot: Dictionary) -> AudioStream:
	var path = slot.asset.local_path
	if path is String and path.begins_with("res://") and ResourceLoader.exists(path, "AudioStream"):
		var original := load(path) as AudioStream
		if original:
			synthesized.erase(id)
			return original
	# The diagnostic deliberately remains true: an authored local file is absent.
	unresolved[id] = true
	var generated := fallback_stream(id)
	if generated:
		synthesized[id] = true
	return generated
