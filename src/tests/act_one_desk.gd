extends SceneTree

# Run via tools/check_act_one.sh. Exercise the actual launch and travel host.
# Damage bounds combat time. Interaction positions match ticket_checks.gd.
# All saves stay in the driver's temporary data home.
const PILOT := preload("res://beta/check.gd")
const FIELD := "user://relief.v1.json"
const TALE := preload("res://beta/campaign.gd").SLOT
const PROBE := "Testing field save isolation"
var host
var pilot := PILOT.new()
var errors := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, why: String) -> bool:
	print("PASS " if ok else "FAIL ",why)
	checks += 1
	if not ok:
		errors += 1
	return ok


func wait_ticks(count: int) -> void:
	for i in count:
		await process_frame


func press(key: Key) -> void:
	pilot.press(host,key)


func new_run() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_C
	event.physical_keycode = KEY_C
	event.shift_pressed = true
	for down in [true,false]:
		event.pressed = down
		root.push_input(event)


func start() -> bool:
	if not current_scene:
		var scene = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
		root.add_child(scene)
		current_scene=scene
	host=current_scene
	await wait_ticks(2)
	if not verify(host.menu.opened and host.game==null,"start at destination desk"):
		return false
	verify(host.menu.saved==FileAccess.file_exists(TALE),"desk knows if a campaign exists")
	press(KEY_C)
	for i in 5000:
		await process_frame
		if not host.menu.loading:
			break
	if not verify(host.game!=null and not host.menu.opened,"C starts Act One in world"):
		return false
	var g = host.game
	if DisplayServer.get_name()=="headless" and not Front.wanted():
		g.player.add_child(preload("res://gameplay/player_input.gd").new())
	verify(g.director.acting and host.current==0,"campaign authority active in yard")
	verify(g.saves.slot==TALE,"campaign uses dedicated save slot")
	verify(FileAccess.get_file_as_string(FIELD)==PROBE,"destination save untouched")
	return true


func field_ticket() -> void:
	var g = host.game
	var art: HudArt = g.hud.art
	if not verify(art.field!=null,"desktop host owns the compact readout"):
		return
	var panel := art.left
	verify(panel.end.x<root.get_visible_rect().size.x*.36,"readout stays left of the aimed charge dial")
	var inside := true
	for id in ["hp","ap","caps","weapon","ammo"]:
		var stat: Label = g.hud.labels[id]
		inside = inside and stat.visible and panel.grow(2).encloses(stat.get_rect())
	verify(inside,"vital signs and ammunition fit inside the strip")
	g.notify("E  Use    B  Build    V  Raid\nL  Call the storm    F1  Travel")
	await wait_ticks(2)
	var intro: Rect2 = art.field.notices.get("notice",Rect2())
	verify(intro.has_area() and intro.size.y<150,"two-line welcome uses measured text height")


func prologue() -> bool:
	var g = host.game
	if not verify(g.news.reading() and paused,"world paused on first page"):
		return false
	verify(g.news.pages.size()==4,"all four opening cards")
	var rounds: int = g.rounds
	for key in [KEY_F1,KEY_F5,KEY_F9,KEY_F3,KEY_E,KEY_TAB]:
		press(key)
	verify(g.news.reading() and not host.menu.opened and not host.mail.mail_open and g.pad.tab<0 and g.rounds==rounds,"reading owns input")
	for i in 6:
		if not g.news.reading():
			break
		await wait_ticks(30)
		press(KEY_ENTER)
	if not verify(not g.news.reading() and not paused,"return to live play after last page"):
		return false
	await wait_ticks(5)
	verify(g.story.at("act1_timetable","wake"),"prologue quest staged")
	host.guide.update_target()
	verify(host.guide.caption=="Front gate","campaign guide points at the gate")
	verify(FileAccess.file_exists(TALE),"recoverable starting checkpoint")
	await field_ticket()
	press(KEY_F1)
	verify(paused and host.menu.opened,"F1 pauses between pages and first raid")
	verify(host.menu.objective==g.story.objective("act1_timetable"),"pause ticket preserves the live objective")
	var clock: float = g.director.clock
	await wait_ticks(48)
	verify(is_equal_approx(clock,g.director.clock),"raid timer frozen while paused")
	press(KEY_ENTER)
	verify(host.menu.opened and "gate" in host.menu.hint,"cannot travel away before defending the gate")
	press(KEY_T)
	verify(host.menu.title_confirm,"title requires confirmation")
	press(KEY_ESCAPE)
	verify(not paused and not host.menu.opened and not host.menu.title_confirm,"Escape resumes")
	press(KEY_V)
	verify(not g.yard.defense.active,"V does not launch sandbox raid")
	await wait_ticks(360)
	if not verify(g.yard.defense.active and g.director.label=="raid_prologue","prologue ambush starts automatically"):
		return false
	var saved := FileAccess.get_file_as_string(TALE)
	press(KEY_F5)
	verify(FileAccess.get_file_as_string(TALE)==saved,"F5 rejected mid-raid")
	g.damage(9999)
	await wait_ticks(35)
	verify(g.hp==0,"lethal damage")
	press(KEY_F9)
	await wait_ticks(20)
	verify(g.hp>0 and g.director.acting and not paused,"F9 resumes Act One after death")
	await wait_ticks(180)
	if not verify(g.director.label=="raid_prologue" and g.yard.defense.active,"opening fight resumes after death"):
		return false
	for i in 900:
		for enemy in g.yard.defense.attackers.duplicate():
			if is_instance_valid(enemy) and g.targets.has(enemy):
				g.hurt(enemy,9999)
		await process_frame
		if g.story.has("raid_prologue"):
			break
	await wait_ticks(6)
	if not verify(g.story.at("act1_timetable","meet"),"victory unlocks Ticket"):
		return false
	host.guide.update_target()
	verify(host.guide.caption=="Talk to Ticket","victory points to Ticket")
	verify(FileAccess.get_file_as_string(TALE)!=saved,"checkpoint updated after first raid")
	g.hp=12
	press(KEY_F9)
	await wait_ticks(8)
	verify(g.hp>12 and g.director.acting and g.story.at("act1_timetable","meet"),"F9 keeps story and recovers post-raid state")
	press(KEY_F5)
	verify(FileAccess.get_file_as_string(FIELD)==PROBE,"saves isolated after reload")
	return true


