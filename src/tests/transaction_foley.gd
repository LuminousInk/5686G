extends SceneTree

# Native source fixture: real First Watch beta, CampLedger, Field, Watch and
# FieldPad. Calls transaction methods directly after signing the real default
# profile: this is not a walking route or listening-quality review.
# Run only with a new, isolated XDG_DATA_HOME, LONESTAR_FIRST_WATCH=1,
# LONESTAR_FRONT=1 and LONESTAR_TRANSACTION_FOLEY_FIXTURE=1.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Commission = preload("res://first_watch/play/commission.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("TRANSACTION_FOLEY_", "PASS " if ok else "FAIL ",label)
	if ok:
		passed += 1
	else:
		failed += 1


func sample() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 8000
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(32000)
	clip.data = data
	return clip


func count(bank: SoundBank, id: String) -> int:
	return int(bank.counts.get(id,0))


func heard(bank: SoundBank, clip: AudioStream, gain: float) -> bool:
	return bank.flat.any(func(node): return node.stream==clip and node.playing and absf(node.volume_db-(gain+Feel.live.sfx_gain))<.05)


func run() -> void:
	# Refuse to start on a user campaign directory. First Watch uses its own
	# fixed save slot, independent of ROUNDHOUSE_TEST_SAVE.
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if OS.get_environment("LONESTAR_TRANSACTION_FOLEY_FIXTURE")!="1" or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		check(false,"new isolated campaign directory required")
		quit(2)
		return
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		check(false,"actual First Watch beta scene loads")
		quit(2)
		return
	await scene_changed
	var beta = current_scene
	await process_frame
	if not is_instance_valid(beta.startup):
		check(false,"First Watch startup is available")
		quit(2)
		return
	beta.startup.pick("new")
	for i in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	var game = beta.game
	if not is_instance_valid(game) or not is_instance_valid(game.watch) or beta.menu.loading:
		check(false,"actual First Watch game launches")
		quit(2)
		return
	var watch = game.watch
	# This is a transaction fixture, not the medical/registration UI witness.
	# Sign using its actual stock authority; do not grant materials by hand.
	watch.set_process(false)
	watch.opening.phase = ""
	watch.voice.stop()
	if not Commission.sign_manifest(game,ConvoyState.DEFAULT.duplicate()):
		check(false,"real default manifest signs once")
		quit(2)
		return
	watch.bind_stock()
	watch.camp.sync(game.convoy,true)
	watch.back_out()
	game.player.camera.make_current()
	var ledger: CampLedger = watch.ledger
	var bank: SoundBank = game.score.bank
	check(ledger.count("fuel")==0 and ledger.count("rubber")==0 and ledger.count("metal_scrap")==8 and ledger.count("caps")==15 and ledger.count("circuitry")==0,"real signed stock starts at canonical resources")

	# The real game bank and its spatial pool route these in-memory silent
	# fixture clips. No actual recording installation is needed.
	var old_cues: int = Prefs.options.cues
	var old_vibration: int = Prefs.options.vibration
	Prefs.options.vibration = 0
	Prefs.options.cues = 1
	bank.mute = false
	var clips := {}
	for id in ["pickup","caps","work.hammer"]:
		var path: String = "res://test-transaction-"+String(id)+".wav"
		clips[id] = sample()
		bank.sounds[id] = {"files":[path],"gain":0,"bus":"SFX","reach":90,"spread":0}
		bank.streams[path] = clips[id]

	var before: Dictionary = game.bag.stock.duplicate()
	var before_record: Dictionary = game.convoy.snapshot()
	var hammer_before := count(bank,"work.hammer")
	watch.field.fix("truck")
	check(game.bag.stock==before and game.convoy.snapshot()==before_record and count(bank,"work.hammer")==hammer_before and watch.note.origin=="project" and not watch.note.actions.has("fix"),"unaffordable truck repair does not spend or play success")
	watch.back_out()

	game.convoy.tracked = "breaker"
	var pickup_before := count(bank,"pickup")
	beta.tick.stop()
	watch.field.take("breaker")
	var salvage: bool = ledger.count("circuitry")==3 and ledger.count("metal_scrap")==11 and game.convoy.found==["breaker"] and game.convoy.tracked=="" and "Randy's parts ready" in watch.overlay.report
	salvage = salvage and count(bank,"pickup")==pickup_before+1 and heard(bank,clips.pickup,-6.0) and not beta.tick.playing
	before = game.bag.stock.duplicate()
	watch.field.take("breaker")
	check(salvage and game.bag.stock==before and count(bank,"pickup")==pickup_before+1,"accepted breaker salvage plays one soft pickup and keeps T3 receipt/tracker; repeat is silent")

	var caps_before := count(bank,"caps")
	var pick_held := count(bank,"pickup")
	var quote: Dictionary = ledger.quote("fuel")
	watch.field._buy("fuel")
	var bought: bool = ledger.count("caps")==15+quote.caps and ledger.count("fuel")==quote.fuel and count(bank,"caps")==caps_before+1 and count(bank,"pickup")==pick_held
	bought = bought and heard(bank,clips.caps,-6.0)
	watch.field._buy("water")
	watch.field._buy("water")
	var refused_caps := count(bank,"caps")
	before = game.bag.stock.duplicate()
	before_record = game.convoy.snapshot()
	watch.field._buy("fuel")
	check(bought and ledger.count("caps")==2 and game.bag.stock==before and game.convoy.snapshot()==before_record and count(bank,"caps")==refused_caps and refused_caps==caps_before+3 and watch.note.body=="Not enough caps.","accepted trade plays caps once rather than pickup, insufficient funds play no success")
	watch.back_out()

	# A success still updates its genuine receipt when panel sounds are off.
	Prefs.options.cues = 0
	pick_held = count(bank,"pickup")
	beta.tick.stop()
	watch.field.take("tires")
	check(ledger.count("rubber")==4 and ledger.count("metal_scrap")==13 and count(bank,"pickup")==pick_held and not beta.tick.playing,"panel sounds Off preserves a genuine salvage success without a recorded or synthetic cue")

	Prefs.options.cues = 2
	watch.field.take("barrel")
	check(ledger.count("fuel")==11 and ledger.count("metal_scrap")==15 and count(bank,"pickup")==pick_held+1 and heard(bank,clips.pickup,0.0),"panel sounds Full plays accepted barrel pickup at full relative gain")

	# The worksite is the authored damaged truck. It will hide and the
	# physics truck takes over elsewhere; move fixture ear within reach.
	var old_site: Vector3 = watch.camp.aim_at("truck")
	var was_visible: bool = watch.camp.pool.rigs.truck.visible
	game.player.global_position = old_site+Vector3(1,-1,0)
	hammer_before = count(bank,"work.hammer")
	beta.tick.stop()
	watch.field.fix("truck")
	var new_site: Vector3 = watch.camp.aim_at("truck")
	var placed: bool = bank.placed.any(func(node): return node.stream==clips["work.hammer"] and node.playing and node.get_meta("id","")=="work.hammer" and node.global_position.is_equal_approx(old_site))
	var repaired: bool = was_visible and not watch.camp.pool.rigs.truck.visible and not new_site.is_equal_approx(old_site) and game.car.visible
	repaired = repaired and ledger.count("fuel")==5 and ledger.count("rubber")==1 and ledger.count("metal_scrap")==3 and game.convoy.fixed==["truck"] and count(bank,"work.hammer")==hammer_before+1 and placed and not beta.tick.playing
	before = game.bag.stock.duplicate()
	before_record = game.convoy.snapshot()
	watch.field.fix("truck")
	check(repaired and game.bag.stock==before and game.convoy.snapshot()==before_record and count(bank,"work.hammer")==hammer_before+1,"paid repair plays one spatial hammer at the pre-hide damaged station, not the new truck; repeat cannot spend or cue")
	watch.back_out()

	# Missing recorded variant retains the existing panel success fallback.
	Prefs.options.cues = 1
	bank.streams["res://test-transaction-pickup.wav"] = null
	pick_held = count(bank,"pickup")
	beta.tick.stop()
	watch.field.take("crate")
	check("crate" in game.convoy.found and ledger.count("metal_scrap")==11 and count(bank,"pickup")==pick_held and beta.tick.playing and absf(beta.tick.volume_db+13.0)<.05 and absf(beta.tick.pitch_scale-1.12)<.01,"accepted salvage with missing recording uses original soft affirmative startup cue")
	bank.streams["res://test-transaction-pickup.wav"] = clips.pickup

	# The ordinary FieldPad collection authority must respect First Watch
	# panel preferences too, and never replay a rejected collection.
	var ids: Array = game.pad.items.keys().filter(func(id): return not game.looted.has(id))
	if ids.is_empty():
		check(false,"FieldPad fixture has an ordinary uncollected item")
	else:
		var id: String = ids[0]
		game.player.position = game.pad.bodies[id].position+Vector3.UP*.4
		var pending: int = game.pad.junk.size()
		pick_held = count(bank,"pickup")
		var collect_ok: bool = game.pad.collect(id)
		check(collect_ok and game.pad.junk.size()==pending+1 and game.looted.has(id) and not game.pad.bodies[id].visible and count(bank,"pickup")==pick_held+1 and heard(bank,clips.pickup,-6.0) and not game.pad.collect(id) and count(bank,"pickup")==pick_held+1,"ordinary PAD collection plays one pickup only on accepted collection")
		if ids.size()>1:
			var other: String = ids[1]
			Prefs.options.cues = 0
			game.player.position = game.pad.bodies[other].position+Vector3.UP*.4
			pick_held = count(bank,"pickup")
			beta.tick.stop()
			check(game.pad.collect(other) and count(bank,"pickup")==pick_held and not beta.tick.playing,"ordinary PAD accepted collection obeys panel sounds Off")
		else:
			check(false,"FieldPad fixture has a second ordinary uncollected item")

	# Direct cue-selection fixture, not a medical scene performance or
	# recorded listening claim. Reuse existing registry IDs and distinct
	# in-memory clips. No new audio files or device requirements.
	var medical_recordings := {"cloth":"gear.cloth","breath":"breath.slow"}
	var medical_ok := true
	Prefs.options.cues = 1
	for kind: String in medical_recordings:
		var id: String = medical_recordings[kind]
		var path: String = "res://test-startup-"+id+".wav"
		var clip: AudioStreamWAV = sample()
		bank.sounds[id] = {"files":[path],"gain":-27,"bus":"SFX","reach":10,"spread":0}
		bank.streams[path] = clip
		var n := count(bank,id)
		beta.tick.stop()
		watch.cue(kind)
		medical_ok = medical_ok and count(bank,id)==n+1 and heard(bank,clip,-33.0) and not beta.tick.playing
		bank.streams[path] = null
		beta.tick.stop()
		watch.cue(kind)
		medical_ok = medical_ok and count(bank,id)==n+1 and beta.tick.playing and absf(beta.tick.volume_db+13.0)<.05 and absf(beta.tick.pitch_scale-1.0)<.01
		bank.streams[path] = clip
		Prefs.options.cues = 0
		beta.tick.stop()
		watch.cue(kind)
		medical_ok = medical_ok and count(bank,id)==n+1 and not beta.tick.playing
		Prefs.options.cues = 1
	check(medical_ok,"ward cloth/breath cues use installed originals once, preserve absent fallback and obey Off")

	# The accepted transaction already knows it succeeded before dispatch;
	# direct startup choices test the missing-recording fallback only.
	var affirmative := true
	for mode: int in [1,2]:
		Prefs.options.cues = mode
		for kind: String in ["salvage","trade","repair","build"]:
			beta.tick.stop()
			beta.startup.cue(kind)
			affirmative = affirmative and beta.tick.playing and absf(beta.tick.pitch_scale-1.12)<.01 and absf(beta.tick.volume_db-(-13.0 if mode==1 else -7.0))<.05
	Prefs.options.cues = 0
	beta.tick.stop()
	beta.startup.cue("repair")
	affirmative = affirmative and not beta.tick.playing
	check(affirmative,"transaction fallback keeps existing affirmative tick and exact Soft/Full/Off preference")
	Prefs.options.cues = 2
	var familiar := true
	for row: Array in [["click",1.0,-7.0],["step",1.3,-13.0],["close",.74,-7.0],["success",1.12,-7.0]]:
		beta.tick.stop()
		beta.startup.cue(row[0])
		familiar = familiar and beta.tick.playing and absf(beta.tick.pitch_scale-float(row[1]))<.01 and absf(beta.tick.volume_db-float(row[2]))<.05
	check(familiar,"existing menu/navigation startup clicks unchanged")
	beta.tick.stop()

	Prefs.options.cues = old_cues
	Prefs.options.vibration = old_vibration
	print("TRANSACTION_FOLEY_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
