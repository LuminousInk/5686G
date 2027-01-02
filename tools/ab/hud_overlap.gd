extends SceneTree
# Draws every layer of the phone's glass by itself and counts where two of them cover the same pixels.
var game
var t: Thumbs


func _initialize() -> void:
	run.call_deferred()


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func shot() -> PackedByteArray:
	for i in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image.get_data()


# Where the ink of a label really is, not the box it was given.
func ink(label: Label) -> Rect2:
	var font := label.get_theme_font("font")
	var points := label.get_theme_font_size("font_size")
	var span := font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,label.size.x if label.autowrap_mode else -1.0,points)
	var box := label.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,label.size)
	var spare := maxf(0,label.size.x-span.x)
	var shift := 0.0 if label.horizontal_alignment==HORIZONTAL_ALIGNMENT_LEFT else spare*.5 if label.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER else spare
	return Rect2(box.position+Vector2(shift,0),Vector2(minf(span.x,label.size.x),span.y))


func look(state: String) -> void:
	await wait(12)
	var glass := root.get_visible_rect()
	print("OVERLAP == %s mode=%s pads=%s" % [state,t.mode,t.pads.map(func(p): return p.text)])
	var inks := {}
	for label: Label in root.find_children("*","Label",true,false):
		if not label.is_visible_in_tree() or label.text.strip_edges().is_empty() or label.modulate.a<.1:
			continue
		inks[label] = ink(label)
		if not glass.grow(1).encloses(inks[label]):
			print("OVERLAP %s: off the glass %s \"%s\"" % [state,inks[label],label.text.left(40).replace("\n"," / ")])
	var at := t.get_global_transform_with_canvas()
	for label in inks:
		for p in t.pads:
			var c: Vector2 = at*p.at
			var box: Rect2 = inks[label].grow(-2)
			var gap: float = c.distance_to(c.clamp(box.position,box.end))
			if gap<p.r:
				print("OVERLAP %s: \"%s\" %s runs %.0f under %s at %s r=%.0f" % [state,label.text.left(40).replace("\n"," / "),box,p.r-gap,p.text,c,p.r])
		for other in inks:
			if label.get_instance_id()<other.get_instance_id() and inks[label].grow(-3).intersects(inks[other].grow(-3)) and not label.is_ancestor_of(other):
				print("OVERLAP %s: \"%s\" %s crosses \"%s\" %s" % [state,label.text.left(30).replace("\n"," / "),inks[label],other.text.left(30).replace("\n"," / "),inks[other]])


func words() -> void:
	game.hp = 60
	game.bag.stock.food = 3
	game.notify("Supplies in   ·   +12 Metal Scrap   +8 Wood Scrap   +48 Ammo   +2 Food   ·   Randy fixed: Arcwell (4)")
	game.news.hush()
	game.news.say("Quartermaster","The gate changes at six forty. Somebody has been selling our timetable, and I would like to know who before they come back for the tanker.")
	game.news.quest("The Timetable","Ask at the freight depot in Temple who punched the waybill.",false)


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	root.disable_3d = true
	await wait(30)
	t = game.front.thumbs
	game.front.show_state("")
	paused = false
	print("OVERLAP window=%s glass=%s" % [root.size,root.get_visible_rect().size])
	await wait(20)
	game.story.mark("raid_prologue")
	words()
	await look("walking, everything on show")
	var raider = game.spawn_enemy("raider",game.player.position-game.player.global_basis.z*8)
	await wait(4)
	words()
	await look("walking, a raider in the sights")
	game.targets.erase(raider)
	raider.queue_free()
	game.player.position = game.car.position+Vector3(2.4,.1,0)
	await wait(10)
	words()
	await look("beside the truck")
	game.car.enter_vehicle()
	await wait(20)
	words()
	await look("driving")
	game.car.leave(Vector3(-1,.2,11))
	await wait(20)
	words()
	t.key(KEY_B)
	await wait(10)
	await look("building")
	t.key(KEY_ESCAPE)
	await wait(10)
	t.key(KEY_M)
	await wait(10)
	await look("yard map")
	t.key(KEY_ESCAPE)
	await wait(10)
	t.key(KEY_TAB)
	await wait(10)
	await look("wrist pad")
	t.key(KEY_TAB)
	await wait(10)
	var body = game.people.find("ticket")
	if body and game.reach.talk(body):
		await wait(20)
		await look("talking")
		game.ticket.close()
	await wait(10)
	if game.director.raid("raid_640"):
		await wait(60)
		words()
		await look("raid on")
	t.key(KEY_ESCAPE)
	await wait(10)
	await look("menu")
	print("OVERLAP end")
	quit()
