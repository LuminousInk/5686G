extends SceneTree

func _initialize() -> void:
	call_deferred("witness")

func witness() -> void:
	var bank = load("res://gameplay/sound_bank.gd").new()
	root.add_child(bank)
	bank.mute = false
	var count := 0
	var bad := 0
	for id in ["step.concrete","step.wood","step.metal","step.gravel","step.sand","step.plank","step.ballast","body.land","wind.yard","ambience.wind","ambience.night","pickup","caps","work.hammer","paper","ui.tick","ui.click","ui.confirm","ui.error"]:
		var available: Array = bank.installed_recordings(id)
		var prior := ""
		var expected := available.size()
		var distinct := {}
		var ok := expected>0
		for i in range(maxi(20,expected*10)):
			var selected: AudioStream = bank.pick(id)
			if selected == null:
				ok = false
				break
			var path := selected.resource_path
			if path not in available or selected.get_length()<=0.0 or (expected>1 and prior==path):
				ok = false
			prior = path
			distinct[path] = true
		bank.play(id)
		ok = ok and bank.flat.any(func(node):return node.stream is AudioStream and node.stream.resource_path in available)
		print("SLOT ",id," ", "PASS" if ok else "HOLD"," loaded=",expected," distinct=",distinct.size())
		count += int(ok)
		bad += int(not ok)
	# A separate explicit-book bank isolates precedence from any extra original
	# files in this installation: two primary choices, one recovery candidate.
	var normal_a := "res://test-original-a.wav"
	var normal_b := "res://test-original-b.wav"
	var recovered := "res://test-recovered.wav"
	var probe := SoundBank.new({"sounds":{"test":{"files":[normal_a,normal_b],"recovered_files":[recovered],"gain":0,"bus":"SFX"}}})
	probe.mute = false
	var installed := AudioStreamWAV.new()
	installed.mix_rate = 8000
	installed.format = AudioStreamWAV.FORMAT_8_BITS
	installed.data = PackedByteArray([0,1,2,3])
	var second = installed.duplicate() as AudioStreamWAV
	var recovery = installed.duplicate() as AudioStreamWAV
	probe.streams[normal_a] = installed
	probe.streams[normal_b] = second
	probe.streams[recovered] = recovery
	var precedence: bool = probe.installed_recordings("test") == [normal_a,normal_b]
	var chosen := {}
	for i in 8:
		var selected := probe.pick("test")
		precedence = precedence and selected in [installed,second]
		chosen[selected] = true
	precedence = precedence and chosen.size()==2
	# If original files cannot load, fall back to the installed recovery.
	probe.streams[normal_a] = null
	probe.streams[normal_b] = null
	precedence = precedence and probe.installed_recordings("test")==[recovered] and probe.pick("test")==recovery
	probe.free()
	print("ORIGINAL_PRIORITY ",precedence)
	bad+=int(not precedence)
	for id in ["ambience.wind","ambience.night"]:
		bank.ambience(id,.05)
		await process_frame
		var bed = bank.get_node_or_null("Bed")
		var looped: bool = bed != null and bed.stream != null and bed.stream.get_length()>0.0 and bed.stream.loop and bed.get_meta("id")==id
		print("AMBIENCE_LOOP ",id," ",looped)
		bad+=int(not looped)
		await create_timer(.1).timeout
	for node in bank.placed + bank.flat + bank.decks:
		node.stop()
	for node in bank.get_children():
		if node is AudioStreamPlayer:
			node.stop()
			node.stream = null
		elif node is AudioStreamPlayer3D:
			node.stop()
			node.stream = null
	bank.queue_free()
	bank = null
	await create_timer(.4).timeout
	await process_frame
	print("RESULT ",count," slots passed, ",bad," failures")
	quit(0 if bad==0 else 1)
