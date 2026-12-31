extends SceneTree

# Fresh XDG_DATA_HOME, LONESTAR_FIRST_WATCH=1, LONESTAR_FRONT=1,
# LONESTAR_AUDIO_FIXTURE=1. The title, treatment prompts and walk take input.
# Only grid cues use the seven credited OGGs. Absent owner slots get silent
# in-memory dispatch probes, never substitute recordings or installed files.
const Grid = preload("res://afterstorm/audio/grid_effects_current.gd")
var beta
var game
var bank: SoundBank
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("AUDIO_", "PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)
	return ok


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func enter() -> void:
	await key(KEY_ENTER,true)
	await key(KEY_ENTER,false)


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if OS.get_environment("LONESTAR_AUDIO_FIXTURE")!="1" or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		print("AUDIO_HOLD requires a fresh isolated campaign directory")
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	beta = current_scene
	await process_frame
	if not check(is_instance_valid(beta.startup) and beta.startup.title.visible and beta.startup.title.cursor=="new","First Watch title selects New game"):
		quit(2)
		return
	await enter()
	for i in 20000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not check(is_instance_valid(game) and is_instance_valid(game.watch) and game.watch.opening.phase=="treatment","Enter loads the medical opening"):
		quit(2)
		return
	bank = game.score.bank
	await enter()
	await enter()
	for i in 500:
		if not paused and game.watch.opening.phase=="":
			break
		await physics_frame
	if not check(not paused and game.watch.opening.phase=="","Skip treatment and Get up return control"):
		quit(2)
		return
	check(beta.wind.bus=="Air" and beta.engine.bus=="World","First Watch routes its own wind and engine through the live score")
	game.score.set_process(false)
	bank.mute = false # Exercise the actual mixer on the headless driver.
	await walk()
	await playback()
	actor_steps()
	await controls()
	await ambience()
	print("AUDIO_RESULT passed=%d failed=%d" % [passed,failed])
	if failed:
		quit(1)
	else:
		await beta.shutdown()


func probe(id: String) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 8000
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(3200)
	clip.data = bytes
	var path := "res://test-only-"+id+".wav"
	bank.sounds[id].files = [path]
	bank.sounds[id].erase("recovered_files")
	bank.streams[path] = clip
	return clip


func walk() -> void:
	var clips := {}
	for id in YardSurfaces.FEET.values():
		clips[id] = probe(id)
	var heard := []
	var witness := func(pace: float):
		var surface: String = game.score.feet_of.under
		var id: String = YardSurfaces.FEET.get(surface,"step.dirt")
		if pace>0 and bank.flat.any(func(v): return v.playing and v.stream==clips[id] and v.bus=="World"):
			heard.append(surface)
	game.player.footfall.connect(witness)
	var from: Vector3 = game.player.global_position
	await key(KEY_W,true)
	for i in 55:
		await physics_frame
	await key(KEY_W,false)
	game.player.footfall.disconnect(witness)
	var distance := from.distance_to(game.player.global_position)
	check(distance>1 and heard.size()>=1,"W walks %.2f m and starts material probes %s" % [distance,heard])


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
	if not check(Grid.install(bank),"pinned public grid manifest and seven imports"):
		return
	var loaded := 0
	for id in Grid.IDS:
		for path in bank.installed_recordings(id):
			var clip := bank.fetch(path)
			if clip is AudioStreamOggVorbis and clip.get_length()>0:
				loaded += 1
	check(loaded==7,"seven real OGG takes decode")
	var world := AudioServer.get_bus_index("World")
	if not check(world>0,"world bus exists"):
		return
	var routing := {"Air":"Ambience","Ambience":"World","Hall":"World","Behind":"World","World":"SFX"}
	# A bus created by GameSettings uses Godot's implicit ("") Master send.
	var to_master := AudioServer.get_bus_send(AudioServer.get_bus_index("SFX")) in ["","Master"]
	check(to_master and routing.keys().all(func(id): return AudioServer.get_bus_send(AudioServer.get_bus_index(id))==routing[id]),"environment and occlusion sends reach Effects")
	var before := tap(world)
	var after := tap(0)
	beta.wind.stream_paused = true
	await create_timer(.15).timeout
	await stereo(before)
	after.clear_buffer()
	before.clear_buffer()
	var point: Vector3 = game.score.room.ear()+Vector3.RIGHT*1.5
	bank.at("grid.breaker",point)
	await create_timer(.25).timeout
	var spatial_peak := peak(before)
	var placed := bank.placed.any(func(v): return v.stream is AudioStreamOggVorbis and v.global_position.is_equal_approx(point))
	check(placed and spatial_peak>.001,"spatial breaker mixes at original location, peak %.5f" % spatial_peak)
	before.clear_buffer()
	after.clear_buffer()
	for i in bank.flat.size():
		bank.play("grid.breaker",18)
	await create_timer(.5).timeout
	var source_peak := peak(before)
	var limited := peak(after)
	check(source_peak>1 and limited>.5 and limited<=.71,"overlap, World %.4f to Master %.4f" % [source_peak,limited])
	var original := GameSettings.value("sfx")
	GameSettings.change(game,"sfx",0)
	await create_timer(.1).timeout
	after.clear_buffer()
	before.clear_buffer()
	bank.play("grid.toggle")
	await create_timer(.25).timeout
	check(peak(before)>.001 and peak(after)<.0001,"Effects off silences an active grid toggle at Master")
	GameSettings.change(game,"sfx",original)
	check(before.get_discarded_frames()==0 and after.get_discarded_frames()==0,"no dropped mixer capture frames")
	AudioServer.remove_bus_effect(world,AudioServer.get_bus_effect_count(world)-1)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	beta.wind.stream_paused = false


func actor_steps() -> void:
	# Exercise gait tracking at the player's actual floor, without changing
	# the camera or spawning a live encounter. Never write surface metadata.
	var actor := CharacterBody3D.new()
	game.add_child(actor)
	var point: Vector3 = game.player.global_position
	var material: String = game.score.feet_of.ground()
	var cue: String = YardSurfaces.FEET.get(material,"step.dirt")
	var original := int(bank.counts.get(cue,0))
	var step := Vector3.RIGHT*2.1
	actor.global_position = point+step
	game.targets.append(actor)
	game.score.feet()
	actor.global_position = point
	game.score.feet()
	var one := bank.placed.any(func(v): return v.playing and v.get_meta("id","")==cue and v.global_position.distance_to(point)<.6)
	check(one and int(bank.counts.get(cue,0))==original+1,"nearby stride uses %s at floor contact" % cue)
	for offset in [1,0,3,0]:
		actor.visible = offset!=1
		actor.global_position = point+step*offset
		game.score.feet()
	actor.set_meta("road",true)
	for offset in [1,0]:
		actor.global_position = point+step*offset
		game.score.feet()
	check(int(bank.counts.get(cue,0))==original+1,"no step after hiding, teleport or vehicle motion")
	game.targets.erase(actor)
	actor.free()


func controls() -> void:
	var held := Feel.live.sfx_gain
	Feel.live.sfx_gain = 6
	var panel := probe("ui.click")
	var hit := probe("impact.wood")
	bank.sounds["impact.wood"].spread = 0
	game.sounds.cue("click",2,.8)
	game.sounds.at("wood",game.score.room.ear(),-1,.75)
	check(bank.flat.any(func(v): return v.playing and v.stream==panel and v.bus=="SFX" and is_equal_approx(v.pitch_scale,.8) and is_equal_approx(v.volume_db,bank.sounds["ui.click"].gain+8)),"UI gain applies once on a centered voice")
	check(bank.placed.any(func(v): return v.playing and v.stream==hit and v.bus in ["World","Hall"] and is_equal_approx(v.pitch_scale,.75) and is_equal_approx(v.volume_db,bank.sounds["impact.wood"].gain+5)),"spatial interaction gain applies once")
	Feel.live.sfx_gain = held
	bank.sounds["impact.flesh"].files = []
	bank.sounds["impact.flesh"].erase("recovered_files")
	game.audio.cue("combat.hit_confirm")
	check(game.audio.get_children().any(func(v): return v is AudioStreamPlayer and v.playing and v.bus=="SFX" and v.stream==game.audio.local["combat.hit_confirm"]),"missing impact keeps the centered feedback cue dry")
	var sfx := AudioServer.get_bus_index("SFX")
	var world := AudioServer.get_bus_index("World")
	var previous := AudioServer.get_bus_effect_count(sfx)
	var effects := AudioServer.get_bus_effect_count(world)
	game.storm.seek(12)
	await process_frame
	await process_frame
	check(AudioServer.get_bus_effect_count(world)==effects+1 and AudioServer.get_bus_effect_count(sfx)==previous and game.watch.voice.player.bus=="SFX" and beta.tick.bus=="SFX","actual storm muffles World while leaving panel and speech clear")
	game.storm.settle(false)
	check(AudioServer.get_bus_effect_count(world)==effects,"storm cleanup releases its effect")


func ambience() -> void:
	var room: Acoustics = game.score.room
	for id in ["wind.yard","ambience.wind","ambience.night","wind.shed"]:
		bank.sounds[id].files = []
		bank.sounds[id].erase("recovered_files")
	game.score.ambience(true)
	check(beta.wind.bus=="Air" and beta.wind.playing and not beta.wind.stream_paused and not bank.has_node("Bed"),"missing ambience keeps First Watch wind on Air")
	var wind := probe("ambience.wind")
	game.score.ambience(true)
	var bed := bank.get_node_or_null("Bed") as AudioStreamPlayer
	if not check(bed!=null and bed.stream is AudioStreamWAV and bed.get_meta("id")=="ambience.wind" and beta.wind.stream_paused,"missing night uses only the installed wind probe"):
		return
	await create_timer(.55).timeout
	check(bed.playing and bed.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and bed.stream.loop_end==1600 and wind.loop_mode==AudioStreamWAV.LOOP_DISABLED,"WAV plays beyond two cycles without mutating the source")
	var before := int(bank.counts.get("wind.shed",0))
	room.shelter = 0
	room.breeze(0)
	room.shelter = 1
	for i in 40:
		room.breeze(0)
	check(int(bank.counts.get("wind.shed",0))==before+1 and not room.shed_wind.playing,"missing sheltered wind only checked once per visit")
	room.shelter = 0
	room.breeze(0)
	probe("wind.shed")
	bank.mute = true
	room.shelter = 1
	room.breeze(0)
	check(not room.checked_shed and int(bank.counts["wind.shed"])==before+1 and not room.shed_wind.playing,"muted entry leaves the shed lookup pending")
	bank.mute = false
	room.breeze(0)
	room.breeze(0)
	check(room.shed_wind.playing and int(bank.counts["wind.shed"])==before+2,"unmute inside the same shelter starts exactly one wind loop")


func stereo(capture: AudioEffectCapture) -> void:
	var right: Vector3 = game.get_viewport().get_camera_3d().global_basis.x
	var ear: Vector3 = game.score.room.ear()
	var peaks := []
	for side in [-1,1]:
		capture.clear_buffer()
		bank.at("grid.relay",ear+right*side*1.8)
		await create_timer(.34).timeout
		var pair := Vector2.ZERO
		for frame in capture.get_buffer(capture.get_frames_available()):
			pair = pair.max(frame.abs())
		peaks.append(pair)
	check(peaks[0].x>peaks[0].y and peaks[1].y>peaks[1].x,"relay follows listener left and right %s" % [peaks])
	var last: int = bank.last.get("grid.relay",-1)
	var starts := int(bank.counts.get("grid.relay",0))
	bank.at("grid.relay",ear+right*200)
	check(last>=0 and bank.last.get("grid.relay")==last and bank.counts["grid.relay"]==starts+1,"inaudible requests count without consuming the next take")
