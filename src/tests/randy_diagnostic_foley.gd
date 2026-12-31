extends SceneTree

# Focused native source fixture: real signed First Watch game and authored Randy.
# Direct setup edges and fixture camera placement are intentional, not ordinary
# gameplay, hardware listening or recorded audio. Run only in isolated data home.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Commission = preload("res://first_watch/play/commission.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("RANDY_DIAGNOSTIC_FOLEY_", "PASS " if ok else "FAIL ",label)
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
	if OS.get_environment("LONESTAR_RANDY_DIAGNOSTIC_FOLEY_FIXTURE")!="1" or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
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
	# This is a focused fixture, not the medical/registration UI witness.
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
	var old_cues: int = Prefs.options.cues
	var old_vibration: int = Prefs.options.vibration
	Prefs.options.vibration = 0
	Prefs.options.cues = 1
	bank.mute = false
	var path := "res://test-randy-diagnostic-confirm.wav"
	var clip := sample()
	# A known in-memory silent clip tests actual player state, not sound quality.
	bank.sounds["ui.confirm"] = {"files":[path],"gain":-11,"bus":"SFX","spread":0}
	bank.streams[path] = clip

	# Use only the genuine ledger and quest transition APIs for fixture setup.
	# No claim that a raid was played: t_followed is an explicit test edge.
	var setup_ok: bool = ledger.listen("lyle") and ledger.choose("lyle")
	watch.field.dawn()
	setup_ok = setup_ok and game.convoy.day==2 and game.story.apply("t_followed")
	setup_ok = setup_ok and game.story.apply("pilot_accept") and game.story.at("act1_pilot_light","inspect")
	check(setup_ok and not game.story.engine_diagnostic_ready(),"real signed day two and pilot inspection fixture, Randy still offline")
	if not setup_ok:
		quit(2)
		return

	# Use the authored Boneyard collider, never an invented Randy node or fake aim.
	var sector = game.corridor.sectors.loaded.get("boneyard")
	var randy = sector.get_node_or_null("mr_handy_randy_00") if is_instance_valid(sector) else null
	if not is_instance_valid(randy) or randy.get_meta("asset_tag","")!="npc.mr_handy_randy" or randy.get_meta("instance_id","")!="boneyard_mr_handy_randy_00":
		check(false,"actual authored Randy body exists")
		quit(2)
		return
	var shapes: Array = randy.find_children("*","CollisionShape3D",true,false)
	if shapes.is_empty() or shapes[0].disabled or shapes[0].shape==null:
		check(false,"authored Randy collision enabled")
		quit(2)
		return

	# Fixture-only placement and camera orientation, with real physics ray.
	# Try different sides of the measured collider; fail if no real hit.
	var target: Vector3 = shapes[0].global_position
	var aimed := false
	for i in 8:
		var angle := TAU*float(i)/8.0
		game.player.global_position = Vector3(target.x+1.8*cos(angle),.05,target.z+1.8*sin(angle))
		game.player.velocity = Vector3.ZERO
		await physics_frame
		var delta: Vector3 = target-game.player.camera.global_position
		game.player.rotation.y = atan2(-delta.x,-delta.z)
		game.player.camera.rotation.x = atan2(delta.y,Vector2(delta.x,delta.z).length())
		await physics_frame
		if game.aim(3.5)==randy:
			aimed = true
			break
	check(aimed,"actual authored Randy ray before repair")
	if not aimed:
		quit(2)
		return

	# Negative checks: offline, engine redirect and wrong/null hit.
	var before := count(bank,"ui.confirm")
	var stock: Dictionary = game.bag.stock.duplicate()
	var order: Array = game.story.order.duplicate()
	beta.tick.stop()
	check(game.aim(3.5)==randy and not game.ticket.randy_diagnostic(null) and not game.ticket.randy_diagnostic(randy) and game.ticket.engine_redirect() and game.story.order==order and game.bag.stock==stock and count(bank,"ui.confirm")==before and not beta.tick.playing,"offline or wrong target and engine redirect are silent and unchanged")

	# Real accepted signed repair pays once through the existing camp ledger.
	var before_breaker: int = ledger.count("circuitry")
	watch.field.take("breaker")
	var circuit: int = ledger.count("circuitry")
	watch.field.fix("randy")
	watch.back_out()
	var after_repair: int = ledger.count("circuitry")
	print("RANDY_DIAGNOSTIC_REPAIR_STOCK before_breaker=",before_breaker," before_repair=",circuit," after_repair=",after_repair," confirm_before=",before," confirm_after=",count(bank,"ui.confirm"))
	check(before_breaker==5 and circuit==before_breaker+3 and after_repair==circuit-3 and after_repair==5 and "randy" in game.convoy.fixed and game.story.engine_diagnostic_ready() and game.story.at("act1_pilot_light","inspect") and count(bank,"ui.confirm")==before,"real paid repair does not emit the report confirmation")
	if not game.story.engine_diagnostic_ready():
		quit(2)
		return

	# The authored actor must still be the actual ray hit after repair.
	check(game.aim(3.5)==randy and game.reach.diagnostic_hint()=="Ask Randy to inspect No. 6","repaired actual Randy offers its guarded diagnostic")
	stock = game.bag.stock.duplicate()
	order = game.story.order.duplicate()
	game.modal = "fixture modal"
	beta.tick.stop()
	check(not game.reach.diagnostic_action() and game.story.order==order and game.bag.stock==stock and count(bank,"ui.confirm")==before and not beta.tick.playing,"blocked modal cannot advance or cue")
	game.modal = ""
	beta.tick.stop()
	var accepted: bool = game.reach.diagnostic_action()
	check(accepted and game.story.has("randy_diagnosed") and game.story.at("act1_pilot_light","report") and game.story.order.count("pilot_tag_found")==1 and game.bag.stock==stock and count(bank,"ui.confirm")==before+1 and heard(bank,clip,-17.0) and not beta.tick.playing,"actual guarded signed Randy diagnostic gives one soft recorded confirmation, no cost")
	beta.tick.stop()
	check(not game.ticket.randy_diagnostic(randy) and not game.reach.diagnostic_action() and game.story.order.count("pilot_tag_found")==1 and game.bag.stock==stock and count(bank,"ui.confirm")==before+1 and not beta.tick.playing,"repeat report cannot advance or re-cue")

	# Direct dispatcher checks isolate preference/fallback behavior without
	# resetting the real story or replaying the report.
	Prefs.options.cues = 2
	beta.tick.stop()
	watch.cue("diagnostic")
	check(count(bank,"ui.confirm")==before+2 and heard(bank,clip,-11.0) and not beta.tick.playing,"Full preserves original relative gain")
	Prefs.options.cues = 0
	beta.tick.stop()
	watch.cue("diagnostic")
	check(count(bank,"ui.confirm")==before+2 and not beta.tick.playing,"Off suppresses recorded and fallback confirmation")
	bank.streams[path] = null
	Prefs.options.cues = 1
	beta.tick.stop()
	watch.cue("diagnostic")
	check(count(bank,"ui.confirm")==before+2 and beta.tick.playing and absf(beta.tick.volume_db+13.0)<.05 and absf(beta.tick.pitch_scale-1.12)<.01,"missing original uses existing Soft success fallback")
	Prefs.options.cues = 0
	beta.tick.stop()
	watch.cue("diagnostic")
	check(count(bank,"ui.confirm")==before+2 and not beta.tick.playing,"missing original also obeys Off")
	bank.streams[path] = clip
	# The final Master bus must remain muted independently of panel cue choice.
	var was_mute := AudioServer.is_bus_mute(0)
	if was_mute:
		beta.toggle_sound()
	beta.toggle_sound()
	Prefs.options.cues = 2
	watch.cue("diagnostic")
	check(AudioServer.is_bus_mute(0) and count(bank,"ui.confirm")==before+3,"existing Master Off mutes final output even when a cue starts")
	beta.toggle_sound()
	if was_mute:
		beta.toggle_sound()
	beta.tick.stop()
	Prefs.options.cues = old_cues
	Prefs.options.vibration = old_vibration
	print("RANDY_DIAGNOSTIC_FOLEY_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)
