extends RefCounted
## Original lab effects. Use the project's existing mono percussion synthesis.
## Swept oscillators add the rising motor or charge and the short discharge.

const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const HZ := FeelSounds.RATE
# Every row uses FeelSounds.strike parameters in the same order.
const REPORTS := {
	"stream": [
		[0.000, 160, 0.4, 1.2, 49, 0.85, 0.35],
		[0.004, 76, 0.9, 0.8, 22, 0.26, 0.15],
		[0.032, 46, 0.5, 0.5, 15, 0.17, 0],
		[0.057, 1150, 0.14, 0.29, 84, 0.86, 0.58],
		[0.081, 350, 0.2, 0.2, 45, 0.68, 0.26]],
	"charge": [
		[0.000, 250, 0.55, 1.05, 59, 0.97, 0.64],
		[0.003, 2360, 0.18, 0.25, 14, 0.98, 0.35],
		[0.014, 61, 0.96, 1.0, 9, 0.21, 0.22],
		[0.070, 120, 0.26, 0.57, 13, 0.32, 0.35],
		[0.141, 44, 0.34, 0.47, 8, 0.15, 0.0]],
	"pulse": [
		[0.000, 320, 0.33, 0.82, 42, 0.70, 0.50],
		[0.004, 84, 0.85, 0.64, 16, 0.24, 0.25],
		[0.022, 67, 0.72, 0.44, 14, 0.16, 0.12],
		[0.055, 810, 0.09, 0.54, 10, 0.75, 0.62],
		[0.120, 93, 0.26, 0.4, 14, 0.23, 0.11]],
	"double": [
		[0.000, 886, 0.42, 0.57, 73, 0.80, 0.24],
		[0.006, 139, 0.86, 0.54, 22, 0.35, 0.14],
		[0.026, 2880, 0.1, 0.26, 39, 0.93, 0.4],
		[0.069, 371, 0.20, 0.35, 19, 0.33, 0.22]],
	"salvo": [
		[0.000, 213, 0.6, 1.2, 36, 0.79, 0.36],
		[0.011, 91, 0.83, 1.05, 15, 0.36, 0.2],
		[0.028, 57, 0.5, 0.62, 11, 0.21, 0],
		[0.085, 488, 0.19, 0.38, 73, 0.72, 0.30],
		[0.112, 1410, 0.10, 0.23, 88, 0.84, 0.31]],
}
const CONTACT := {
	"boot": [
		[0.000, 103, 0.63, 0.47, 48, 0.20, 0.26],
		[0.023, 59, 0.91, 0.62, 24, 0.25, 0.05],
		[0.036, 933, 0.06, 0.33, 47, 0.73, 0.26],
		[0.069, 1754, 0.05, 0.30, 27, 0.85, 0.44]],
	"strap": [
		[0.000, 73, 0.77, 0.54, 28, 0.14, 0.14],
		[0.035, 448, 0.30, 0.35, 20, 0.44, 0.54],
		[0.080, 874, 0.19, 0.46, 17, 0.73, 0.16]],
	"plate": [
		[0.000, 111, 0.86, 0.79, 24, 0.32, 0.13],
		[0.004, 1512, 0.38, 0.48, 27, 0.82, 0.27],
		[0.013, 764, 0.36, 0.28, 23, 0.72, 0.26]],
	"drop": [
		[0.000, 98, 0.83, 0.81, 15, 0.53, 0.32],
		[0.003, 570, 0.33, 0.58, 16, 0.64, 0.22],
		[0.046, 1290, 0.18, 0.28, 24, 0.72, 0.3],
		[0.071, 195, 0.24, 0.39, 53, 0.43, 0.19],
		[0.138, 674, 0.13, 0.21, 61, 0.82, 0.32]],
	"fall": [
		[0.000, 75, 0.69, 0.73, 16, 0.22, 0.07],
		[0.014, 44, 1.0, 0.48, 10, 0.16, 0.15],
		[0.045, 203, 0.26, 0.42, 18, 0.31, 0.33],
		[0.068, 542, 0.09, 0.29, 12, 0.63, 0.22],
		[0.149, 92, 0.22, 0.36, 14, 0.30, 0.07]],
}
const SHARED := {
	"load": "mag", "catch": "blood", "tick": "tick", "knock": "pop",
	"metal": "metal", "dirt": "dirt", "stone": "stone", "wood": "wood",
}
const RELOAD_TICKS := [0.0, 37.0, 61.0, 66.0]