func restart() -> bool:
	press(KEY_F1)
	press(KEY_T)
	press(KEY_T)
	await wait_ticks(6)
	if not verify(current_scene!=null and not paused and not root.disable_3d,"title screen exits gameplay cleanly"):
		return false
	if not await start():
		return false
	var g = host.game
	await wait_ticks(200)
	verify(not paused and not g.news.reading() and not g.yard.defense.active,"continue omits opener after raid")
	verify(g.story.at("act1_timetable","meet"),"continue restores campaign progress")
	verify(g.targets.is_empty(),"continue leaves practice enemy in free travel only")
	return true


func first_job() -> void:
	var g = host.game
	press(KEY_TAB)
	await wait_ticks(3)
	verify(g.hud.screen.visible and g.pad.tab==0,"Tab shows the inventory after continue")
	press(KEY_TAB)
	await wait_ticks(3)
	verify(not g.hud.screen.visible and g.pad.tab<0,"Tab removes the inventory canvas")
	g.player.position = Vector3(-8,.003,-15)
	g.player.rotation.y = 0
	g.player.camera.rotation.x = -.36
	await wait_ticks(3)
	press(KEY_E)
	await wait_ticks(3)
	if not verify(g.conversation.active and g.hud.screen.kind=="talk","E opens Ticket's dialogue"):
		return
	for line in 16:
		if not g.conversation.active:
			break
		press(KEY_1)
		await wait_ticks(2)
	if not verify(g.story.was("driver") and g.ticket.quest.stage=="inspect","dialogue replies establish a background and accept the job"):
		return
	host.guide.update_target()
	verify(host.guide.caption=="Inspect No. 6","job tracker leads to the engine")
	await wait_ticks(32)
	var storm = g.get_node_or_null("Afterstorm")
	if storm:
		press(KEY_L)
		await wait_ticks(3)
		host.guide.update_target()
		verify(storm.grid.engaged and host.guide.caption=="West breaker","L tracks the optional line test")
		press(KEY_F2)
		host.guide.update_target()
		verify(host.guide.caption=="Inspect No. 6" and g.ticket.quest.stage=="inspect","F2 returns to the job during the storm")
	g.player.position = Vector3(-1.95,.003,-14)
	g.player.rotation.y = -PI/2
	g.player.camera.rotation.x = 0
	await wait_ticks(3)
	press(KEY_E)
	await wait_ticks(3)
	if not verify(g.ticket.quest.stage=="report" and "6:40" in g.modal,"E reads the maintenance tag"):
		return
	press(KEY_ESCAPE)
	host.guide.update_target()
	verify(host.guide.caption=="Talk to Ticket" and not paused,"tracker switches back to Ticket")
	press(KEY_F5)
	await wait_ticks(3)
	press(KEY_F9)
	await wait_ticks(10)
	verify(g.ticket.quest.stage=="report" and g.story.was("driver"),"job state and background persist")


func backup() -> void:
	var original := FileAccess.get_file_as_string(TALE)
	press(KEY_F1)
	press(KEY_T)
	press(KEY_T)
	await wait_ticks(6)
	host = current_scene
	if not verify(host and host.menu.saved,"return to title with a checkpoint"):
		return
	new_run()
	verify(host.menu.new_confirm and not host.game,"new run requires confirmation")
	press(KEY_ESCAPE)
	verify(not host.menu.new_confirm and FileAccess.get_file_as_string(TALE)==original,"cancel protects existing checkpoint")
	new_run()
	new_run()
	for i in 5000:
		await process_frame
		if not host.menu.loading:
			break
	if not verify(host.game and host.game.news.reading(),"Shift+C twice enters opening pages"):
		return
	var files := DirAccess.get_files_at("user://")
	var copies := []
	for path in files:
		if path.begins_with("act_one.") and path.ends_with(".json") and "user://"+path!=TALE:
			copies.append(FileAccess.get_file_as_string("user://"+path))
	verify(copies.size()==1 and copies[0]==original,"the previous campaign survives byte for byte")
	verify(FileAccess.get_file_as_string(FIELD)==PROBE,"new run protects field save")


func run() -> void:
	if "afterstorm-act-check." not in ProjectSettings.globalize_path(FIELD):
		push_error("Use tools/check_act_one.sh for a private user directory")
		quit(1)
		return
	if FileAccess.file_exists(TALE) or FileAccess.file_exists(FIELD):
		push_error("Use a fresh acceptance data home")
		quit(1)
		return
	var file := FileAccess.open(FIELD,FileAccess.WRITE)
	file.store_string(PROBE)
	file.close()
	seed(56862254)
	if await start():
		if await prologue():
			if await restart():
				await first_job()
				await backup()
	print("CAMPAIGN ",checks," checks, ",errors," failed")
	paused=false
	await wait_ticks(2)
	quit(1 if errors else 0)
