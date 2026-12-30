extends RefCounted

static var sounds := {}

static func preview(id: String) -> Texture2D:
	if id=="yard_overview":
		return load("res://beta/print/no_six.svg")
	var path := "res://beta/"+id+".jpg"
	if ResourceLoader.exists(path):
		return load(path)
	var folder := "phase3" if id=="yard_overview" else "visuals"
	var file := ProjectSettings.globalize_path("res://../artifacts/"+folder+"/"+id+".png")
	if FileAccess.file_exists(file):
		return ImageTexture.create_from_image(Image.load_from_file(file))
	return preload("res://world/texas.png")

# Clean checkouts can play before optional full-length WAV stems are generated.
static func sound(id: String) -> AudioStreamWAV:
	if sounds.has(id):
		return sounds[id]
	var file := "res://beta/sound/"+id+".wav"
	if ResourceLoader.exists(file):
		sounds[id] = load(file)
		return sounds[id]
	var stream := AudioStreamWAV.new()
	stream.mix_rate = 16000
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var rumble := id=="engine"
	var short := id.contains(".") or id in ["loot","click"]
	var samples := 4000 if short else 32000
	var data := PackedByteArray()
	data.resize(samples*2)
	var air := 0.
	var frequency := 43. if rumble else float(132+id.hash()%700)
	for i in samples:
		var t := float(i)/stream.mix_rate
		air = lerpf(air,rng.randf_range(-1.,1.),.07)
		var tone := sin(TAU*frequency*t)
		var value := air*.29
		if short:
			value = (air*1.5+tone*.19)*exp(-t*25.)
		elif rumble:
			value += .11*tone+.04*sin(TAU*86*t)
		data.encode_s16(i*2,clampi(roundi(value*32767),-32768,32767))
	stream.data = data
	sounds[id] = stream
	return stream