# Start and end speed for each imposed warning. Keep the end on the
# issuing weapon's physics tick, including odd tick counts.
const START := {
	"stream": [31.0, 195.0], "charge": [136.0, 1050.0], "pulse": [66.0, 349.0],
	"double": [350.0, 1397.0], "salvo": [45.0, 121.0],
}


static func _write(samples: PackedFloat32Array) -> AudioStreamWAV:
	var high := 0.000001
	for x in samples:
		high = maxf(high, absf(x))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	var end := samples.size() - 1
	for i in samples.size():
		var fade := minf(1.0, minf(i / 12.0, (end - i) / 180.0))
		data.encode_s16(i * 2, roundi(30000.0 * tanh(samples[i] * 1.7 / high) * fade))
	var result := AudioStreamWAV.new()
	result.mix_rate = HZ
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.data = data
	return result


static func _windup(pattern: String, ticks: int) -> AudioStreamWAV:
	var spec: Array = START[pattern]
	var mechanical := pattern in ["stream", "salvo"]
	var speed := float(spec[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = pattern.hash()
	var wave := PackedFloat32Array()
	wave.resize(ticks * HZ / Fire.HZ)
	var angle := 0.0
	var air := 0.0
	for i in wave.size():
		var t := float(i) / wave.size()
		var rate := lerpf(speed, spec[1], t * (2.0 - t))
		angle += TAU * rate / HZ
		air += (rng.randf_range(-1.0, 1.0) - air) * lerpf(0.13, 0.46, t)
		var x := sin(angle)
		if mechanical:
			var teeth := pow(maxf(0.0, cos(angle)), 7)
			x = 0.37 * x + 0.19 * sin(angle * 3.0) + (0.38 + teeth) * air
			if pattern == "salvo":
				x *= 0.12 + pow(maxf(0.0, cos(t * 20.0)), 6)
		else:
			x = 0.39 * x + 0.31 * sin(angle * 1.023) + 0.13 * sin(angle * 2.73) + air * 0.44
		wave[i] = x * (0.1 + 0.9 * t) * smoothstep(0.0, 0.08, t)
	return _write(wave)


static func _report(pattern: String) -> AudioStreamWAV:
	var hit := FeelSounds.strike(REPORTS[pattern], ("lab/" + pattern).hash())
	if pattern in ["stream", "salvo"]:
		return hit
	var data := hit.data
	var wave := PackedFloat32Array()
	wave.resize(data.size() / 2)
	var laser := pattern == "double"
	var peak := 2420.0 if laser else (1532.0 if pattern == "charge" else 756.0)
	var phase := 0.0
	for i in wave.size():
		var t := float(i) / HZ
		var bend := exp(-t * (25.0 if laser else 15.0))
		phase += TAU * (peak * bend + 65) / HZ
		var arc := sin(phase) + 0.35 * sin(phase * 1.043)
		wave[i] = data.decode_s16(2 * i) / 32768.0 + arc * (0.62 if laser else 0.35) * bend
	return _write(wave)


static func _air() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71513
	var wave := PackedFloat32Array()
	wave.resize(roundi(HZ * 0.31))
	var air := 0.0
	for i in wave.size():
		var t := float(i) / wave.size()
		air += (rng.randf_range(-1.0, 1.0) - air) * lerpf(0.16, 0.03, t)
		wave[i] = air * (t + 0.06) * exp(-9.3 * t)
	return _write(wave)


static func build(patterns: PackedStringArray) -> Dictionary:
	var bank := {}
	for style in patterns:
		if style not in Fire.PATTERNS or style not in REPORTS or style not in START:
			return {}
		if bank.has("shot/" + style):
			continue
		bank["shot/" + style] = _report(style)
		bank["warn/" + style] = _windup(style, Fire.PATTERNS[style][0])
	for id in CONTACT:
		bank[id] = FeelSounds.strike(CONTACT[id], ("lab/" + id).hash())
	for id in SHARED:
		var tone: String = SHARED[id]
		if not FeelSounds.RECIPES.get(tone) is Array or FeelSounds.RECIPES[tone].is_empty():
			return {}
		var parts: Array = FeelSounds.RECIPES[tone].duplicate(true)
		if id == "load":
			# The two catches and final settle follow the actual dial.
			if parts.size() != RELOAD_TICKS.size():
				return {}
			for i in parts.size():
				parts[i][0] = RELOAD_TICKS[i] / Fire.HZ
		bank[id] = FeelSounds.strike(parts, tone.hash())
	bank["miss"] = _air()
	return bank
