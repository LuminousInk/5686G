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
