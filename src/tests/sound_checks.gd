extends RefCounted

# The library names real files, variants never repeat at once, voices are bounded, and nothing breaks in silence.


static func run(game, check: Callable) -> void:
	var tree: SceneTree = game.get_tree()
	var bank := SoundBank.new()
	game.add_child(bank)
	var ok: bool = bank.sounds.size()>90 and bank.tunes.size()>=8
	for bus in ["Music","SFX","Ambience"]:
		ok = ok and AudioServer.get_bus_index(bus)>0
	var files := 0
	for id in bank.sounds:
		var entry: Dictionary = bank.sounds[id]
		files += entry.files.size()
		ok = ok and AudioServer.get_bus_index(entry.bus)>0 and not entry.credit.is_empty()
	for id in ["title","yard_calm","town","tension","raid","boss","road","aftermath"]:
		ok = ok and bank.tunes.has(id)
	check.call(ok and files>250,"sound library lists %d recordings on their buses" % files)
	ok = true
	for id in bank.sounds:
		var before := ""
		for i in 12:
			var now := bank.choose(id)
			ok = ok and (now!=before or bank.sounds[id].files.size()==1)
			before = now
	check.call(ok,"no sound repeats the same take twice running")
	# Silent, headless and with an unknown name: every call is safe and still counted.
	var post := Node3D.new()
	game.add_child(post)
	bank.play("ui.click")
	bank.at("mutant.roar",Vector3(3,1,3),-2,.9)
	bank.play("no.such.sound")
	bank.music("raid",.1)
	bank.music("raid",.1)
	bank.music("",.1)
	bank.ambience("ambience.wind",.1)
	# The game's own score shares the bus. Quiet it for this.
	if game.score.bank.ducking:
		game.score.bank.ducking.kill()
	bank.duck(12,.05)
	ok = bank.loop_at("engine.idle",post)==null and bank.counts["mutant.roar"]==1 and bank.counts["raid"]==1
	# A machine without the recordings: a named file that is not there.
	var bare := SoundBank.new({"sounds":{"gone":{"files":["res://archive/audio/sfx/gone.ogg"],"gain":0,"bus":"SFX","credit":"none"}},
		"music":{"gone":{"file":"res://archive/audio/music/gone.ogg","gain":0,"credit":"none"}}})
	game.add_child(bare)
	bare.mute = false
	bare.play("gone")
	bare.at("gone",Vector3.ZERO)
	bare.music("gone",.1)
	ok = ok and bare.loop_at("gone",post)==null and bare.fetch("res://archive/audio/sfx/gone.ogg")==null
	await tree.physics_frame
	check.call(ok,"missing recordings and headless runs stay silent without a fault")
	# With a stream in hand the voices are reused, never multiplied.
	var hiss := AudioStreamWAV.new()
	hiss.mix_rate = 8000
	hiss.data = PackedByteArray([0,0,0,0]) if hiss.format==AudioStreamWAV.FORMAT_8_BITS else PackedByteArray()
	bare.streams["res://archive/audio/sfx/gone.ogg"] = hiss
	var held := bare.get_child_count()
	for i in 60:
		bare.at("gone",Vector3(i,0,0))
		bare.play("gone")
	var steady := bare.loop_at("gone",post)
	ok = bare.get_child_count()==held and steady!=null and steady==bare.loop_at("gone",post) and post.get_child_count()==1
	check.call(ok and bare.counts["gone"]>=60,"sixty sounds at once share the same twenty voices")
	post.queue_free()
	bank.queue_free()
	bare.queue_free()
	await tree.create_timer(.2).timeout
	check.call(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))==SoundBank.LOUD.Music,"music comes back up after a duck")
	await partial_recordings(game,check)
	await voice_ambience(game,check)
	await paused_breath(game,check)


