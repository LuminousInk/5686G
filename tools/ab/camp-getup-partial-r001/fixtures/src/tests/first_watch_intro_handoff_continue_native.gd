extends "res://tests/convoy_registration.gd"
const Intro = preload("res://first_watch/play/convoy_intro.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")
var counted := 0


func expect(ok: bool, name_: String) -> bool:
	counted += 1
	return check(ok,name_)


func wait_for(condition: Callable, budget: int) -> bool:
	for i in budget:
		if condition.call():
			return true
		await process_frame
	return condition.call()


func no_watch(host) -> bool:
	return not is_instance_valid(host.game) or not is_instance_valid(host.game.watch)


func archive_names() -> Array:
	var out := []
	for name_: String in DirAccess.get_files_at("user://"):
		if name_.begins_with("first-watch.archive.") or name_.ends_with(".part"):
			out.append(name_)
	out.sort()
	return out


func no_campaign_write() -> bool:
	return not watch.game.convoy.active() and not FileAccess.file_exists(ConvoyState.SLOT) and archive_names().is_empty()


func subtitle_tap(id: String) -> void:
	panel = watch.sub
	await frames(2)
	await tap(id)


func advance_until(phase_: String, answer := false) -> bool:
	for i in 1200:
		if not is_instance_valid(watch):
			return false
		if answer and watch.opening.phase=="report" and not watch.sub.answers.is_empty():
			return true
		if not answer and watch.opening.phase==phase_:
			return true
		if watch.sub.visible and not watch.sub.cue.is_empty() and watch.sub.answers.is_empty():
			key(KEY_E)
		await process_frame
	return false


func complete_opening(host) -> bool:
	panel = host.startup.title
	await tap("new")
	if not expect(await wait_for(func():return is_instance_valid(host.game) and is_instance_valid(host.game.watch),5000),"ordinary New arrives in real Watch"):
		return false
	watch = host.game.watch
	var o = watch.opening
	if not expect(o.phase=="treatment" and o.intro==null and o.ward!=null and watch.camp.treating and watch.sub.visible and watch.sub.cue=="Skip treatment" and no_campaign_write(),"ordinary Doc starts, exact skip prompt and unsigned state"):
		return false
	key(KEY_F1)
	await frames(2)
	var paused_time: float=o.time
	if not expect(watch.pause.visible and watch.sub.visible and watch.pause.list.has("resume") and not watch.pause.list.has("save") and not watch.pause.list.has("load"),"unsigned treatment Pause does not expose checkpoint actions"):
		return false
	await frames(12)
	if not expect(is_equal_approx(o.time,paused_time) and o.phase=="treatment" and no_campaign_write(),"Pause holds exact medical phase and no checkpoint"):
		return false
	panel=watch.pause
	await tap("resume")
	if not expect(not watch.pause.visible and o.phase=="treatment" and watch.sub.cue=="Skip treatment","ordinary Resume returns to Doc"):
		return false
	await subtitle_tap("advance")
	if not expect(o.phase=="treatment" and o.time>=20.49 and watch.sub.cue=="Get up" and o.ward!=null and no_campaign_write(),"Skip treatment leaves separate Get up cue"):
		return false
	await subtitle_tap("advance")
	if not expect(await wait_for(func():return o.phase.is_empty() and o.ward==null,240),"Get up completes separate rise"):
		return false
	if not expect(not watch.camp.treating and not watch.busy() and no_campaign_write(),"physical ward released with unsigned ordinary player"):
		return false
	var stick:=Thumbs.Layout.stick_center(watch.game.front.thumbs.size)
	var end:=stick+Vector2.UP*Thumbs.Layout.stick_radius(watch.game.front.thumbs.size)
	touch(stick,true)
	drag(stick,end)
	var reached:=await wait_for(func():return watch.field.target()=="ticket",130)
	touch(end,false)
	if not expect(reached,"ordinary touch walk reaches Mara"):
		return false
	key(KEY_E)
	if not expect(await wait_for(func():return o.phase=="report",20),"ordinary interaction opens Mara report"):
		return false
	if not expect(await advance_until("",true) and watch.sub.answers.has("survivors"),"Mara report preserves survivor choice"):
		return false
	await subtitle_tap("survivors")
	if not expect(await advance_until("give") and watch.sub.cue=="Take the TX-77" and no_campaign_write(),"Mara handoff precedes registration"):
		return false
	await subtitle_tap("advance")
	if not expect(o.phase=="power" and watch.sub.cue=="Power on" and no_campaign_write(),"TX-77 power is distinct cue"):
		return false
	await subtitle_tap("advance")
	if not expect(await wait_for(func():return o.phase=="boot" and watch.sub.cue=="Register",240) and not watch.creator.visible,"boot waits for explicit Register"):
		return false
	await subtitle_tap("advance")
	if not expect(o.phase=="create" and watch.creator.visible and watch.creator.page==0 and no_campaign_write(),"Register opens actual unsigned creator"):
		return false
	panel=watch.creator
	var draft: Dictionary=panel.draft.duplicate(true)
	await tap("back")
	if not expect(o.phase=="power" and watch.sub.cue=="Power on" and not watch.creator.visible and no_campaign_write(),"creator Back returns to switch without signing"):
		return false
	await subtitle_tap("advance")
	if not expect(await wait_for(func():return o.phase=="boot" and watch.sub.cue=="Register",240),"returned switch boot ready"):
		return false
	await subtitle_tap("advance")
	panel=watch.creator
	if not expect(o.phase=="create" and panel.visible and panel.draft==draft and panel.page==0,"ordinary re-entry preserves draft"):
		return false
	for page in range(1,5):
		await tap("next")
		if not expect(panel.page==page and no_campaign_write(),"actual registration page %d unsigned" % page):
			return false
	await tap("next")
	if not expect(watch.game.convoy.active() and watch.game.convoy.profile==draft and not panel.visible and o.phase=="debrief","Review signs real default manifest"):
		return false
	if not expect(await advance_until("") and not watch.busy() and FileAccess.file_exists(ConvoyState.SLOT),"actual briefing finishes and creates checkpoint"):
		return false
	return true


