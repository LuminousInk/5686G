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
	# Existing installed primary wins even where a recovery stream is available.
	var primary: String = bank.sounds["step.concrete"].files[0]
	var installed = AudioStreamWAV.new()
	installed.mix_rate=8000
	installed.format=AudioStreamWAV.FORMAT_8_BITS
	installed.data = PackedByteArray([0,1,2,3])
	bank.streams[primary] = installed
	var precedence: bool = bank.installed_recordings("step.concrete") == [primary] and bank.pick("step.concrete")==installed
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
