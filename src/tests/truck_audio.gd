extends SceneTree

# Actual existing TruckSound and TruckTones, independent native mixer.
# No movement/vehicle physics, authored recordings, or hardware audition.
class StormFixture extends RefCounted:
	var game
	var gust := 1.0

var passed := 0
var failed := 0
var vehicle: Node3D
var sound: TruckSound
var master: AudioEffectCapture
var world: AudioEffectCapture


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("TRUCK_AUDIO_", "PASS " if ok else "FAIL ",label)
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


func measure() -> Vector2:
	await create_timer(.1).timeout
	master.clear_buffer()
	world.clear_buffer()
	await create_timer(.28).timeout
	return Vector2(peak(world),peak(master))


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if OS.get_environment("LONESTAR_TRUCK_AUDIO_FIXTURE")!="1" or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/"):
		print("TRUCK_AUDIO_HOLD requires fresh isolated settings")
		quit(2)
		return
	# This is the same production bus startup and original game sound source.
	GameSettings.start()
	TruckSound.tones = TruckTones.bake()
	vehicle = Node3D.new()
	root.add_child(vehicle)
	sound = TruckSound.new()
	sound.setup(vehicle)
	# Godot4.6.3 spatial mixing enumerates actual World3D cameras first.
	# A lone AudioListener3D does not register a camera for the mixer.
	root.audio_listener_enable_3d = true
	var listener := Camera3D.new()
	root.add_child(listener)
	listener.position = Vector3(0,1,3)
	listener.make_current()
	await process_frame
	await process_frame
	if root.get_camera_3d()!=listener or not root.audio_listener_enable_3d:
		print("TRUCK_AUDIO_HOLD active camera/listener unavailable")
		quit(2)
		return
	print("TRUCK_AUDIO_LISTENER current camera and viewport listener ready")
	var world_bus := AudioServer.get_bus_index("World")
	var sfx_bus := AudioServer.get_bus_index("SFX")
	var music_bus := AudioServer.get_bus_index("Music")
	var radio_bus := AudioServer.get_bus_index("Radio")
	if world_bus<0 or sfx_bus<0 or music_bus<0 or radio_bus<0:
		quit(2)
		return
	var music_gain := AudioServer.get_bus_volume_db(music_bus)
	var radio_gain := AudioServer.get_bus_volume_db(radio_bus)
	GameSettings.change(null,"master",100)
	GameSettings.change(null,"sfx",100)
	check(sound.loops.size()==5 and sound.loops.values().all(func(v):return v.bus=="World") and sound.hits.bus=="World" and sound.thud.bus=="World" and AudioServer.get_bus_send(world_bus)=="SFX","all five loops and both contact speakers enter World then Effects")
	check(TruckSound.tones.size()==7 and TruckSound.tones.values().all(func(v):return v is AudioStreamWAV and v.get_length()>0),"seven original nonmusic engine and contact waves are available")
	master = tap(0)
	world = tap(world_bus)
	sound.mix("low",.38,1.)
	sound.mix("high",.22,1.)
	sound.mix("gravel",.17,1.)
	check(sound.loops.low.playing and sound.loops.high.playing and sound.loops.gravel.playing and sound.loops.low.stream==TruckSound.tones.low,"normal existing mix starts original continuous streams")
	var normal := await measure()
	check(normal.x>.001 and normal.y>.001,"real mix reaches World and Master %.5f / %.5f" % [normal.x,normal.y])
	GameSettings.change(null,"sfx",0)
	var off := await measure()
	check(off.x>.001 and off.y<.0001 and sound.loops.low.playing and AudioServer.is_bus_mute(sfx_bus),"Effects Off silences Master while engine continues on World %.5f / %.5f" % [off.x,off.y])
	GameSettings.change(null,"sfx",65)
	var restored := await measure()
	check(restored.x>.001 and restored.y>.001 and not AudioServer.is_bus_mute(sfx_bus) and absf(AudioServer.get_bus_volume_db(sfx_bus)-linear_to_db(.65))<.05,"Effects restoration resumes same mixer and requested 65 percent %.5f / %.5f" % [restored.x,restored.y])
	# Direct production StormSound.muffle component, not a weather event.
	var storm := StormSound.new(StormFixture.new())
	storm.muffle(1.0)
	var filtered := await measure()
	var filtered_ok: bool = filtered.y>.001 and sound.loops.low.bus=="World" and StormSound.effect_slot(world_bus,storm.dull)>=0 and is_equal_approx(storm.dull.cutoff_hz,5200.)
	storm.muffle(0.)
	check(filtered_ok and StormSound.effect_slot(world_bus,storm.dull)<0,"actual storm's World filter covers the active vehicle mix and detaches on clear")
	storm.free()
	for id in TruckSound.LOOPS:
		sound.mix(id,0.,1.)
	await create_timer(.15).timeout
	GameSettings.change(null,"sfx",0)
	master.clear_buffer()
	world.clear_buffer()
	sound.thump(.8)
	sound.crash(.8)
	check(sound.hits.playing and sound.thud.playing and sound.hits.stream==TruckSound.tones.crash and sound.thud.stream==TruckSound.tones.thump,"both actual contact cues start their unchanged waves")
	await create_timer(.25).timeout
	var contact_off := Vector2(peak(world),peak(master))
	check(contact_off.x>.001 and contact_off.y<.0001,"Effects Off also suppresses real contact mix %.5f / %.5f" % [contact_off.x,contact_off.y])
	sound.hits.stop()
	sound.thud.stop()
	GameSettings.change(null,"sfx",100)
	await create_timer(.1).timeout
	master.clear_buffer()
	world.clear_buffer()
	sound.crash(.8)
	await create_timer(.22).timeout
	var contact_on := Vector2(peak(world),peak(master))
	check(contact_on.x>.001 and contact_on.y>.001 and AudioServer.get_bus_volume_db(music_bus)==music_gain and AudioServer.get_bus_volume_db(radio_bus)==radio_gain,"restored contact reaches Master; Music and Radio untouched %.5f / %.5f" % [contact_on.x,contact_on.y])
	sound.hits.stop()
	AudioServer.remove_bus_effect(world_bus,AudioServer.get_bus_effect_count(world_bus)-1)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	vehicle.free()
	listener.free()
	TruckSound.tones.clear()
	await process_frame
	print("TRUCK_AUDIO_RESULT passed=%d failed=%d" % [passed,failed])
	quit(int(failed>0))
