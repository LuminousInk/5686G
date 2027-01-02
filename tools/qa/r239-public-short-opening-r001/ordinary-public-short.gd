extends "first_fifteen.gd"
# Deliberately partial: title, real New input, first natural Doc treatment beats.
# No state/pose/camera/physics/clock manipulation; no forced data or media.
const ShortIntro=preload("res://first_watch/play/convoy_intro.gd")
func run() -> void:
	var userdata:=ProjectSettings.globalize_path("user://").trim_suffix("/")
	if not check(rendered and mode=="continuous" and not sparse and Engine.physics_ticks_per_second==60 and Engine.time_scale==1.0 and out.is_absolute_path() and userdata==out.path_join("data/LoneStarPlaytest") and not FileAccess.file_exists(ConvoyState.SLOT) and not FileAccess.file_exists("user://first-watch.cfg") and not FileAccess.file_exists(out.path_join("trace.txt")) and OS.get_cmdline_user_args().is_empty(),"fresh ordinary short public run"):return
	if not check(not ShortIntro.requested() and not FileAccess.file_exists(ShortIntro.PATH),"no owner movie"):return
	root.size=Vector2i(640,360)
	for i in 3:await process_frame
	trace=FileAccess.open(out.path_join("trace.txt"),FileAccess.WRITE)
	if not check(trace!=null,"fresh trace"):return
	root.focus_exited.connect(func():hold("Game window lost focus"))
	record("engine=%s display=%s renderer=%s adapter=%s" %[Engine.get_version_info().string,DisplayServer.get_name(),RenderingServer.get_current_rendering_method(),RenderingServer.get_video_adapter_name()])
	if not check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))==OK,"actual main scene"):return
	await scene_changed
	host=current_scene
	await process_frame
	if not check(host.startup!=null and host.startup.title.visible and host.startup.title.cursor=="new" and not host.startup.title.saved,"actual fresh title"):return
	await capture("public_short_title")
	if not check(snaps.has("public_short_title"),"real nonblank title pixels"):return
	new_game_at=wall()
	milestone("new_game_requested")
	await press(KEY_ENTER)
	if not await wait_for(func():return is_instance_valid(host.game) and is_instance_valid(host.game.watch) and not host.menu.loading,240,"actual New failed"):return
	game=host.game
	watch=game.watch
	if not check(watch.opening.phase=="treatment" and watch.opening.time<1.0 and not watch.field_test and game.front!=null and watch.camp.treating,"ordinary Doc begins without skips"):return
	physics_frame.connect(sample)
	if not await wait_for(func():return watch.opening.time>=4.,300,"natural treatment failed to advance to 4s"):return
	if not check(watch.opening.phase=="treatment" and watch.sub.visible and not FileAccess.file_exists(ConvoyState.SLOT),"actual unsigned treatment at 4s"):return
	await capture("public_short_doc4")
	if not check(snaps.has("public_short_doc4"),"real nonblank Doc4 pixels"):return
	if not await wait_for(func():return watch.opening.time>=6.,240,"natural treatment failed to advance to 6s"):return
	if not check(watch.opening.phase=="treatment" and watch.camp.treating and not FileAccess.file_exists(ConvoyState.SLOT),"actual unsigned treatment at 6s"):return
	await capture("public_short_doc6")
	if not check(snaps.has("public_short_doc6") and snaps.size()==3,"three real distinct native frames"):return
	print("PUBLIC_SHORT_OPENING_RESULT title=true actual_new=true natural_treatment_seconds=",watch.opening.time," frames=3 untouched_save=true no_Mara_claim=true")
	stopped=true
	await host.shutdown()
