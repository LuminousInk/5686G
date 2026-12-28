class_name PadSound
extends AudioStreamPlayer

# Original synthesised switchgear for the wrist unit. No sampled audio.
const RATE := 32000
# Strikes per sound: start, ring pitch, ring level, noise level, decay.
const STRIKES := {
	"raise":[[0.0,190,.10,.34,26],[.10,240,.05,.16,34],[.34,310,.16,.30,48],[.40,1250,.10,.12,60]],
	"lower":[[0.0,1050,.08,.12,70],[.05,260,.12,.26,42],[.16,170,.06,.22,24]],
	"tab":[[0.0,820,.22,.34,95],[.028,430,.26,.26,70],[.060,1500,.07,.05,120]],
	"row":[[0.0,2100,.10,.13,210],[.011,1300,.08,.07,190]]
}
static var made := {}


func cue(id: String) -> void:
	if not made.has(id):
		made[id] = strike(id)
	stream = made[id]
	volume_db = -13 if id!="row" else -17
	pitch_scale = randf_range(.97,1.03)
	play()


static func strike(id: String) -> AudioStreamWAV:
	var last: Array = STRIKES[id][-1]
	var count := int((last[0]+7.0/last[4]+.12)*RATE)
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	var dice := RandomNumberGenerator.new()
	dice.seed = 71+id.length()
	var soft := 0.0
	var softer := 0.0
	for i in count:
		var t := float(i)/RATE
		# Two one-pole filters dull the noise into cloth and steel.
		soft += (dice.randf_range(-1,1)-soft)*.42
		softer += (soft-softer)*.30
		var value := 0.0
		for hit in STRIKES[id]:
			var age: float = t-hit[0]
			if age<0:
				continue
			var fade: float = exp(-age*hit[4])*minf(1,age/.0007)
			value += (hit[2]*(sin(TAU*hit[1]*age)+.45*sin(TAU*hit[1]*2.76*age)*exp(-age*60))+hit[3]*softer*2.2)*fade
		value *= minf(1,(count-i)/400.0)
		bytes.encode_s16(i*2,int(clampf(value,-.95,.95)*32767))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = bytes
	return wave