# Exact partial-install cases use in-memory silent WAV test streams, not
# downloaded recordings. This tests actual stream selection and assignment.
static func partial_recordings(game, check: Callable) -> void:
	var missing := "res://test-partial-missing.wav"
	var original_a := "res://test-partial-a.wav"
	var original_b := "res://test-partial-b.wav"
	var recovered := "res://test-partial-recovered.wav"
	var bank := SoundBank.new({"sounds":{
		"partial":{"files":[missing,original_a,original_b],"gain":0,"bus":"SFX"},
		"priority":{"files":[missing,original_a],"recovered_files":[recovered],"gain":0,"bus":"SFX"},
		"empty":{"files":[missing],"gain":0,"bus":"SFX"}
	}})
	game.add_child(bank)
	bank.mute = false
	var sample_a := AudioStreamWAV.new()
	sample_a.mix_rate = 8000
	sample_a.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(16000)
	sample_a.data = data
	var sample_b := sample_a.duplicate() as AudioStreamWAV
	var sample_recovered := sample_a.duplicate() as AudioStreamWAV
	bank.streams[missing] = null
	bank.streams[original_a] = sample_a
	bank.streams[original_b] = sample_b
	bank.streams[recovered] = sample_recovered

	# No recovery metadata: a missing first file must not poison availability
	# or be randomly selected. All installed takes still rotate.
	var ok: bool = bank.installed_recordings("partial") == [original_a,original_b]
	var previous: AudioStream = null
	var distinct := {}
	for i in 20:
		var selected: AudioStream = bank.pick("partial")
		ok = ok and selected in [sample_a,sample_b] and selected!=previous
		distinct[selected] = true
		previous = selected
	bank.play("partial")
	check.call(ok and distinct.size()==2 and bank.counts.get("partial",0)==21 and
		bank.flat.any(func(node): return node.stream in [sample_a,sample_b]),
		"partly installed original recordings rotate and reach a real player")

	# Exercise the real Score.able path against this isolated bank. Restore
	# the live pointer before yielding any frames.
	var held: SoundBank = game.score.bank
	game.score.bank = bank
	var original_wins: bool = game.score.able("partial") and game.score.able("priority")
	for i in 6:
		original_wins = original_wins and bank.pick("priority")==sample_a
	bank.streams[original_a] = null
	var fallback: bool = game.score.able("priority") and bank.installed_recordings("priority")==[recovered] and bank.pick("priority")==sample_recovered
	var absent: bool = not game.score.able("empty") and not game.score.able("unknown") and bank.installed_recordings("unknown").is_empty()
	absent = absent and bank.pick("empty")==null and bank.pick("unknown")==null
	bank.mute = true
	var muted: bool = not game.score.able("partial") and bank.pick("partial")==null and bank.counts.get("partial",0)==22
	bank.mute = false
	game.score.bank = held
	check.call(original_wins and fallback,"score accepts any real take; originals beat recovered recordings")
	check.call(absent and muted,"unknown, absent and muted partial recordings stay silent and counted")
	for voice in bank.flat:
		voice.stop()
		voice.stream = null
	bank.queue_free()
	await game.get_tree().process_frame


