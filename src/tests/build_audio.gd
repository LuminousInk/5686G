extends SceneTree

# Actual centered BuildFeel source and real mixer, no new sound or art.
# Direct feedback component calls; not a construction route or device audition.
class YardFixture extends RefCounted:
	var ghost: Node3D

var passed := 0
var failed := 0
var master: AudioEffectCapture
var effects: AudioEffectCapture


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("BUILD_AUDIO_", "PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func tap(bus: int) -> AudioEffectCapture:
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 2
	AudioServer.add_bus_effect(bus,capture)
	return capture


func peak(capture: AudioEffectCapture) -> float:
	var maximum := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		maximum = maxf(maximum,maxf(absf(frame.x),absf(frame.y)))
	return maximum


func clear_meters() -> void:
	master.clear_buffer()
	effects.clear_buffer()


func heard() -> Vector2:
	# Measure captured mixer frames, not scene time; the first startup frame
	# can carry a long scene delta before the audio mixer has caught up.
	var start_effects := effects.get_pushed_frames()
	var start_master := master.get_pushed_frames()
	var wanted := ceili(AudioServer.get_mix_rate()*.28)
	var began := Time.get_ticks_msec()
	var deadline := began+2000
	while Time.get_ticks_msec()-began<280 or effects.get_pushed_frames()-start_effects<wanted or master.get_pushed_frames()-start_master<wanted:
		if Time.get_ticks_msec()>=deadline:
			print("BUILD_AUDIO_HOLD mixer capture did not advance")
			quit(2)
			return Vector2.ZERO
		await process_frame
	return Vector2(peak(effects),peak(master))


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if OS.get_environment("LONESTAR_BUILD_AUDIO_FIXTURE")!="1" or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/"):
		print("BUILD_AUDIO_HOLD requires fresh isolated settings")
		quit(2)
		return
	GameSettings.start()
	var owner := YardFixture.new()
	owner.ghost = Node3D.new()
	root.add_child(owner.ghost)
	var feel = preload("res://gameplay/build_feel.gd").new(owner)
	var sound: AudioStreamPlayer = feel.speaker
	var world_bus := AudioServer.get_bus_index("World")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	var music_bus := AudioServer.get_bus_index("Music")
	var radio_bus := AudioServer.get_bus_index("Radio")
	if min(sfx_bus,world_bus,music_bus,radio_bus)<0:
		quit(2)
		return
	var music_gain := AudioServer.get_bus_volume_db(music_bus)
	var radio_gain := AudioServer.get_bus_volume_db(radio_bus)
	var world_effects := AudioServer.get_bus_effect_count(world_bus)
	GameSettings.change(null,"master",100)
	GameSettings.change(null,"sfx",100)
	master = tap(0)
	effects = tap(sfx_bus)
	# Both real taps must have actually received mixer frames before the
	# first cue. Silence is sufficient for initialization, never for a pass.
	var deadline := Time.get_ticks_msec()+2000
	while effects.get_pushed_frames()==0 or master.get_pushed_frames()==0:
		if Time.get_ticks_msec()>=deadline:
			print("BUILD_AUDIO_HOLD mixer taps did not initialize")
			quit(2)
			return
		await process_frame
	check(sound.bus=="SFX" and is_equal_approx(sound.volume_db,-9.) and sound.get_parent()==owner.ghost,"one existing centered speaker is dry on Effects with unchanged gain")
	clear_meters()
	feel.tick()
	var tick: AudioStream = sound.stream
	var normal := await heard()
	check(tick==feel.voices.tick and normal.x>.001 and normal.y>.001,"actual existing build tick reaches Effects and Master %.5f / %.5f" % [normal.x,normal.y])
	GameSettings.change(null,"sfx",0)
	await create_timer(.1).timeout
	clear_meters()
	feel.lift()
	var lift: AudioStream = sound.stream
	var muted_lift := await heard()
	check(lift==feel.voices.lift and muted_lift.x>.001 and muted_lift.y<.0001,"Effects Off silences existing lift feedback %.5f / %.5f" % [muted_lift.x,muted_lift.y])
	clear_meters()
	feel.refuse("")
	var refused: AudioStream = sound.stream
	var muted_refusal := await heard()
	check(refused==feel.voices.refuse and muted_refusal.x>.001 and muted_refusal.y<.0001,"Effects Off silences existing refusal feedback %.5f / %.5f" % [muted_refusal.x,muted_refusal.y])
	GameSettings.change(null,"sfx",65)
	await create_timer(.1).timeout
	clear_meters()
	feel.lift()
	var restored := await heard()
	check(sound.stream==lift and restored.x>.001 and restored.y>.001 and not AudioServer.is_bus_mute(sfx_bus) and absf(AudioServer.get_bus_volume_db(sfx_bus)-linear_to_db(.65))<.05,"same lift wave resumes with actual 65 percent Effects %.5f / %.5f" % [restored.x,restored.y])
	# Direct existing fallback thunk used by land/raise, not a built piece.
	clear_meters()
	feel.play("thunk",[.24,120,52,.4,5.0])
	var landed := await heard()
	check(sound.stream==feel.voices.thunk and landed.x>.001 and landed.y>.001 and is_equal_approx(sound.volume_db,-9.),"existing fallback landing wave remains unchanged and audible %.5f / %.5f" % [landed.x,landed.y])
	check(AudioServer.get_bus_volume_db(music_bus)==music_gain and AudioServer.get_bus_volume_db(radio_bus)==radio_gain and AudioServer.get_bus_effect_count(world_bus)==world_effects,"Music, Radio and World filters are untouched")
	sound.stop()
	AudioServer.remove_bus_effect(sfx_bus,AudioServer.get_bus_effect_count(sfx_bus)-1)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	feel = null
	owner.ghost.free()
	await process_frame
	print("BUILD_AUDIO_RESULT passed=%d failed=%d" % [passed,failed])
	quit(int(failed>0))
