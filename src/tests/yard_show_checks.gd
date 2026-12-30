extends RefCounted
# The finished yard is a legal yard, keeps off the player's own save, and the board can be worked without a mouse.


static func run(game, check: Callable) -> void:
	var plots = game.plots
	var slot: String = game.saves.slot
	YardShow.raise(game)
	check.call(game.saves.slot!=slot and FileAccess.file_exists(game.saves.slot),"the built-up yard keeps a save of its own")
	game.saves.slot = slot
	DirAccess.remove_absolute(ProjectSettings.globalize_path(YardShow.SLOT))
	check.call(plots.sites.all(func(site): return site.building and site.tier==3),"every plot and wall is finished")
	check.call(plots.power.dark.is_empty() and plots.power.used()<=plots.power.supply,"the finished yard has the power it needs, %d of %d" % [plots.power.used(),plots.power.supply])
	var rows = JSON.parse_string(JSON.stringify(plots.snapshot()))
	check.call(PlotRows.valid(plots,rows),"the finished yard could have been built by hand: no rivals and no doubles")
	check.call(range(plots.sites.size()).all(func(i): return plots.crew.need(i)==0 or not plots.sites[i].crew.is_empty()),"every finished building has somebody in it")
	await nests(game,check)
	# Pulling one down says what comes back before it does it.
	plots.desk.open(0)
	plots.desk.input_key(KEY_X)
	var page: Dictionary = PlotPage.build(game,0)
	check.call(plots.desk.sure and plots.sites[0].building!="" and page.detail.stats[0][0]=="You get back" and page.detail.stats.size()>1,"pulling down asks first and shows the refund")
	plots.desk.close()
	game.overview.toggle()
	await game.get_tree().process_frame
	var board: PlotBoard = game.overview.board
	board.spots = plots.sites.map(func(_site): return Vector2.ZERO)
	for i in plots.sites.size():
		board.spots[i] = Vector2(plots.place(i).origin.x,plots.place(i).origin.z)*8
	var seen := {}
	board.at = 0
	for n in 60:
		board.input_key([KEY_LEFT,KEY_DOWN,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_UP][n%7] if n<42 else [KEY_RIGHT,KEY_DOWN,KEY_LEFT][n%3])
		seen[board.at] = true
	board.input_key(KEY_ENTER)
	check.call(seen.size()>=6 and plots.desk.screen=="plot" and plots.desk.at==board.at,"arrow keys walk the map and Enter opens a plot (%d reached)" % seen.size())
	plots.desk.from_map = false
	plots.desk.close()
	if game.overview.visible:
		game.overview.toggle()


# The two nests: manned, clear to shoot from, climbed from the ground and back, and gone with the wall that put them up.
static func nests(game, check: Callable) -> void:
	var plots = game.plots
	var tree: SceneTree = game.get_tree()
	await tree.physics_frame
	await tree.physics_frame
	if not YardMoves.ready():
		var count := 0
		var before_cursor: int = plots.desk.cursor
		var before_sure: bool = plots.desk.sure
		plots.desk.cursor = 0
		plots.desk.sure = false
		for i in plots.sites.size():
			var plot: Dictionary = plots.plan.plots[i]
			if not YardNests.NESTS.has(plot.name):
				continue
			count += 1
			check.call(plots.sites[i].building=="battlement" and plots.sites[i].tier==3 and is_instance_valid(plots.bodies[i]),"original wall remains built on %s" % plot.name)
			check.call(YardNests.of(plot).is_empty() and not plots.guards.has_node("Nest%d" % i),"optional nest absent on %s without full freight" % plot.name)
			var before_tier: int = plots.sites[i].tier
			for tier: int in [1,2]:
				plots.sites[i].tier = tier
				var page := PlotPage.standing(game,i,plot.name,["Esc","Back"])
				var copy: String = page.detail.text
				check.call("Next:" in copy and not YardNests.NESTS[plot.name].name in copy,"ordinary tier %d upgrade text does not advertise missing nest on %s" % [tier,plot.name])
			plots.sites[i].tier = before_tier
		check.call(count==2,"both authored wall identifiers remain present")
		check.call(not plots.guards.find_children("*","StaticBody3D",true,false).any(func(node): return node.has_meta("climb")),"no optional nest climb markers without full freight")
		plots.desk.cursor = before_cursor
		plots.desk.sure = before_sure
		return
	var home: Vector3 = game.player.position
	var space: PhysicsDirectSpaceState3D = game.get_parent().get_world_3d().direct_space_state
	for i in plots.sites.size():
		var row := YardNests.of(plots.plan.plots[i])
		if row.is_empty():
			continue
		var nest: Node = plots.guards.get_node_or_null("Nest%d" % i)
		var post: Vector3 = row.at+row.post
		var sniper: Array = plots.guards.rows.filter(func(guard): return guard.body.position.distance_to(post)<.1)
		check.call(nest!=null and sniper.size()==1,"the %s has its marksman" % row.name)
		if ResourceLoader.exists(PlotGuards.RIFLE,"PackedScene") and sniper:
			check.call(not sniper[0].body.find_children("*","BoneAttachment3D",true,false).is_empty(),"the %s marksman holds a rifle" % row.name)
		if not nest:
			continue
		# Out over the parapet at a raider's chest on the road that nest watches.
		var road := Vector3(0,1.2,46) if row.at.y>8 else Vector3(62,1.2,0)
		check.call(space.intersect_ray(PhysicsRayQueryParameters3D.create(post+Vector3.UP*1.5,road)).is_empty(),"the %s sees its road" % row.name)
		for up in [true,false]:
			var hold: Node3D = nest.get_children().filter(func(node): return node.has_meta("climb") and node.get_meta("up")==up)[0]
			var from: Vector3 = row.foot if up else row.at+row.land
			var eye := from+Vector3.UP*1.6
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,hold.global_position,0xffffffff,[game.player.get_rid()]))
			check.call(hit.get("collider")==hold and eye.distance_to(hold.global_position)<3.5,"the %s ladder is in reach going %s" % [row.name,"up" if up else "down"])
			YardNests.climb(game,hold)
			for n in 30:
				await tree.physics_frame
			var there: Vector3 = hold.get_meta("climb")
			check.call(game.player.position.distance_to(there)<.6,"the %s ladder lands on its feet going %s" % [row.name,"up" if up else "down"])
		plots.sites[i].tier = 1
		plots.refit()
		check.call(not plots.guards.has_node("Nest%d" % i),"the %s comes with the battlements" % row.name)
		plots.sites[i].tier = 3
		plots.refit()
	game.player.position = home