# The world pauses while First Watch speaks. The voice may duck only its
# existing Ambience parent, leaving all other buses and effects alone.
static func voice_ambience(game, check: Callable) -> void:
	const Prefs = preload("res://first_watch/ui/preferences.gd")
	const Voice = preload("res://first_watch/audio/voice.gd")
	var tree: SceneTree = game.get_tree()
	var ambience := AudioServer.get_bus_index("Ambience")
	var sfx := AudioServer.get_bus_index("SFX")
	if ambience<0 or sfx<0:
		check.call(false,"voice ambience existing buses are ready")
		return
	var speech: int = Prefs.options.speech
	var paused := tree.paused
	var sfx_muted := AudioServer.is_bus_mute(sfx)
	tree.paused = true
	Prefs.options.speech = 1
	AudioServer.set_bus_mute(sfx,false)
	var baseline := mix_state()
	var effects := ambience_effects(ambience)
	var voice := Voice.new()
	voice.process_mode = Node.PROCESS_MODE_ALWAYS
	game.add_child(voice)

	# A caption without an installed voice must not duck.
	var reading: float = voice.say(null,"__test_missing_voice__","Keep reading.")
	await tree.create_timer(.18,true,false,true).timeout
	var absent: bool = reading>0.0 and not voice.player.playing and voice.ambience_duck==null

	# Actual nonmusical silent fixture stream starts on the real player.
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 8000
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(64000)
	clip.data = data
	voice.player.stream = clip
	voice.player.play()
	await tree.create_timer(.25,true,false,true).timeout
	var ducked: bool = voice.player.playing and duck_is(voice,-6.0)
	var effect: AudioEffectAmplify = voice.ambience_duck
	ducked = ducked and ambience_effects(ambience).size()==effects.size()+1 and ambience_effects(ambience).has(effect)
	voice.park(true)
	await tree.create_timer(.45,true,false,true).timeout
	var parked: bool = voice.player.stream_paused and duck_is(voice,0.0)
	voice.park(false)
	await tree.create_timer(.25,true,false,true).timeout
	var resumed: bool = voice.player.playing and not voice.player.stream_paused and duck_is(voice,-6.0) and voice.ambience_duck==effect

	# The mixer must release for an inaudible voice and restore on resume.
	AudioServer.set_bus_mute(sfx,true)
	await tree.create_timer(.45,true,false,true).timeout
	var muted: bool = duck_is(voice,0.0)
	AudioServer.set_bus_mute(sfx,false)
	await tree.create_timer(.25,true,false,true).timeout
	muted = muted and voice.player.playing and duck_is(voice,-6.0)
	Prefs.options.speech = 0
	await tree.create_timer(.45,true,false,true).timeout
	var preferences: bool = not voice.player.playing and duck_is(voice,0.0)
	Prefs.options.speech = 1

	# An explicit stop (including a skipped line) must also release.
	voice.player.stream = clip
	voice.player.play()
	await tree.create_timer(.25,true,false,true).timeout
	var stopped: bool = duck_is(voice,-6.0)
	voice.stop()
	await tree.create_timer(.45,true,false,true).timeout
	stopped = stopped and not voice.player.playing and duck_is(voice,0.0)

	# A natural player.finished signal must release without another line.
	var one_second := clip.duplicate() as AudioStreamWAV
	data.resize(16000)
	one_second.data = data
	var finished := [false]
	voice.player.finished.connect(func(): finished[0] = true)
	voice.player.stream = one_second
	voice.player.play()
	await tree.create_timer(.25,true,false,true).timeout
	var ended: bool = voice.player.playing and duck_is(voice,-6.0)
	await tree.create_timer(1.4,true,false,true).timeout
	ended = ended and finished[0] and not voice.player.playing and duck_is(voice,0.0)

	# Free during an active duck: the effect must leave with the voice.
	voice.player.stream = clip
	voice.player.play()
	await tree.create_timer(.25,true,false,true).timeout
	var cleaned: bool = duck_is(voice,-6.0) and ambience_effects(ambience).size()==effects.size()+1 and mix_state()==baseline
	voice.queue_free()
	await tree.process_frame
	cleaned = cleaned and ambience_effects(ambience)==effects and mix_state()==baseline
	Prefs.options.speech = speech
	AudioServer.set_bus_mute(sfx,sfx_muted)
	tree.paused = paused
	check.call(absent and ducked and parked and resumed,"dialogue ambience duck follows actual speech while world is paused")
	check.call(muted and preferences and stopped and ended,"dialogue ambience releases for mute, preference, stop and actual finished signal")
	check.call(cleaned,"dialogue ambience removes only its own effect and preserves bus gains")


static func duck_is(voice, db: float) -> bool:
	return voice.ambience_duck!=null and absf(voice.ambience_duck.volume_db-db)<.05


static func ambience_effects(bus: int) -> Array:
	var result := []
	for i in AudioServer.get_bus_effect_count(bus):
		result.append(AudioServer.get_bus_effect(bus,i))
	return result


static func mix_state() -> Dictionary:
	var state := {}
	for name in ["Master","SFX","Music","Radio","Ambience","Air","Storm"]:
		var bus := AudioServer.get_bus_index(name)
		if bus>=0:
			state[name] = [AudioServer.get_bus_volume_db(bus),AudioServer.is_bus_mute(bus)]
	return state



