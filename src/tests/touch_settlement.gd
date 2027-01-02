extends "res://tests/touch_atlas.gd"
# Raise, improve, mend, staff and pull down a building, fit the truck and trade, all by taps. Prints what was tapped and how big it was.
var smallest := {}


func spot(what: String) -> Vector2:
	var screen = game.hud.screen
	for s in screen.spots:
		if s.get("key","")==what:
			note(what,s.rect)
			return screen.get_global_transform_with_canvas()*s.rect.get_center()
	print("SPOTS ",screen.kind," ",screen.spots.map(func(s): return s.get("key",s.get("row"))))
	check(false,"no %s on %s" % [what,screen.kind])
	return Vector2.INF


func row(n: int) -> Vector2:
	var screen = game.hud.screen
	for s in screen.spots:
		if s.get("row",-1)==n:
			note("row",s.rect)
			return screen.get_global_transform_with_canvas()*s.rect.get_center()
	check(false,"no row %d on %s" % [n,screen.kind])
	return Vector2.INF


func note(what: String, rect: Rect2) -> void:
	var id := "%s %s" % [game.hud.screen.kind,what]
	var now := rect.size*Vector2(root.size)/root.get_visible_rect().size
	if not smallest.has(id) or now.y<smallest[id].y:
		smallest[id] = now
	var at: Vector2 = rect.get_center()
	for p in t.pads:
		if p.at.distance_to(p.at.clamp(rect.position,rect.end))<p.r:
			smallest[id+" under "+p.text] = now


func press_spot(what: String) -> void:
	var at := spot(what)
	if at.is_finite():
		tap(1,at)
	await ticks(8)


func run() -> void:
	if not await begin():
		quit(1)
		return
	for id in ["wood_scrap","metal_scrap","circuitry","rubber","fuel","caps","water","food"]:
		game.bag.stock[id] = 400
	game.player.position = Vector3(-4,.3,-12)
	game.story.mark("raid_prologue")
	await ticks(30)
	var plots = game.plots
	tap(1,pad("B"))
	await ticks(10)
	check(t.mode=="map","BUILD opens the yard map")
	# Plot 1, tapped on the map itself.
	var at: Vector2 = game.overview.project(plots.to_global(plots.place(4).origin))
	tap(1,at)
	await ticks(10)
	check(t.mode=="plot" and plots.desk.at==4,"a tap on the powerhouse plot opens it (mode %s, plot %d)" % [t.mode,plots.desk.at])
	print("PADS ",t.pads.map(func(p): return p.text))
	if not plots.sites[4].clear:
		await press_spot("Enter")
	check(plots.sites[4].clear,"Clear hauls the wreck away")
	await press_spot("Enter")
	check(plots.sites[4].building=="powerhouse","Build raises the powerhouse")
	await press_spot("C")
	check(not plots.sites[4].auto,"Auto turns off")
	await press_spot("C")
	var tier: int = plots.sites[4].tier
	plots.sites[4].growth = 100
	await ticks(10)
	await press_spot("Enter")
	await ticks(60)
	print("SETTLE tier %d -> %d growth %s crew %s" % [tier,plots.sites[4].tier,plots.sites[4].growth,plots.sites[4].crew])
	check(plots.sites[4].tier>tier,"Improve takes it up a tier")
	plots.sites[4].condition = .4
	await ticks(10)
	await press_spot("Enter")
	check(plots.sites[4].condition==1.0,"Mend now puts it right")
	if plots.crew.need(4):
		var who = plots.sites[4].crew.duplicate()
		tap(1,row(1))
		await ticks(6)
		check(plots.desk.cursor==1,"a tap picks the crew place")
		await press_spot("Enter")
		print("SETTLE crew ",who," -> ",plots.sites[4].crew)
	tap(1,row(0))
	await ticks(6)
	await press_spot("X")
	check(plots.desk.sure and plots.sites[4].building!="","Pull down asks first")
	await press_spot("X")
	check(plots.sites[4].building=="","and then does it")
	tap(1,pad("Escape"))
	await ticks(10)
	check(t.mode=="map","CLOSE goes back to the yard map (mode %s)" % t.mode)
	tap(1,pad("Escape"))
	await ticks(10)
	check(t.mode=="walk","and then to the yard")

	# The truck's own bench.
	game.player.position = game.car.position-game.car.global_basis.z*3.4+Vector3.UP*.1
	await ticks(20)
	print("PADS ",t.pads.map(func(p): return p.id+":"+p.text)," focus ",t.walk_focus)
	for id in ["mounts","trunk"]:
		if not game.car.bay.screen:
			game.car.bay.screen = id
			game.modal = id
			await ticks(10)
			print("PADS ",id," ",t.pads.map(func(p): return p.text)," spots ",game.hud.screen.spots.map(func(s): return [s.get("key",s.get("row")),s.rect.size]))
			tap(1,pad("Escape"))
			await ticks(10)
			check(game.car.bay.screen=="",id+" closes")
	# The wrist pad's pages, then the trader.
	tap(1,pad("Tab"))
	await ticks(20)
	for n in 6:
		print("PADPAGE %d mode=%s pads=%s spots=%s" % [game.pad.tab,t.mode,t.pads.map(func(p): return p.text),game.wrist.page.spots.size() if game.wrist.up() else game.hud.screen.spots.size()])
		if has("E"):
			tap(1,pad("E"))
		await ticks(10)
	tap(1,pad("Tab"))
	await ticks(10)
	check(t.mode=="walk","the pad closes")
	for id in smallest:
		print("TARGET %s %.0fx%.0f px" % [id,smallest[id].x,smallest[id].y])
	print("TOUCH SETTLEMENT %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))
