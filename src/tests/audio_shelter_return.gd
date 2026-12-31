extends "res://tests/audio_route_playback.gd"

# Uses the same isolated public setup as audio_route_playback.gd. Compare
# the existing host wind on two visits to treatment in the same process.
# No scene edits, injected recordings, teleports or synthetic roofs.
func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	var isolated := not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/")
	if not isolated or OS.get_environment("LONESTAR_AUDIO_FIXTURE")!="1" or FileAccess.file_exists(ConvoyState.SLOT) or OS.get_environment("LONESTAR_PRIVATE_RECORDED_AUDIO")!="0":
		print("AUDIO_HOLD requires a fresh isolated public campaign with LONESTAR_PRIVATE_RECORDED_AUDIO=0")
		quit(2)
		return
	node_added.connect(enable_mixer)
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	if not await new_game():
		quit(1)
		return
	var first := await opening_wind()
	await enter()
	await enter()
	for i in 500:
		if not paused and game.watch.opening.phase=="":
			break
		await physics_frame
	if not check(not paused and game.watch.opening.phase=="","Skip treatment and Get up return control"):
		quit(1)
		return
	var room: Acoustics = game.score.room
	await create_timer(1.65).timeout
	var from: Vector3 = game.player.global_position
	await key(KEY_W,true)
	for i in 15:
		await physics_frame
	await key(KEY_W,false)
	var travel := from.distance_to(game.player.global_position)
	var air := AudioServer.get_bus_index("Air")
	var gain := AudioServer.get_bus_volume_db(air)
	check(travel>.5 and room.inside() and gain < -2,"walked %.2f m under a measured roof, Air %.2f dB at %.0f Hz" % [travel,gain,room.hush.cutoff_hz])
	var original := GameSettings.value("sfx")
	GameSettings.change(game,"sfx",65)
	await tap(KEY_F1)
	var beat := room.beat
	var roof := room.shelter
	for i in 24:
		await physics_frame
	check(paused and game.watch.pause.visible and room.beat==beat and room.shelter==roof,"pause holds the gameplay listener's roof samples")
	await tap(KEY_ESCAPE)
	for i in 12:
		await physics_frame
	check(not paused and room.beat>beat,"roof sampling resumes with control")
	await tap(KEY_F1)
	if not await return_to_title() or not await new_game():
		quit(1)
		return
	var second := await opening_wind()
	check(first.x==second.x and first.y==second.y,"fresh opening restores its own Air gain and cutoff after a sheltered exit")
	var change := linear_to_db(maxf(second.z,.000001)/maxf(first.z,.000001))
	check(absf(change)<.8,"same wind segment changed %.2f dB between openings" % change)
	var sfx := AudioServer.get_bus_index("SFX")
	check(is_equal_approx(AudioServer.get_bus_volume_db(sfx),linear_to_db(.65)) and AudioServer.get_bus_effect_count(air)==1,"Effects setting survives and Air keeps one filter")
	GameSettings.change(game,"sfx",original)
	print("SHELTER_RESULT passed=%d failed=%d" % [passed,failed])
	if failed:
		quit(1)
	else:
		await beta.shutdown()


func enable_mixer(node: Node) -> void:
	# Headless SoundBank starts muted. Exercise the same update path as play.
	if node is SoundBank:
		node.ready.connect(func(): node.mute = false)


func tap(code: Key) -> void:
	await key(code,true)
	await key(code,false)


func new_game() -> bool:
	beta = current_scene
	await process_frame
	if not check(is_instance_valid(beta.startup) and beta.startup.title.visible and beta.startup.title.cursor=="new","current title selects New game"):
		return false
	await enter()
	for i in 20000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	return check(is_instance_valid(game) and is_instance_valid(game.watch) and game.watch.opening.phase=="treatment" and paused,"Enter loads paused treatment")


func opening_wind() -> Vector3:
	await create_timer(.85).timeout
	var air := AudioServer.get_bus_index("Air")
	var mixer := Mixer.new()
	mixer.beta = beta
	mixer.tree = self
	# Measure after Air's fader but before the user's Effects control.
	var ambience := AudioServer.get_bus_index("Ambience")
	var meter := mixer.tap(ambience)
	var level := await mixer.measure(meter)
	for i in AudioServer.get_bus_effect_count(ambience):
		if AudioServer.get_bus_effect(ambience,i)==meter:
			AudioServer.remove_bus_effect(ambience,i)
			break
	var state := Vector3(AudioServer.get_bus_volume_db(air),game.score.room.hush.cutoff_hz,level)
	check(paused and beta.wind.bus=="Air" and level>.0001,"opening wind reaches Air at %.2f dB, %.0f Hz, RMS %.6f" % [state.x,state.y,level])
	return state


func return_to_title() -> bool:
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	if not check(game.watch.pause.cursor=="title","selected Title screen from pause"):
		return false
	await enter()
	await tap(KEY_RIGHT)
	if not check(game.watch.pause.confirm=="title" and game.watch.pause.cursor=="yes","confirmed return to title"):
		return false
	await enter()
	for i in 200:
		if is_instance_valid(current_scene) and current_scene!=beta:
			return true
		await process_frame
	return check(false,"title reload completed")