func run() -> void:
	var scratch:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not expect(not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/") and not FileAccess.file_exists(ConvoyState.SLOT) and archive_names().is_empty() and not FileAccess.file_exists(Intro.PATH) and not OS.has_feature("owner_convoy_intro"),"fresh public isolated profile; no private movie"):
		quit(2)
		return
	root.size=Vector2i(1280,720)
	OS.set_environment("LONESTAR_FRONT","1")
	OS.set_environment("LONESTAR_FIRST_WATCH","1")
	OS.set_environment("LONESTAR_TOUCH","1")
	OS.set_environment("LONESTAR_PRIVATE_RECORDED_AUDIO","0")
	OS.set_environment("LONESTAR_CONVOY_INTRO","1")
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	await frames(4)
	var host=current_scene
	panel=host.startup.title
	await tap("new")
	if not expect(panel.visible and panel.status==Intro.refusal() and panel.loading==null and host.startup.pending.is_empty() and no_watch(host) and not FileAccess.file_exists(ConvoyState.SLOT) and archive_names().is_empty(),"explicit missing intro New refuses before Game or save writes"):
		quit(2)
		return
	OS.set_environment("LONESTAR_CONVOY_INTRO","0")
	if not await complete_opening(host):
		quit(2)
		return
	var profile: Dictionary=watch.game.convoy.profile.duplicate(true)
	var digest:=FileAccess.get_sha256(ConvoyState.SLOT)
	var archived:=archive_names()
	key(KEY_F1)
	await frames(2)
	panel=watch.pause
	await tap("title")
	await tap("yes")
	if not expect(await wait_for(func():return current_scene!=host and is_instance_valid(current_scene) and is_instance_valid(current_scene.startup) and current_scene.startup.title.visible,2000),"ordinary confirmed title returns after signed onboarding"):
		quit(2)
		return
	host=current_scene
	panel=host.startup.title
	OS.set_environment("LONESTAR_CONVOY_INTRO","1")
	await tap("new")
	if not expect(panel.confirm=="new","existing checkpoint New requires confirmation"):
		quit(2)
		return
	await tap("yes")
	if not expect(panel.visible and panel.status==Intro.refusal() and panel.loading==null and host.startup.pending.is_empty() and no_watch(host) and FileAccess.get_sha256(ConvoyState.SLOT)==digest and archive_names()==archived,"missing explicit intro refuses before archive of signed checkpoint"):
		quit(2)
		return
	await tap("continue")
	if not expect(await wait_for(func():return is_instance_valid(host.game) and is_instance_valid(host.game.watch) and host.game.convoy.active(),5000),"ordinary Continue reaches signed Watch even with requested missing intro"):
		quit(2)
		return
	watch=host.game.watch
	expect(watch.game.convoy.profile==profile and watch.opening.phase.is_empty() and watch.opening.intro==null and watch.opening.ward==null and not watch.camp.treating and not watch.creator.visible,"Continue restores identity and never re-enters opening")
	expect(FileAccess.get_sha256(ConvoyState.SLOT)==digest and archive_names()==archived,"Continue preserves signed checkpoint and archive bytes")
	print("FIRST_WATCH_OPENING_RESULT checks=%d failures=%d" % [counted,failures])
	quit(1 if failures else 0)
