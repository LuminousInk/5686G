class_name TruckTones
extends RefCounted

# Original engine and road sounds, summed from decaying tones and filtered noise. Nothing is sampled.
const RATE := 22050
const LOW_RPM := 1102.5
const HIGH_RPM := 2756.25


static func bake() -> Dictionary:
	return {"low":wave(motor(2400,8,[[62,150,1.0],[118,90,.55],[236,46,.25]],.16,3),true),
		"high":wave(motor(960,20,[[124,110,1.0],[262,60,.6],[540,34,.34],[1130,18,.16]],.22,5),true),
		"gravel":wave(gravel(),true),"skid":wave(band(.9,820,.985,11,1),true),"wind":wave(band(1.3,260,.93,17,0),true),
		"thump":wave(knock(.3,74,.3,0),false),"crash":wave(knock(.8,58,.8,1),false)}


static func wave(data: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	# Centre the wave first, or every start and stop would click.
	var middle := 0.0
	for value in data:
		middle += value/data.size()
	var peak := .001
	for i in data.size():
		data[i] -= middle
		peak = maxf(peak,absf(data[i]))
	var bytes := PackedByteArray()
	bytes.resize(data.size()*2)
	for i in data.size():
		bytes.encode_s16(i*2,roundi(data[i]/peak*27000))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = RATE
	out.data = bytes
	if looped:
		out.loop_mode = AudioStreamWAV.LOOP_FORWARD
		out.loop_end = data.size()
	return out


# Eight uneven firing pulses per cycle. The tails wrap, so the loop has no seam.
static func motor(cycle: int, count: int, tones: Array, hiss: float, seed_value: int) -> PackedFloat32Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var data := PackedFloat32Array()
	data.resize(cycle*count)
	var shift := [0.0,.016,-.012,.02,-.006,.013,-.018,.007]
	var force := [1.0,.72,.9,.62,.96,.78,.66,.88]
	var breath := 0.0
	for turn in count:
		for k in 8:
			var from := int((turn+(k+shift[k]*3)/8.0)*cycle)
			var hard: float = force[k]*dice.randf_range(.86,1.12)
			var tail := int(tones[0][1]*5)
			for i in tail:
				var t := float(i)/RATE
				var value := 0.0
				for tone in tones:
					value += sin(TAU*tone[0]*t)*exp(-i/float(tone[1]))*tone[2]
				breath = lerpf(breath,dice.randf_range(-1,1),.3)
				value += breath*hiss*2*exp(-i/(tones[0][1]*.6))
				data[posmod(from+i,data.size())] += value*hard*minf(1,i/6.0)
	for i in data.size():
		data[i] = tanh(data[i]*1.25)
	return data


# Resonant noise. Two passes settle the filter so the ends meet.
static func band(seconds: float, tone: float, ring: float, seed_value: int, wobble: float) -> PackedFloat32Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var count := int(seconds*RATE)
	var noise := PackedFloat32Array()
	var data := PackedFloat32Array()
	noise.resize(count)
	data.resize(count)
	for i in count:
		noise[i] = dice.randf_range(-1,1)
	var a := 0.0
	var b := 0.0
	for turn in 2:
		for i in count:
			var x := float(i)/count
			var pitch := tone*(1+wobble*(.05*sin(TAU*7*x)+.03*sin(TAU*17*x)))
			var c := 2*ring*cos(TAU*pitch/RATE)*a-ring*ring*b+noise[i]*(1-ring)
			b = a
			a = c
			data[i] = c*(1+wobble*.35*sin(TAU*31*x))
	return data


static func gravel() -> PackedFloat32Array:
	var data := band(1.1,420,.72,23,0)
	var dice := RandomNumberGenerator.new()
	dice.seed = 29
	for i in data.size():
		data[i] *= .5
	for grain in 260:
		var from := dice.randi()%data.size()
		var tone := dice.randf_range(900,3600)
		var hard := pow(dice.randf(),2)*.8
		for i in 90:
			data[(from+i)%data.size()] += sin(TAU*tone*i/RATE)*exp(-i/16.0)*hard
	return data


static func knock(seconds: float, tone: float, hiss: float, metal: float) -> PackedFloat32Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	var data := PackedFloat32Array()
	data.resize(int(seconds*RATE))
	var soft := 0.0
	for i in data.size():
		var t := float(i)/RATE
		soft = lerpf(soft,dice.randf_range(-1,1),.35)
		var value := sin(TAU*(tone*t-tone*.35*t*t))*exp(-t*15)+soft*hiss*exp(-t*(11 if metal else 30))
		for part in [[311.0,9.0],[523.0,12.0],[867.0,15.0],[1390.0,22.0]]:
			value += metal*.13*sin(TAU*part[0]*t)*exp(-t*part[1])
		data[i] = value*minf(1,i/12.0)*minf(1,(data.size()-i)/400.0)
	return data
