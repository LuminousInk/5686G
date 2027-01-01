extends "res://tests/audio_route_playback.gd"
const ConvoyIntro = preload("res://first_watch/play/convoy_intro.gd")

# Public state-only witness: ordinary treatment, existing host wind, no movie,
# private recordings, optional soundtrack, injected streams or waveform claim.
# Reuses only the public parent input/check helpers, not its dispatch probes.

func wait_wall(ms: int) -> void:
	var until := Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<until:
		await process_frame


func settings_snapshot() -> Dictionary:
	var buses := {}
	for i in AudioServer.bus_count:
		buses[String(AudioServer.get_bus_name(i))]=[AudioServer.get_bus_send(i),AudioServer.get_bus_volume_db(i),AudioServer.is_bus_mute(i),AudioServer.get_bus_effect_count(i)]
	return {"buses":buses,"book":GameSettings.book.duplicate(true)}


func same_voice(wind: AudioStreamPlayer, stream: AudioStream, playback: AudioStreamPlayback) -> bool:
	return is_instance_valid(wind) and stream!=null and wind.stream==stream and playback!=null and wind.has_stream_playback() and wind.get_stream_playback()==playback


func finish() -> void:
	print("PUBLIC_CONVOY_AUDIO_GATE_RESULT passed=",passed," failed=",failed)
	quit(0 if failed==0 else 2)


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	var isolated := not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/")
	if not check(isolated and DisplayServer.get_name()=="headless" and OS.get_environment("LONESTAR_AUDIO_FIXTURE")=="1" and OS.get_environment("LONESTAR_FIRST_WATCH")=="1" and OS.get_environment("LONESTAR_CONVOY_INTRO")=="0" and OS.get_environment("LONESTAR_PRIVATE_RECORDED_AUDIO")=="0" and not ConvoyIntro.requested() and not FileAccess.file_exists(ConvoyState.SLOT) and not FileAccess.file_exists(GameSettings.FILE),"fresh public headless profile, private movie and recording unavailable"):
		finish()
		return
	if not check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))==OK,"actual public title scene"):
		finish()
		return
	await scene_changed
	beta=current_scene
	await process_frame
	if not check(is_instance_valid(beta.startup) and beta.startup.title.visible and beta.startup.title.cursor=="new","ordinary new game input"):
		finish()
		return
	await enter()
	var deadline:=Time.get_ticks_msec()+120000
	while Time.get_ticks_msec()<deadline:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game=beta.game
	if not check(is_instance_valid(game) and is_instance_valid(game.watch) and game.watch.opening.phase=="treatment" and game.watch.opening.intro==null and paused,"ordinary paused treatment without movie"):
		finish()
		return
	var score:Score=game.score
	bank=score.bank
	var no_tunes:=true
	for id in bank.tunes:
		var path:String=bank.tunes[id].get("file","")
		no_tunes=no_tunes and (path.is_empty() or not ResourceLoader.exists(path,"AudioStream"))
	if not check(bank.mute and no_tunes,"recorded bank remains muted and optional soundtrack absent"):
		finish()
		return
	await wait_wall(850)
	var wind:AudioStreamPlayer=beta.wind
	if not check(is_instance_valid(wind) and wind.stream!=null and wind.has_stream_playback() and wind.playing and not wind.stream_paused and wind.bus=="Air" and not bank.has_node("Bed"),"ordinary existing host wind active, no recorded bed"):
		finish()
		return
	if not check(score.has_method("set_convoy_cinematic_audio"),"actual Score gate available"):
		finish()
		return
	var source:AudioStream=wind.stream
	var playback:AudioStreamPlayback=wind.get_stream_playback()
	var initial:=settings_snapshot()
	score.call("set_convoy_cinematic_audio",true)
	score.call("set_convoy_cinematic_audio",true)
	await wait_wall(200)
	var parked_clock:float=score.clock
	var parked_position:=wind.get_playback_position()
	check(same_voice(wind,source,playback) and wind.stream_paused and not wind.playing,"idempotent park retains exact host playback")
	await wait_wall(850)
	check(same_voice(wind,source,playback) and wind.stream_paused and not wind.playing and is_equal_approx(wind.get_playback_position(),parked_position),"same host playback and playback position retained")
	check(is_equal_approx(score.clock,parked_clock),"actual scheduler held across wall time")
	check(settings_snapshot()==initial and bank.mute and not bank.has_node("Bed"),"park preserves bus topology/gains/mutes/effects/preferences and muted recording bank")
	score.call("set_convoy_cinematic_audio",false)
	score.call("set_convoy_cinematic_audio",false)
	await wait_wall(850)
	check(same_voice(wind,source,playback) and wind.playing and not wind.stream_paused and wind.bus=="Air","idempotent release resumes exact host playback")
	var resumed_clock:float=score.clock
	var scheduler_moved:=false
	deadline=Time.get_ticks_msec()+850
	while Time.get_ticks_msec()<deadline:
		await process_frame
		scheduler_moved=scheduler_moved or not is_equal_approx(score.clock,resumed_clock)
	check(scheduler_moved,"ordinary scheduler resumes across wall time")
	check(settings_snapshot()==initial and bank.mute and not bank.has_node("Bed"),"release preserves shared settings and no recorded bed")
	check(game.watch.opening.phase=="treatment" and game.watch.opening.intro==null and not game.convoy.active() and not FileAccess.file_exists(ConvoyState.SLOT) and not FileAccess.file_exists(GameSettings.FILE),"no opening advance, signing, checkpoint or preference write")
	finish()
