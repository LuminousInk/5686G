extends SceneTree

const EXPECTED := "Return to Ticket and report No. 6's status."
var game
var checks := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error("R048 HOLD: "+label)
		quit(1)
		return false
	checks += 1
	print("PASS ",label)
	return true


func choose(cue: String) -> bool:
	var index: int = game.ticket.choices.find(cue)+1
	return index>0 and game.ticket.choose(index)


func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	await process_frame
	game = zone.get_node_or_null("Game")
	if not check(game!=null,"actual main scene and Game"): return
	var q: QuestEngine = game.ticket.quest
	if not check(q.stage=="available" and q.history.is_empty() and q.flags.is_empty(),"fresh live quest"): return
	var stock: Dictionary = game.bag.stock.duplicate(true)
	var junk: Array = game.pad.junk.duplicate(true)
	var progress: Dictionary = game.progress.snapshot().duplicate(true)
	var reputation: Dictionary = q.reputation.duplicate(true)
	if not check(game.ticket.open_cue("start") and choose("offer") and choose("accept"),"actual Ticket offer and accept"): return
	if not check(q.stage=="inspect" and q.history==["pilot_accept"] and q.flags=={"pilot_light_job_taken":true},"accept exact stage/history/flag"): return
	if not check(game.bag.stock==stock and game.progress.snapshot()==progress and q.reputation==reputation,"accept no reward or XP"): return
	game.ticket.close()
	if not check(game.ticket.inspect_tag(),"actual inspect_tag transition"): return
	if not check(q.stage=="report" and q.history==["pilot_accept","pilot_tag_found"],"report stage exact history"): return
	if not check(q.flags=={"pilot_light_job_taken":true,"locomotive6_status_reported":true},"report flags exact"): return
	if not check(game.bag.stock==stock and game.pad.junk==junk and q.reputation==reputation and game.progress.snapshot()==progress,"read granted no physical tag, reward, reputation or XP"): return
	if not check(not game.ticket.inspect_tag() and q.history==["pilot_accept","pilot_tag_found"] and game.bag.stock==stock,"repeat inspect rejected without reward"): return
	game.pad.open(3)
	if not check(game.pad.tab==3 and game.modal=="FIELD PAD / Quests","existing live Field Pad quest page"): return
	var page: Dictionary = PadPages.quests(game,0)
	var routed: Dictionary = PadPages.build(game,"pad",0)
	if not check(page==routed and page.detail.title=="Objective" and page.detail.lead==EXPECTED,"actual PadPages objective route shows exact corrected line"): return
	if not check(page.rows.size()==1 and page.rows[0].mark and not page.rows[0].dim and page.keys.is_empty(),"only existing quest, active state and no added control"): return
	if not check(page.detail.text.contains("Ticket entrusts the player with the maintenance report.") and page.detail.text.contains("Read the fictional in-game status marker"),"original quest history retained"): return
	game.pad.input_key(KEY_TAB)
	if not check(game.modal.is_empty() and game.pad.tab==-1,"existing page close"): return
	if not check(game.ticket.open_cue("start") and choose("report"),"actual report dialogue remains available"): return
	if not check(game.ticket.choices==["clinic","freight","share","END"],"all original choices preserved"): return
	if not check(int(q.transitions.pilot_clinic.reward.caps)==25 and int(q.transitions.pilot_freight.reward.caps)==40 and int(q.transitions.pilot_share.reward.caps)==30,"all original choice cap rewards"): return
	var caps: int = game.bag.count("caps")
	var xp: int = game.progress.xp
	if not check(choose("clinic"),"actual original clinic decision"): return
	if not check(q.stage=="clinic_priority" and q.history==["pilot_accept","pilot_tag_found","pilot_clinic"],"terminal stage and history unchanged"): return
	if not check(q.flags=={"pilot_light_job_taken":true,"locomotive6_status_reported":true,"pilot_light_resolved":true,"clinic_priority_promised":true},"terminal flags unchanged"): return
	var expected_stock: Dictionary = stock.duplicate(true)
	expected_stock["caps"] = caps+25
	if not check(game.bag.stock==expected_stock and game.pad.junk==junk and game.progress.xp==xp+80 and q.reputation=={"roundhouse":3,"lone_star":-1},"only original reward, reputation and XP granted"): return
	var outcome: Dictionary = PadPages.quests(game,0)
	if not check(outcome.detail.title=="Outcome" and outcome.detail.lead=="Roundhouse clinic given first access to auxiliary power." and outcome.rows[0].dim and not outcome.rows[0].mark,"original terminal outcome remains"): return
	print("PASS_R048_NATIVE_FIELD_PAD_REPORT checks=",checks)
	zone.queue_free()
	await process_frame
	await process_frame
	quit(0)
