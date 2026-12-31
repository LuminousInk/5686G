extends SceneTree

# Isolated native source/dispatch fixture, not a walking route or an audition.
# Requires the five approved actual imported CC0 WAVs, original owner bank,
# and the accepted First Watch semantic startup change (#129).
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Bridge = preload("res://gameplay/owner_recorded_audio.gd")
const Commission = preload("res://first_watch/play/commission.gd")
const SLOTS = {
	"gear.cloth": [
		["res://archive/feel/cc0_untamedpixels/cloth_48kHz_16bit_0.41s_01_s35.wav","e8fa59bbf759409e1e4afca45d648d918b73a9fecaa10ac546bb83bf57d3f1e9",.414271],
		["res://archive/feel/cc0_untamedpixels/cloth_48kHz_16bit_1.55s_01_s26.wav","d366c38268e036672a4eccbf8bfbc35c8eb9cd1ee9ebdee95f0d89e0bebfc159",1.553708]
	],
	"impact.flesh": [
		["res://archive/audio/sfx/cc0_untamedpixels/impact_meat_48kHz_16bit_0.5s_01_s44.wav","9353d3af914686be2dde90f52ae860ef9f4c1345edc29c0fe44ba7ac84cbf45f",.5]
	],
	"step.dirt": [
		["res://archive/feel/cc0_untamedpixels/soil_single_trim_01_from_s32.wav","235408c6e6686afb8cf09ab23bc41d9ca4633b6cf6abfaed33bd98958fdedd00",.36],
		["res://archive/feel/cc0_untamedpixels/soil_single_trim_02_from_s32.wav","45c175b5e1e5d5a19ea56aab5ebcfa91fd1d9fe094280e14aa2ca8b7115c5c73",.492104]
	]
}
const GAINS = {"gear.cloth":-27.0,"impact.flesh":-6.0,"step.dirt":-19.0}
var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("CC0_FOLEY_", "PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)

func count(bank: SoundBank, id: String) -> int:
	return int(bank.counts.get(id,0))

func matched(voices: Array, paths: Array) -> Array:
	return voices.filter(func(v): return v.playing and v.stream is AudioStream and v.stream.resource_path in paths)

func stop_voices(bank: SoundBank) -> void:
	for voice in bank.flat + bank.placed:
		voice.stop()
		voice.stream = null

func raw_paths(id: String) -> Array:
	return SLOTS[id].map(func(row): return row[0])

func run() -> void:
	var expected_root := OS.get_environment("LONESTAR_CC0_FOLEY_USER_ROOT").replace("\\","/").trim_suffix("/")
	var actual_root := ProjectSettings.globalize_path("user://").replace("\\","/").trim_suffix("/")
	if OS.get_environment("LONESTAR_CC0_FOLEY_FIXTURE")!="1" or expected_root.is_empty() or actual_root!=expected_root or FileAccess.file_exists(ConvoyState.SLOT):
		check(false,"explicit new isolated campaign directory required")
		quit(2)
		return
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		check(false,"native First Watch scene loads")
		quit(2)
		return
	await scene_changed
	var beta = current_scene
	await process_frame
	if not is_instance_valid(beta.startup):
		check(false,"native startup available")
		quit(2)
		return
	beta.startup.pick("new")
	for i in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	var game = beta.game
	if not is_instance_valid(game) or not is_instance_valid(game.watch) or beta.menu.loading:
		check(false,"native game launches")
		quit(2)
		return
	var watch = game.watch
	watch.set_process(false)
	watch.opening.phase = ""
	watch.voice.stop()
	if not Commission.sign_manifest(game,ConvoyState.DEFAULT.duplicate()):
		check(false,"real default manifest in isolated fixture")
		quit(2)
		return
	watch.bind_stock()
	watch.camp.sync(game.convoy,true)
	watch.back_out()
	game.player.camera.make_current()
	var score = game.score
	var bank: SoundBank = score.bank
	# No background requests while exercising exact existing dispatch methods.
	# Signal connections remain live; actual ordinary movement/scene is later.
	score.set_process(false)
	score.set_physics_process(false)
	score.feet_of.set_process(false)
	bank.mute = false
	var original_cues: int = Prefs.options.cues
	var original_vibration: int = Prefs.options.vibration
	Prefs.options.vibration = 0

	# Real mounted old owner package must retain all 19 exact admitted slots.
	var old_pack_sha: String = FileAccess.get_sha256(Bridge.PACK)
	var old_manifest_sha: String = FileAccess.get_sha256(Bridge.MANIFEST)
	var old_slots: Dictionary = Bridge.read()
	var old_bank_ok: bool = old_slots.size()==19 and Bridge.ALLOWED.size()==19 and not old_pack_sha.is_empty() and not old_manifest_sha.is_empty()
	for id: String in Bridge.ALLOWED:
		old_bank_ok = old_bank_ok and old_slots.has(id) and bank.sounds.has(id)
		if old_slots.has(id) and bank.sounds.has(id):
			old_bank_ok = old_bank_ok and bank.sounds[id].get("recovered_files",[])==old_slots[id].paths and bank.sounds[id].get("recovered_credit","")==old_slots[id].credit and not bank.installed_recordings(id).is_empty()
	check(old_bank_ok,"existing verified 19-slot bank untouched and available")
	var prior_cache := {}
	var valid := true
	var precedence := true
	var rotation := true
	for id: String in SLOTS:
		var entry: Dictionary = bank.sounds.get(id,{})
		var paths := raw_paths(id)
		valid = valid and entry.get("recovered_files",[])==paths and not str(entry.get("recovered_credit","")).is_empty() and float(entry.get("gain",1000))==GAINS[id] and entry.get("bus","")=="SFX"
		for row: Array in SLOTS[id]:
			var path: String = row[0]
			var clip: AudioStream = bank.fetch(path)
			valid = valid and FileAccess.file_exists(path) and FileAccess.get_sha256(path)==row[1] and clip is AudioStreamWAV and absf(clip.get_length()-float(row[2]))<.01
			if clip is AudioStreamWAV:
				valid = valid and clip.mix_rate==48000 and clip.stereo
		var originals: Array = entry.get("files",[])
		var available_original : Array = []
		for path: String in originals:
			var clip: AudioStream = bank.fetch(path)
			prior_cache[path] = clip
			if clip:
				available_original.append(path)
		if originals.is_empty():
			precedence = false
		else:
			# If actual originals aren't installed, isolate a synthetic *silent*
			# resource for selection only. No playback/event or listening claim.
			var placeholder := AudioStreamWAV.new()
			placeholder.mix_rate = 8000
			placeholder.format = AudioStreamWAV.FORMAT_16_BITS
			placeholder.data = PackedByteArray([0,0,0,0])
			if available_original.is_empty():
				bank.streams[originals[0]] = placeholder
				precedence = precedence and bank.installed_recordings(id)==[originals[0]] and bank.pick(id)==placeholder
			else:
				precedence = precedence and bank.installed_recordings(id)==available_original
				for i in 5:
					var selected := bank.pick(id)
					precedence = precedence and selected!=null and selected.resource_path in available_original
		# Model absent original cache without deleting any disk file. Actual
		# recovered streams remain the exact imported WAVs, not stand-ins.
		for path: String in originals:
			bank.streams[path] = null
		rotation = rotation and bank.installed_recordings(id)==paths
		var last := ""
		var seen := {}
		for i in 8:
			var selected := bank.pick(id)
			if selected==null:
				rotation = false
				break
			var path := selected.resource_path
			rotation = rotation and path in paths and (paths.size()==1 or last!=path)
			seen[path] = true
			last = path
		rotation = rotation and seen.size()==paths.size()
	check(valid,"five exact imported CC0 WAVs and unchanged slot gains/bus")
	check(precedence,"original installed streams always win over recovered")
	check(rotation,"actual recovery streams rotate only among available variants")
	if not valid:
		quit(2)
		return

	# Actual Watch -> Startup event dispatch, no fake cue generation.
	Prefs.options.cues = 1
	stop_voices(bank)
	beta.tick.stop()
	var paths := raw_paths("gear.cloth")
	var n := count(bank,"gear.cloth")
	watch.cue("cloth")
	var heard := matched(bank.flat,paths)
	check(count(bank,"gear.cloth")==n+1 and heard.size()==1 and absf(heard[0].volume_db-(-33.0+Feel.live.sfx_gain))<.05 and not beta.tick.playing,"ordinary cloth handler Soft starts one actual imported WAV")
	Prefs.options.cues = 0
	stop_voices(bank)
	beta.tick.stop()
	n = count(bank,"gear.cloth")
	watch.cue("cloth")
	check(count(bank,"gear.cloth")==n and matched(bank.flat,paths).is_empty() and not beta.tick.playing,"panel Sounds Off prevents cloth recorded and fallback cue")
	Prefs.options.cues = 2
	stop_voices(bank)
	watch.cue("cloth")
	heard = matched(bank.flat,paths)
	check(count(bank,"gear.cloth")==n+1 and heard.size()==1 and absf(heard[0].volume_db-(-27.0+Feel.live.sfx_gain))<.05,"ordinary cloth handler Full retains existing gain")
	var cloth_cache := {}
	for path: String in paths:
		cloth_cache[path] = bank.fetch(path)
		bank.streams[path] = null
	stop_voices(bank)
	beta.tick.stop()
	n = count(bank,"gear.cloth")
	watch.cue("cloth")
	check(count(bank,"gear.cloth")==n and beta.tick.playing and absf(beta.tick.pitch_scale-1.0)<.01 and absf(beta.tick.volume_db+7.0)<.05,"missing cloth variants retain existing Full startup click fallback")
	for path in cloth_cache:
		bank.streams[path] = cloth_cache[path]
	beta.tick.stop()

	# Actual controller footfall signal; locate actual dirt within existing
	# local terrain, never spoof surface metadata. Test fixture positions
	# the player once; later ordinary walking witness is separate.
	var origin: Vector3 = game.player.global_position
	var dirt_found := false
	for dx in range(-24,25,4):
		if dirt_found:
			break
		for dz in range(-24,25,4):
			var pos := origin+Vector3(dx,0,dz)
			var hit: Dictionary = game.ray(pos+Vector3.UP*4,pos+Vector3.DOWN*8,[game.player.get_rid()])
			if hit.is_empty():
				continue
			var at: Vector3 = hit.get("position",pos)
			if YardSurfaces.ground(hit.get("collider"),at,hit.get("normal",Vector3.UP))=="dirt":
				game.player.global_position = at+Vector3.UP*.08
				if score.feet_of.ground()=="dirt":
					dirt_found = true
					break
	check(dirt_found,"actual local terrain ray identifies dirt")
	if dirt_found:
		paths = raw_paths("step.dirt")
		var dirt_count := count(bank,"step.dirt")
		var prev := ""
		var good := true
		for i in 2:
			stop_voices(bank)
			game.player.footfall.emit(FPSController.WALK)
			heard = matched(bank.flat,paths)
			good = good and count(bank,"step.dirt")==dirt_count+i+1 and heard.size()==1
			if heard.size()==1:
				good = good and heard[0].stream.resource_path!=prev
				prev = heard[0].stream.resource_path
		check(good,"two real footfall signal dispatches each start one alternate dirt trim")
		stop_voices(bank)
		bank.mute = true
		game.player.footfall.emit(FPSController.WALK)
		check(matched(bank.flat,paths).is_empty(),"bank mute prevents footfall stream despite signal")
		bank.mute = false
		var dirt_cache := {}
		for path: String in paths:
			dirt_cache[path] = bank.fetch(path)
			bank.streams[path] = null
		stop_voices(bank)
		var before_dirt := count(bank,"step.dirt")
		var before_sand := count(bank,"step.sand")
		game.player.footfall.emit(FPSController.WALK)
		var absent := bank.installed_recordings("step.dirt").is_empty() and matched(bank.flat,paths).is_empty()
		# Exact source profile determines whether previously reviewed dusty
		# sand fallback is included. Never count sand as a dirt recording.
		var dust_mode := OS.get_environment("LONESTAR_CC0_FOLEY_DUST_FALLBACK")
		if dust_mode=="1":
			absent = absent and count(bank,"step.sand")==before_sand+1 and count(bank,"step.dirt")==before_dirt
		elif dust_mode=="0":
			absent = absent and count(bank,"step.dirt")==before_dirt+1 and count(bank,"step.sand")==before_sand
		else:
			absent = false
		check(absent,"absent dirt trims preserve explicitly pinned current source fallback")
		for path in dirt_cache:
			bank.streams[path] = dirt_cache[path]
	else:
		check(false,"native actual dirt step dispatch unavailable")
		check(false,"native footfall mute dispatch unavailable")
		check(false,"native absent dirt fallback dispatch unavailable")

	# Existing material feedback entry point, no shot/target/health mutation.
	# Real imported stream in actual spatial pool; no invented combat event.
	stop_voices(bank)
	paths = raw_paths("impact.flesh")
	n = count(bank,"impact.flesh")
	bank.began.erase("impact.flesh")
	var point: Vector3 = game.player.global_position+Vector3.UP
	var accepted: bool = score.touch("blood",point,0.0)
	heard = matched(bank.placed,paths)
	check(accepted and count(bank,"impact.flesh")==n+1 and heard.size()==1 and heard[0].global_position.is_equal_approx(point),"existing material feedback dispatch starts one exact spatial impact")
	var impact_cache: AudioStream = bank.fetch(paths[0])
	bank.streams[paths[0]] = null
	stop_voices(bank)
	n = count(bank,"impact.flesh")
	check(not score.touch("blood",point,0.0) and not score.answer("combat.hit_confirm",point,1.0) and count(bank,"impact.flesh")==n and matched(bank.placed,paths).is_empty(),"missing impact leaves existing caller fallback and hit confirmation unchanged")
	bank.streams[paths[0]] = impact_cache

	# Actual existing master Off toggles the final bus, not the cue counters.
	var was_mute := AudioServer.is_bus_mute(0)
	if was_mute:
		beta.toggle_sound()
	beta.toggle_sound()
	check(AudioServer.is_bus_mute(0),"actual master sound toggle mutes final output")
	beta.toggle_sound()
	if was_mute:
		beta.toggle_sound()

	for path in prior_cache:
		bank.streams[path] = prior_cache[path]
	stop_voices(bank)
	Prefs.options.cues = original_cues
	Prefs.options.vibration = original_vibration
	check(FileAccess.get_sha256(Bridge.PACK)==old_pack_sha and FileAccess.get_sha256(Bridge.MANIFEST)==old_manifest_sha,"existing trusted owner pack and manifest byte identity unchanged")
	print("CC0_FOLEY_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
