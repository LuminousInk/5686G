extends SceneTree

var failed := 0
var holds := 0
var mouse_closes := 0
var tab_clicks := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, label: String) -> void:
	if condition:
		print("PASS ",label)
	else:
		failed += 1
		print("FAIL ",label)


func click(handler: Node, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = point
	handler._unhandled_input(event)


func viewport_is(screen: Control, want: Vector2i) -> bool:
	return root.size==want and root.get_visible_rect().size.is_equal_approx(Vector2(want)) and screen.size.is_equal_approx(Vector2(want))


func resize(screen: Control, want: Vector2i) -> bool:
	# Change only the real Window size; never force a Control or fake viewport.
	root.size = want
	for i in 32:
		await process_frame
		if viewport_is(screen,want):
			return true
	print("HOLD actual resize unsupported: requested=",want," window=",root.size,
		" viewport=",root.get_visible_rect().size," screen=",screen.size)
	holds += 1
	return false


func redraw_pad(game, screen, tab: int, want: Vector2i) -> bool:
	game.pad.open(tab)
	screen.spots.clear()
	screen.queue_redraw()
	for i in 24:
		await process_frame
		if not screen.spots.is_empty() and screen.kind=="pad":
			if viewport_is(screen,want):
				return true
			print("HOLD viewport changed while drawing: ",want," actual=",screen.size)
			holds += 1
			return false
	print("HOLD actual draw spots unavailable: ",want," tab=",tab)
	holds += 1
	return false


func bounded(rect: Rect2, view: Vector2) -> bool:
	return rect.size.x>0 and rect.size.y>0 and rect.position.x>=0 and rect.position.y>=0 and rect.end.x<=view.x and rect.end.y<=view.y


func close_spots(screen) -> Array:
	return screen.spots.filter(func(spot): return spot.get("key","")=="Tab")


func test_size(game, screen, handler: Node, want: Vector2i) -> void:
	var resized: bool = await resize(screen,want)
	if not resized:
		return
	for tab in 4:
		var drawn: bool = await redraw_pad(game,screen,tab,want)
		if not drawn:
			if game.pad.tab>=0:
				game.pad.input_key(KEY_TAB)
			return
		var size_label := "%dx%d tab %d" % [want.x,want.y,tab]
		var closes: Array = close_spots(screen)
		check(closes.size()==1,size_label+" one actual Close hotspot")
		if closes.size()!=1:
			return

		var close_rect: Rect2 = closes[0].rect
		check(bounded(close_rect,screen.size),size_label+" Close hotspot in viewport")
		var overlap := false
		for spot in screen.spots:
			if spot.get("key","")!="Tab" and close_rect.intersects(spot.rect):
				overlap = true
				print("OVERLAP ",size_label," Close=",close_rect," other=",spot)
		check(not overlap,size_label+" Close hotspot nonoverlap with other actual spots")
		print("RECT ",size_label," close=",close_rect," viewport=",screen.size)
		var intersecting_pairs := 0
		for a in range(screen.spots.size()):
			for b in range(a+1,screen.spots.size()):
				if screen.spots[a].rect.intersects(screen.spots[b].rect):
					intersecting_pairs += 1
					print("PAIR_OVERLAP ",size_label," A=",screen.spots[a]," B=",screen.spots[b])
		check(intersecting_pairs==0,size_label+" all actual spots disjoint")

		# Select a different real tab using actual footer geometry and PlayerInput.
		var next := (tab+1)%4
		var tabs: Array = screen.spots.filter(func(spot): return spot.get("tab",-1)==next)
		check(tabs.size()==1,size_label+" actual next tab hotspot")
		if tabs.size()!=1:
			return
		var tab_rect: Rect2 = tabs[0].rect
		check(bounded(tab_rect,screen.size),size_label+" tab click hotspot in viewport")
		click(handler,tab_rect.get_center())
		var changed: bool = game.pad.tab==next and not game.modal.is_empty()
		check(changed,size_label+" routed real tab click")
		if changed:
			tab_clicks += 1

		# Reopen original page and click its actual Close spot again.
		drawn = await redraw_pad(game,screen,tab,want)
		if not drawn:
			if game.pad.tab>=0:
				game.pad.input_key(KEY_TAB)
			return
		closes = close_spots(screen)
		if closes.size()!=1:
			check(false,size_label+" actual Close hotspot after tab navigation")
			return
		var current_rect: Rect2 = closes[0].rect
		check(bounded(current_rect,screen.size) and current_rect==close_rect,size_label+" stable Close hotspot")
		click(handler,current_rect.get_center())
		var closed: bool = game.pad.tab==-1 and game.modal.is_empty()
		check(closed,size_label+" routed real mouse Close")
		if closed:
			mouse_closes += 1


func run() -> void:
	var scene := load("res://main.tscn") as PackedScene
	if scene == null:
		print("FAIL main scene unavailable")
		quit(1)
		return
	var zone := scene.instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	var game = zone.get_node_or_null("Game")
	if game == null:
		print("FAIL live game unavailable")
		quit(1)
		return
	var handler: Node
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			handler = child
			break
	if handler == null:
		handler = preload("res://gameplay/player_input.gd").new()
		game.player.add_child(handler)
	var screen = game.hud.screen
	print("FONT ",HudArt.font().resource_path," optional_source=",ResourceLoader.exists(HudArt.FONT,"Font"))
	var stock: Dictionary = game.bag.stock.duplicate(true)
	var junk: Array = game.pad.junk.duplicate(true)
	var stage: String = game.ticket.quest.stage
	for requested: Vector2i in [Vector2i(320,568),Vector2i(390,844)]:
		await test_size(game,screen,handler,requested)
		if game.pad.tab>=0:
			game.pad.input_key(KEY_TAB)
	check(game.bag.stock==stock and game.pad.junk==junk and game.ticket.quest.stage==stage,"no inventory or quest mutation")
	if holds==0:
		check(mouse_closes==8 and tab_clicks==8,"all eight actual Close and tab mouse paths")
	print("RESULT pad_close_compact failed=",failed," holds=",holds," actual_closes=",mouse_closes," actual_tabs=",tab_clicks)
	quit(1 if failed>0 else (2 if holds>0 else 0))
