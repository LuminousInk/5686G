extends SceneTree

# Real signed First Watch plot/stock/Watch/SoundBank component fixture.
# Direct plot authority calls, not a walking route or recording audition.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Commission = preload("res://first_watch/play/commission.gd")
var beta
var game
var bank: SoundBank
var clips := {}
var signed := {}
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PLOT_FOLEY_", "PASS " if ok else "FAIL ",label)
	passed += int(ok)
	failed += int(not ok)


func sample() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 8000
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(32000)
	clip.data = data
	return clip


func count(id: String) -> int:
	return int(bank.counts.get(id,0))


func reset() -> void:
	game.plots.restore([])
	game.bag.stock = signed.duplicate(true)
	for voice in bank.flat:
		voice.stop()
		voice.stream = null
	for voice in bank.placed:
		voice.stop()
		voice.stream = null
	bank.began.clear()
	beta.tick.stop()


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if OS.get_environment("LONESTAR_PLOT_FOLEY_FIXTURE")!="1" or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		print("PLOT_FOLEY_HOLD requires fresh isolated campaign directory")
		quit(2)
		return
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	beta = current_scene
	await process_frame
	beta.startup.pick("new")
	for i in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not is_instance_valid(game) or not is_instance_valid(game.watch) or beta.menu.loading:
		quit(2)
		return
	var watch = game.watch
	watch.set_process(false)
	watch.opening.phase = ""
	watch.voice.stop()
	if not Commission.sign_manifest(game,ConvoyState.DEFAULT.duplicate()):
		quit(2)
		return
	watch.bind_stock()
	watch.camp.sync(game.convoy,true)
	watch.back_out()
	game.player.camera.make_current()
	game.score.set_process(false)
	bank = game.score.bank
	bank.mute = false
	var old_cues: int = Prefs.options.cues
	var old_vibration: int = Prefs.options.vibration
	Prefs.options.cues = 1
	Prefs.options.vibration = 0
	for id in ["pickup","work.hammer"]:
		var path: String = "res://test-plot-foley-"+id+".wav"
		clips[id] = sample()
		bank.sounds[id] = {"files":[path],"gain":0,"bus":"SFX","reach":90,"spread":0}
		bank.streams[path] = clips[id]
	var plots: Plots = game.plots
	signed = game.bag.stock.duplicate(true)
	check(game.convoy.active() and not plots.sites[0].clear and game.bag.count("metal_scrap")==8,"actual signed default stock and authored uncleared plot")
	var pickup := count("pickup")
	var hammer := count("work.hammer")
	beta.tick.stop()
	check(not plots.build(0,"salvage_yard") and game.bag.stock==signed and count("work.hammer")==hammer and not beta.tick.playing,"unprepared plot refuses building without sound or stock changes")

	var before_m: int = game.bag.count("metal_scrap")
	var before_w: int = game.bag.count("wood_scrap")
	check(plots.clear_site(0) and game.bag.count("metal_scrap")==before_m+12 and game.bag.count("wood_scrap")==before_w+15 and count("pickup")==pickup+1 and bank.flat.any(func(v): return v.playing and v.stream==clips.pickup and absf(v.volume_db-(Feel.live.sfx_gain-6))<.05) and not beta.tick.playing,"actual clear yields metal and wood once and starts Soft pickup")
	var held: Dictionary = game.bag.stock.duplicate(true)
	check(not plots.clear_site(0) and game.bag.stock==held and count("pickup")==pickup+1,"repeat clear neither pays nor plays")

	var site: Vector3 = plots.bodies[0].global_position
	game.player.global_position = site+Vector3(1,0,0)
	before_m = game.bag.count("metal_scrap")
	before_w = game.bag.count("wood_scrap")
	check(plots.build(0,"salvage_yard") and game.bag.count("metal_scrap")==before_m-10 and game.bag.count("wood_scrap")==before_w-10 and count("work.hammer")==hammer+1 and bank.placed.any(func(v): return v.playing and v.stream==clips["work.hammer"] and v.global_position.is_equal_approx(site) and absf(v.volume_db-(Feel.live.sfx_gain-6))<.05) and not beta.tick.playing,"actual paid build starts one spatial Soft hammer at pre-rebuild site")
	held = game.bag.stock.duplicate(true)
	check(not plots.build(0,"salvage_yard") and game.bag.stock==held and count("work.hammer")==hammer+1,"repeat build neither spends nor plays")
	pickup = count("pickup")
	hammer = count("work.hammer")
	reset()
	check(count("pickup")==pickup and count("work.hammer")==hammer and not beta.tick.playing,"restoring empty plot rows does not play completion cues")

	# Boundary fixture: deliberately fill the two resource stacks. Clearing
	# still succeeds exactly as before, but there's no recovered stock sound.
	for id in ["metal_scrap","wood_scrap"]:
		game.bag.stock[id] = game.bag.limit(id)
	held = game.bag.stock.duplicate(true)
	check(plots.clear_site(0) and game.bag.stock==held and count("pickup")==pickup and not beta.tick.playing,"zero-yield full-pack clear remains valid and makes no false pickup")
	reset()
	Prefs.options.cues = 0
	before_m = game.bag.count("metal_scrap")
	before_w = game.bag.count("wood_scrap")
	check(plots.clear_site(0) and plots.build(0,"salvage_yard") and game.bag.count("metal_scrap")==before_m+2 and game.bag.count("wood_scrap")==before_w+5 and count("pickup")==pickup and count("work.hammer")==hammer and not beta.tick.playing,"accepted clear and build still work with panel sounds Off")
	reset()
	Prefs.options.cues = 1
	bank.streams["res://test-plot-foley-pickup.wav"] = null
	bank.streams["res://test-plot-foley-work.hammer.wav"] = null
	var fallback: bool = plots.clear_site(0) and count("pickup")==pickup and beta.tick.playing and absf(beta.tick.pitch_scale-1.12)<.01
	beta.tick.stop()
	fallback = fallback and plots.build(0,"salvage_yard") and count("work.hammer")==hammer and beta.tick.playing and absf(beta.tick.pitch_scale-1.12)<.01
	check(fallback,"absent recordings retain one original affirmative fallback for each accepted transaction")
	Prefs.options.cues = old_cues
	Prefs.options.vibration = old_vibration
	beta.tick.stop()
	print("PLOT_FOLEY_RESULT passed=%d failed=%d" % [passed,failed])
	quit(int(failed>0))