# The real Score inherits PROCESS_MODE_ALWAYS so the player breathing child
# needs its own pause guard, unlike movement-driven footfall callbacks.
static func paused_breath(game, check: Callable) -> void:
	var tree: SceneTree = game.get_tree()
	var feet: FootSounds = game.score.feet_of
	var player: FPSController = game.player
	if game.car.driving or game.hp<=0:
		check.call(false,"paused breath fixture starts with a living player on foot")
		return
	var held_bank: SoundBank = feet.bank
	var held_breath: float = feet.breath
	var held_effort: float = player.effort
	var held_physics: bool = player.is_physics_processing()
	var held_pause: bool = tree.paused
	var held_left: bool = feet.left
	var held_under: String = feet.under
	var held_step: String = feet.get("last_step_cue") if "last_step_cue" in feet else ""

	# In-memory nonmusical silent streams let this test witness actual starts
	# without relying on an optional recording installation or touching its bus mix.
	var breath_path := "res://test-pause-breath.wav"
	var step_path := "res://test-pause-step.wav"
	var entries := {}
	for id in ["breath.hard","breath.slow"]:
		entries[id] = {"files":[breath_path],"gain":0,"bus":"SFX"}
	for id in YardSurfaces.FEET.values()+["step.dirt","gear.cloth","gear.rattle"]:
		entries[id] = {"files":[step_path],"gain":0,"bus":"SFX"}
	var bank := SoundBank.new({"sounds":entries})
	game.add_child(bank)
	bank.mute = false
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 8000
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(32000)
	clip.data = data
	var step_clip := clip.duplicate() as AudioStreamWAV
	bank.streams[breath_path] = clip
	bank.streams[step_path] = step_clip
	feet.bank = bank

	# Keep actual FootSounds scheduling active, but hold the input effort
	# fixture constant independently of the controller's normal deceleration.
	player.set_physics_process(false)
	player.effort = .8
	tree.paused = true
	feet.breath = .65
	await tree.create_timer(.22,true,false,true).timeout
	var frozen: bool = game.score.process_mode==Node.PROCESS_MODE_ALWAYS and feet.can_process() and is_equal_approx(feet.breath,.65) and breath_count(bank)==0
	tree.paused = false
	await tree.process_frame
	await tree.process_frame
	var continued: bool = feet.breath<.65 and feet.breath>0 and breath_count(bank)==0

	# A breath due on the next frame must stay due while paused, not play,
	# reset its cooldown, or fire a backlog when gameplay resumes.
	tree.paused = true
	feet.breath = 0.0
	await tree.create_timer(.22,true,false,true).timeout
	var due: bool = is_zero_approx(feet.breath) and breath_count(bank)==0
	tree.paused = false
	await tree.process_frame
	await tree.process_frame
	var once: bool = breath_count(bank)==1 and bank.counts.get("breath.hard",0)==1 and feet.breath>0
	once = once and bank.flat.any(func(node): return node.stream==clip and node.playing)
	await tree.process_frame
	await tree.process_frame
	once = once and breath_count(bank)==1 and feet.breath>0

	# Preserve both ordinary and zero-pace settle footfall signal handling.
	# This tests the real signal listener, not simulated sprint locomotion.
	var step_before := step_count(bank)
	player.footfall.emit(FPSController.WALK)
	player.footfall.emit(0.0)
	var steps: bool = step_count(bank)==step_before+2 and feet.left==held_left
	steps = steps and bank.flat.any(func(node): return node.stream==step_clip and node.playing)

	feet.bank = held_bank
	feet.breath = held_breath
	feet.left = held_left
	feet.under = held_under
	if "last_step_cue" in feet:
		feet.set("last_step_cue",held_step)
	player.effort = held_effort
	player.set_physics_process(held_physics)
	tree.paused = held_pause
	for node in bank.flat:
		node.stop()
	bank.queue_free()
	await tree.process_frame
	check.call(frozen and continued,"player breathing cooldown freezes and continues across real scene pause")
	check.call(due and once,"paused due breath resumes once on a real player without a backlog")
	check.call(steps,"ordinary and zero-pace settle signals still play footsteps")


static func breath_count(bank: SoundBank) -> int:
	return int(bank.counts.get("breath.hard",0))+int(bank.counts.get("breath.slow",0))


static func step_count(bank: SoundBank) -> int:
	var total := 0
	for id in bank.counts:
		if String(id).begins_with("step."):
			total += int(bank.counts[id])
	return total
