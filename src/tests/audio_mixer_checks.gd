extends RefCounted

# Called by audio_route_playback.gd after an ordinary First Watch walk.
# All capture buffers are discarded in memory.
const Grid = preload("res://afterstorm/audio/grid_effects_current.gd")
var beta
var game
var tree: SceneTree
var bank: SoundBank
var check: Callable


func run(host, report: Callable) -> void:
	beta = host
	tree = host.get_tree()
	game = host.game
	bank = game.score.bank
	check = report
	await wind_duck()
	await playback()
	await voice_pressure()


# Compare the same segment of the real host wind, holding gust automation
# still. A silent speech probe isolates the change in the wind on Master.
func measure(capture: AudioEffectCapture) -> float:
	beta.wind.seek(.25)
	await tree.create_timer(.1).timeout
	capture.clear_buffer()
	await tree.create_timer(.45).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	var power := 0.0
	for frame in frames:
		power += frame.length_squared()
	return sqrt(power/maxi(frames.size(),1))


func wind_duck() -> void:
	var room: Acoustics = game.score.room
	room.set_process(false)
	var meter := tap(0)
	var normal := await measure(meter)
	var voice = game.watch.voice
	var speech := AudioStreamWAV.new()
	speech.format = AudioStreamWAV.FORMAT_16_BITS
	speech.mix_rate = 8000
	var silence := PackedByteArray()
	silence.resize(48000)
	speech.data = silence
	voice.player.stream = speech
	voice.player.play()
	await tree.create_timer(.3).timeout
	var ducked := await measure(meter)
	voice.stop()
	await tree.create_timer(.5).timeout
	var restored := await measure(meter)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	room.set_process(true)
	if not check.call(normal>.0001,"First Watch wind reaches Master"):
		return
	var change := linear_to_db(ducked/normal)
	var drift := linear_to_db(restored/normal)
	check.call(absf(change+6)<.8 and absf(drift)<.8,"wind changes %.2f dB under speech and %.2f dB after stop" % [change,drift])


func voice_pressure() -> void:
	for i in 8:
		SoundBank.make_buses()
	var limiters := 0
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i) is AudioEffectHardLimiter:
			limiters += 1
	check.call(limiters==1,"repeated installation leaves one Master limiter")
	var hooks = game.audio
	var point: Vector3 = game.player.global_position+Vector3.UP
	# Force the existing AudioHooks fallback and direct headless emitters.
	var held := bank.mute
	bank.mute = true
	for id in ["footstep.concrete","footstep.caliche","footstep.metal","combat.gunshot",
			"combat.enemy_shot","combat.reload","combat.turret_spinup","locomotive.no6.steam_hiss"]:
		hooks.spatial(id,point)
	for i in 12:
		hooks.cue("combat.hit_confirm")
	bank.mute = held
	var flat: Array = hooks.get_children().filter(func(v): return v is AudioStreamPlayer and v.playing and v.bus=="SFX")
	var spatial: Array = hooks.get_children().filter(func(v): return v is AudioStreamPlayer3D and v.playing and v.bus=="World")
	check.call(spatial.size()==8 and flat.size()==8,"eight persistent emitters leave all eight centered voices available")
	await tree.create_timer(.55).timeout
	check.call(hooks.get_children().all(func(v): return not v is AudioStreamPlayer),"centered feedback voices release after playback")


func peak(capture: AudioEffectCapture) -> float:
	var maximum := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		maximum = maxf(maximum,maxf(absf(frame.x),absf(frame.y)))
	return maximum


func tap(bus: int) -> AudioEffectCapture:
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 2
	AudioServer.add_bus_effect(bus,capture)
	return capture


func playback() -> void:
	if not check.call(Grid.install(bank),"pinned public grid manifest and seven imports"):
		return
	var loaded := 0
	for id in Grid.IDS:
		for path in bank.installed_recordings(id):
			var clip := bank.fetch(path)
			if clip is AudioStreamOggVorbis and clip.get_length()>0:
				loaded += 1
	check.call(loaded==7,"seven real OGG takes decode")
	var world := AudioServer.get_bus_index("World")
	if not check.call(world>0,"world bus exists"):
		return
	var routing := {"Air":"Ambience","Ambience":"World","Hall":"World","Behind":"World","World":"SFX"}
	# A bus created by GameSettings uses Godot's implicit ("") Master send.
	var to_master := AudioServer.get_bus_send(AudioServer.get_bus_index("SFX")) in ["","Master"]
	check.call(to_master and routing.keys().all(func(id): return AudioServer.get_bus_send(AudioServer.get_bus_index(id))==routing[id]),"environment and occlusion sends reach Effects")
	var before := tap(world)
	var after := tap(0)
	beta.wind.stream_paused = true
	await tree.create_timer(.15).timeout
	bank.at("grid.relay",game.score.room.ear()+Vector3.UP*200)
	check.call(not bank.last.has("grid.relay"),"far first request does not choose a take")
	await stereo(before)
	after.clear_buffer()
	before.clear_buffer()
	var point: Vector3 = game.score.room.ear()+Vector3.RIGHT*1.5
	bank.at("grid.breaker",point)
	await tree.create_timer(.25).timeout
	var spatial_peak := peak(before)
	var placed := bank.placed.any(func(v): return v.stream is AudioStreamOggVorbis and v.global_position.is_equal_approx(point))
	check.call(placed and spatial_peak>.001,"spatial breaker mixes at original location, peak %.5f" % spatial_peak)
	before.clear_buffer()
	after.clear_buffer()
	for i in bank.flat.size():
		bank.play("grid.breaker",18)
	await tree.create_timer(.5).timeout
	var source_peak := peak(before)
	var limited := peak(after)
	check.call(source_peak>1 and limited>.5 and limited<=.71,"overlap, World %.4f to Master %.4f" % [source_peak,limited])
	var original := GameSettings.value("sfx")
	GameSettings.change(game,"sfx",0)
	await tree.create_timer(.1).timeout
	after.clear_buffer()
	before.clear_buffer()
	bank.play("grid.toggle")
	await tree.create_timer(.25).timeout
	check.call(peak(before)>.001 and peak(after)<.0001,"Effects off silences an active grid toggle at Master")
	GameSettings.change(game,"sfx",original)
	check.call(before.get_discarded_frames()==0 and after.get_discarded_frames()==0,"no dropped mixer capture frames")
	AudioServer.remove_bus_effect(world,AudioServer.get_bus_effect_count(world)-1)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	beta.wind.stream_paused = false


func stereo(capture: AudioEffectCapture) -> void:
	var right: Vector3 = game.get_viewport().get_camera_3d().global_basis.x
	var ear: Vector3 = game.score.room.ear()
	var peaks := []
	for side in [-1,1]:
		capture.clear_buffer()
		bank.at("grid.relay",ear+right*side*1.8)
		await tree.create_timer(.34).timeout
		var pair := Vector2.ZERO
		for frame in capture.get_buffer(capture.get_frames_available()):
			pair = pair.max(frame.abs())
		peaks.append(pair)
	check.call(peaks[0].x>peaks[0].y and peaks[1].y>peaks[1].x,"relay follows listener left and right %s" % [peaks])
	var last: int = bank.last.get("grid.relay",-1)
	var starts := int(bank.counts.get("grid.relay",0))
	bank.at("grid.relay",ear+right*200)
	check.call(last>=0 and bank.last.get("grid.relay")==last and bank.counts["grid.relay"]==starts+1,"inaudible requests count without consuming the next take")
