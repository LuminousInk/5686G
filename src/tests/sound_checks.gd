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
