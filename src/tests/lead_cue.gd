extends SceneTree

# Actual First Watch conversation acceptance and cue dispatch, driven by
# direct existing conversation methods in an isolated campaign. No owner
# recordings, walking route, or listening-quality claim.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Commission = preload("res://first_watch/play/commission.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("LEAD_CUE_", "PASS " if ok else "FAIL ",label)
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
	if OS.get_environment("LONESTAR_LEAD_CUE_FIXTURE")!="1" or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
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
	# This is a conversation fixture, not the medical/registration UI witness.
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


	var old_cues: int = Prefs.options.cues
	var old_vibration: int = Prefs.options.vibration
	Prefs.options.vibration = 0
	Prefs.options.cues = 1
	bank.mute = false
	var clips := {}
	for id: String in ["ui.tick","ui.confirm"]:
		var path: String = "res://test-lead-"+id+".wav"
		clips[id] = sample()
		bank.sounds[id] = {"files":[path],"gain":0,"bus":"SFX","reach":10,"spread":0}
		bank.streams[path] = clips[id]

	var stock: Dictionary = game.bag.stock.duplicate(true)
	var tick_before := count(bank,"ui.tick")
	var confirm_before := count(bank,"ui.confirm")
	beta.tick.stop()
	watch.chat.open(watch,"vance")
	check(count(bank,"ui.tick")==tick_before and count(bank,"ui.confirm")==confirm_before and not beta.tick.playing,"first memory is not discovery")
	watch.chat.advance("advance")
	check("vance" in game.convoy.heard and game.story.has("met_vance") and count(bank,"ui.tick")==tick_before+1 and heard(bank,clips["ui.tick"],-6.0) and count(bank,"ui.confirm")==confirm_before and not beta.tick.playing,"accepted first discovery starts one soft trusted tick")
	var snapshot: Dictionary = game.convoy.snapshot()
	watch.chat.advance("bye")
	watch.chat.open(watch,"vance")
	watch.chat.advance("again")
	check(game.convoy.snapshot()==snapshot and count(bank,"ui.tick")==tick_before+1 and count(bank,"ui.confirm")==confirm_before and not beta.tick.playing,"repeat pitch is silent and does not mutate convoy")
	watch.chat.advance("plan")
	check(game.convoy.route=="vance" and game.convoy.tracked=="fire" and count(bank,"ui.confirm")==confirm_before+1 and heard(bank,clips["ui.confirm"],-6.0) and count(bank,"ui.tick")==tick_before+1 and not beta.tick.playing,"accepted first plan starts one soft trusted confirmation")
	watch.chat.advance("bye")
	snapshot = game.convoy.snapshot()
	watch.chat.open(watch,"vance")
	watch.chat.advance("plan")
	check(game.convoy.snapshot()==snapshot and count(bank,"ui.confirm")==confirm_before+1 and count(bank,"ui.tick")==tick_before+1 and not beta.tick.playing,"same route opens fire review without repeat confirmation")
	watch.back_out()

	Prefs.options.cues = 2
	watch.chat.open(watch,"lyle")
	watch.chat.advance("advance")
	check("lyle" in game.convoy.heard and count(bank,"ui.tick")==tick_before+2 and heard(bank,clips["ui.tick"],0.0) and not beta.tick.playing,"second accepted discovery uses Full gain")
	watch.chat.advance("plan")
	check(game.convoy.route=="lyle" and count(bank,"ui.confirm")==confirm_before+2 and heard(bank,clips["ui.confirm"],0.0) and not beta.tick.playing,"accepted plan replacement uses Full gain")
	watch.chat.advance("bye")

	Prefs.options.cues = 0
	watch.chat.open(watch,"nettie")
	watch.chat.advance("advance")
	watch.chat.advance("plan")
	check("nettie" in game.convoy.heard and game.convoy.route=="nettie" and count(bank,"ui.tick")==tick_before+2 and count(bank,"ui.confirm")==confirm_before+2 and not beta.tick.playing,"Off changes genuine discovery and plan without either cue")
	watch.chat.advance("bye")

	Prefs.options.cues = 1
	bank.streams["res://test-lead-ui.tick.wav"] = null
	bank.streams["res://test-lead-ui.confirm.wav"] = null
	beta.tick.stop()
	watch.chat.open(watch,"pilar")
	watch.chat.advance("advance")
	check("pilar" in game.convoy.heard and count(bank,"ui.tick")==tick_before+2 and beta.tick.playing and absf(beta.tick.volume_db+13.0)<.05 and absf(beta.tick.pitch_scale-1.0)<.01,"missing discovery recording keeps original soft startup fallback")
	beta.tick.stop()
	watch.chat.advance("plan")
	check(game.convoy.route=="pilar" and count(bank,"ui.confirm")==confirm_before+2 and beta.tick.playing and absf(beta.tick.volume_db+13.0)<.05 and absf(beta.tick.pitch_scale-1.0)<.01,"missing plan recording keeps original soft startup fallback")
	beta.tick.stop()
	watch.chat.advance("bye")
	check(game.bag.stock==stock and not beta.tick.playing and count(bank,"ui.tick")==tick_before+2 and count(bank,"ui.confirm")==confirm_before+2,"accepted discoveries and route replacements preserve stock; leave plays no cue")
	Prefs.options.cues = old_cues
	Prefs.options.vibration = old_vibration
	print("LEAD_CUE_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
