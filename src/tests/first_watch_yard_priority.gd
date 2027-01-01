extends "res://tests/first_watch_hud_entry.gd"

# Use the isolated HUD entry setup. Sign the manifest through the real
# opening, then use the ledger and dawn transaction to isolate the two trackers.
# L, confirmation, the road guide and the voluntary bell use live inputs.
func current_card(game) -> Dictionary:
	var size: Vector2 = game.news.art.size
	return game.news.objective_card(size,clampf(size.y/720.,.8,3.))


func track_supplies(game) -> bool:
	var watch = game.watch
	var state: ConvoyState = game.convoy
	if not check(state.first_night() and watch.ledger.listen("vance") and watch.ledger.choose("vance"),
			"signed convoy accepts Doc Vance's lead"):
		return false
	watch.field.dawn()
	if phone:
		# In portrait the yard's bell touch target owns the objective strip.
		# Use short landscape here so the existing card is actually visible.
		root.size = Vector2i(480,320)
		await process_frame
	for tick in 600:
		await process_frame
		if not current_card(game).is_empty():
			break
	var automatic := current_card(game)
	var original: String = game.story.objective("act1_timetable")
	if not check(state.day==2 and state.route=="vance" and not state.tracked and game.director.due()=="raid_prologue"
			and not game.yard.defense.active and watch.overlay.pin==state.route and watch.overlay.position_3d==watch.destination()
			and automatic.get("heading")=="YARD WATCH PENDING" and "when ready" in automatic.get("text",""),
			"automatic Day 2 bearing keeps the yard watch voluntary without tracking"):
		return false
	# A player who disables wayfinding retains the original unpinned objective.
	var guidance: int = WristPad.Prefs.options.guidance
	WristPad.Prefs.options.guidance = 0
	await process_frame
	await process_frame
	var baseline := current_card(game)
	var marker_hidden: bool = not watch.overlay.position_3d.is_finite()
	WristPad.Prefs.options.guidance = guidance
	await process_frame
	await process_frame
	if not check(marker_hidden and not state.tracked and baseline.get("heading")=="OBJECTIVE" and baseline.get("text","")==original,
			"disabled guidance retains the ordinary unpinned wake objective"):
		return false
	await key(KEY_L)
	if not check(watch.logbook.visible and watch.logbook.selected=="vance","L offers the signed destination"):
		return false
	await key(KEY_ENTER)
	await key(KEY_N)
	var atlas = game.corridor.atlas
	if not check(atlas.visible,"N opens the road guide"):
		return false
	if atlas.printed:
		await key(KEY_P)
	if not check(not atlas.printed and not atlas.routes.is_empty(),"the relief map shows the highway"):
		return false
	await key(KEY_N)
	for tick in 240:
		await process_frame
	var hud = watch.overlay
	var marker: Dictionary = hud.layout.cards.get("bearing",{})
	if not check(hud.visible and state.tracked==state.route and hud.pin=="vance"
			and "Mission San José" in marker.get("words","") and hud.position_3d==watch.destination(),
			"the expedition marker still points to Mission San José"):
		return false
	var pending := current_card(game)
	print("YARD_PRIORITY ",pending," ",marker.get("words",""))
	if not check(pending.get("heading")=="YARD WATCH PENDING" and "bell" in pending.text
			and "when ready" in pending.text and not pending.box.intersects(marker.rect)
			and not game.yard.defense.active and not game.director.fighting
			and game.story.active_guidance().objective==original and game.story.at("act1_timetable","wake"),
			"the separate watch waits for the bell without changing the underlying quest"):
		return false
	await key(KEY_V)
	for tick in 6:
		await physics_frame
	var warning: Label = game.hud.labels.notice
	return check(game.yard.defense.active and game.director.fighting and game.director.label=="raid_prologue"
			and game.story.active_guidance().objective=="Stop the ghouls at the front gate."
			and current_card(game).get("heading","")!="YARD WATCH PENDING" and game.ttl>0
			and warning.is_visible_in_tree() and warning.text==game.director.words.raids.raid_prologue.title
			and state.tracked=="vance","ringing the bell starts a real raid and retains its warning")
