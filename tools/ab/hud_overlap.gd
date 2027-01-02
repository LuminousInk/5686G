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


func look(state: String) -> void:
	await wait(12)
	var mode := t.mode
	var was := paused
	# The controls follow the pause, so hold them as they stand first.
	var awake := [t.process_mode,game.front.process_mode]
	t.process_mode = Node.PROCESS_MODE_DISABLED
	game.front.process_mode = Node.PROCESS_MODE_DISABLED
	paused = true
	var layers := []
	for layer in root.find_children("*","CanvasLayer",true,false):
		if layer.visible:
			layers.append(layer)
	for layer in layers:
		layer.visible = false
	var blank := await shot()
	var wide: int = root.size.x
	var masks := {}
	for layer in layers:
		layer.visible = true
		if layer==game.front.get_parent():
			game.front.self_modulate.a = 1
		var data := await shot()
		layer.visible = false
		var mask := PackedByteArray()
		mask.resize(data.size()/3)
		var count := 0
		for i in mask.size():
			var k := i*3
			if absi(data[k]-blank[k])+absi(data[k+1]-blank[k+1])+absi(data[k+2]-blank[k+2])>36:
				mask[i] = 1
				count += 1
		if count>40:
			masks[layer] = mask
	for layer in layers:
		layer.visible = true
	paused = was
	t.process_mode = awake[0]
	game.front.process_mode = awake[1]
	var names := masks.keys().map(func(l): return "%s/%s %s" % [l.get_parent().name,l.name,l.get_children().map(func(c): return c.get_script().resource_path.get_file() if c.get_script() else str(c.name)).slice(0,4)])
	print("OVERLAP pads %s" % [t.pads.map(func(p): return p.text)])
	print("OVERLAP == %s mode=%s layers=%s" % [state,mode,names])
	var mine = game.front.get_parent()
	for a in masks:
		for b in masks:
			if a.get_index()>=b.get_index() and a.get_parent()==b.get_parent() or a==b or a.layer>b.layer or (a.layer==b.layer and a.get_instance_id()>b.get_instance_id()):
				continue
			var hit := Rect2()
			var n := 0
			var pads := {}
			for i in masks[a].size():
				if masks[a][i] and masks[b][i]:
					var at := Vector2(i%wide,i/wide)
					hit = Rect2(at,Vector2.ZERO) if n==0 else hit.expand(at)
					n += 1
					if mine in [a,b] and n%7==0:
						for p in t.pads:
							if (t.get_global_transform_with_canvas()*p.at).distance_to(at*root.get_visible_rect().size/Vector2(root.size))<p.r*1.05:
								pads[p.text] = pads.get(p.text,0)+7
			if n>60:
				print("OVERLAP %s: %d px between %s and %s in %s, pads %s" % [state,n,a.get_parent().name+"/"+a.name,b.get_parent().name+"/"+b.name,hit,pads])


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
