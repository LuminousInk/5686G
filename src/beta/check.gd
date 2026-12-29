extends RefCounted

var failed := 0


func expect(value, description):
	print("PASS " if value else "FAIL ",description)
	if not value:
		failed+=1


func capture(host,id):
	await RenderingServer.frame_post_draw
	var frame = host.get_viewport().get_texture().get_image()
	expect(frame.save_png(OS.get_executable_path().get_base_dir()+"/"+id+".png")==OK,id)


func press(host,code):
	var event := InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	host.get_viewport().push_input(event)
	event.pressed=false
	host.get_viewport().push_input(event)


func run(host, render):
	var tree = host.get_tree()
	await tree.process_frame
	if render:
		await capture(host,"menu")
	# The title comes first now; the travel desk is one choice in.
	var front = host.menu.front_page
	expect(front.rows().any(func(row): return row[1]=="new"),"title offers a new story")
	press(host,KEY_DOWN)
	expect(front.at==1,"title browse")
	front.at = front.rows().find_custom(func(row): return row[1]=="explore")
	front.act()
	host.menu.selected = 0
	press(host,KEY_F9)
	expect("destination" in host.menu.hint,"load guidance")
	var click := InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=host.menu.size*.5+(Vector2(257,608)-Vector2(640,360))*host.menu.ratio()
	host.menu.handle(click)
	expect(host.menu.hover==-10,"empty strip is inert")
	press(host,KEY_DOWN)
	expect(host.menu.selected==1,"browse")
	press(host,KEY_UP)
	expect(host.menu.selected==0,"return")
	var photos: bool = render and "--cities" in OS.get_cmdline_user_args()
	var stops: Array = [1,2,3,4,5] if photos else [0,1,2,3,4,5,0]
	if photos and "--dallas" in OS.get_cmdline_user_args():
		stops=[5]
	for index in stops:
		if host.game:
			press(host,KEY_F1)
			expect(host.menu.opened and tree.paused,"pause")
		await host.launch(index)
		var g = host.game
		g.saves.slot="user://test-flight.json"
		expect(host.current==index and not tree.paused and not host.loading_world(g.corridor) and not g.corridor.sectors.failed,"arrival "+host.menu.STOPS[index][1])
		if render:
			for frame in 12:
				await tree.process_frame
			await capture(host,host.IDS[index] if photos else "game")
			await tree.process_frame
			if photos and index==1:
				press(host,KEY_F3)
				await tree.process_frame
				await capture(host,"journal")
				await tree.process_frame
				press(host,KEY_F3)
			if photos:
				continue
			break
		for frame in 60:
			await tree.physics_frame
		var p = g.player
		var from = p.position
		p.move(Vector2.UP)
		for frame in 40:
			await tree.physics_frame
		p.move(Vector2.ZERO)
		print("Walk ",from," -> ",p.position)
		expect(p.is_on_floor() and p.position.z<from.z-1,"walk")
		if index==0:
			press(host,KEY_F2)
			expect(host.guide.track==1,"supply marker")
			host.guide.track=0
			press(host,KEY_ESCAPE)
			press(host,KEY_ESCAPE)
			expect(not tree.paused and not host.menu.opened,"resume")
			expect(g.shoot() and g.reload_weapon(),"shoot and reload")
			expect(g.audio.unresolved.is_empty(),"audio")
		if index!=0:
			var id = host.IDS[index]
			var box = host.mail.boxes[id]
			# Walk to the front of the cabinet along the public approach.
			var stop:Vector3=box.global_position+Vector3.BACK*1.65
			for step in 295:
				var delta:Vector3=stop-p.position
				if Vector2(delta.x,delta.z).length()<.12:
					break
				p.move(Vector2(delta.x,delta.z))
				await tree.physics_frame
			p.move(Vector2.ZERO)
			p.camera.look_at(box.global_position+Vector3.UP*.66)
			var before:int=g.bag.count("caps")
			press(host,KEY_E)
			print(id," box ",box.global_position," player ",p.global_position)
			expect(host.mail.mail_open and host.mail.recovered(id),"read "+id)
			press(host,KEY_RIGHT)
			press(host,KEY_LEFT)
			expect(tree.paused and host.mail.ledger.visible and host.mail.ROUTE.keys()[host.mail.ledger.page]==id,"journal navigation")
			press(host,KEY_ESCAPE)
			host.mail.read_mail()
			host.mail.close_mail()
			expect(g.bag.count("caps")==before+(60 if index==5 else 10),"single payment")
		var hp = g.hp
		expect(g.saves.save_game(),"save")
		g.hp=1
		expect(g.saves.load_game() and g.hp==hp,"load")
		if index!=0:
			expect(not tree.paused and host.mail.recovered(host.IDS[index]),"dispatch persisted")
			press(host,KEY_F3)
			expect(host.mail.ledger.visible and host.mail.count()==index,"journal restored")
			press(host,KEY_F3)
	if not render and not failed:
		expect(host.game.yard.defense.start_wave(),"start raid")
		for frame in 25:
			await tree.physics_frame
		expect(host.game.yard.defense.active,"raid active")
	print("BETA CHECK failed=",failed)
	await tree.process_frame
	tree.quit(1 if failed else 0)
