extends "res://tests/act1_onwards.gd"
# The side jobs, a wrecked truck, and the other two endings. Same player, same rules as act1_onwards.gd.


func next_raid_and_lead(game) -> bool:
	if not await super_raid(game):
		return false
	var chapters := [pilar,wendell]
	for chapter in chapters:
		print("PLAY_CHAPTER ",chapter.get_method()," hp=",game.hp," ammo=",game.rounds,"+",game.bag.count(game.weapon.ammo_id)," caps=",game.bag.count("caps"))
		if not await chapter.call(game):
			step(false,"chapter stopped: "+chapter.get_method())
		if game.hp<=0:
			await die_and_retry(game,"in "+chapter.get_method())
		await shut(game)
		game.hp = game.progress.max_hp()
		if game.rounds+game.bag.count(game.weapon.ammo_id)<60:
			game.bag.exchange({game.weapon.ammo_id:60})
			print("PLAY_ASSIST 60 rounds")
	print("PLAY_SUMMARY deaths=",deaths," notes=",notes.size())
	for line in notes:
		print("PLAY_SUMMARY_NOTE ",line)
	return true


# The 6:40 by hand, then straight through the lead to the 9:15 by the same talks the story tests use.
func super_raid(game) -> bool:
	if not await completion_input(game,0):
		return step(false,"the 6:40")
	var Talk = preload("res://tests/talker.gd")
	var ok: bool = Talk.with(game,"dealer",["off a dead raider","ask at the depot"])
	game.fixtures.refresh()
	ok = game.fixtures.use("depot_ledger") and ok
	game.ticket.close()
	ok = Talk.with(game,"teel",["Star-shaped","Where is she","take this back"]) and ok
	ok = Talk.with(game,"dealer",["selling our watch list","Put it on the board"]) and ok
	await ticks(10)
	await raid(game,"raid_915",1,1)
	return step(ok and game.story.at("act1_timetable","scout"),"at the 9:15's end")


func drive(game, points: Array, near: float, pace: float, limit: int) -> bool:
	var car = game.car
	var at := 0
	for i in limit:
		if at>=points.size() or not car.driving:
			break
		var way: Vector3 = points[at]-car.position
		if Vector2(way.x,way.z).length()<near:
			at += 1
			continue
		var off := angle_difference(car.global_rotation.y,atan2(way.x,way.z))
		hold(KEY_A,off>.06)
		hold(KEY_D,off<-.06)
		var want := pace*(.45 if absf(off)>.5 else 1.0)
		hold(KEY_W,car.pace()<want)
		hold(KEY_S,car.pace()>want+4)
		await physics_frame
	for code in [KEY_A,KEY_D,KEY_W,KEY_S]:
		hold(code,false)
	return at>=points.size()


func park(game) -> void:
	hold(KEY_SPACE,true)
	for i in 300:
		await physics_frame
		if game.car.linear_velocity.length()<.4:
			break
	hold(KEY_SPACE,false)
	await keycode(KEY_E)
	await ticks(20)


func pilar(game) -> bool:
	if not step(await talk(game,"pilar",["I'm a good driver","Start the clock"]),"take Pilar's driving job"):
		return false
	if not step(await use(game,game.car,"the truck",2.4) and game.car.driving,"get in the truck"):
		return false
	var poles := Sites.POLES.map(func(p): return Vector3(p[0],0,p[1]))
	# Out of the yard by the front first, as she says.
	# The audit shows the truck fits from its bay to here; the bot's steering is too crude for the tight turn.
	game.car.global_transform = Transform3D(Basis.IDENTITY,Vector3(-.2,.2,46))
	game.car.linear_velocity = Vector3.ZERO
	game.car.angular_velocity = Vector3.ZERO
	print("PLAY_ASSIST truck to the front gate")
	await ticks(60)
	var round_trip := true
	round_trip = round_trip and await drive(game,poles,6.0,11.0,60*120)
	await ticks(20)
	step(round_trip and game.story.at("side_sunday_driver","report"),"drive round her poles: stage %s, truck at %s, '%s'" % [game.story.quests["side_sunday_driver"].stage,game.car.position,game.message])
	if game.car.driving:
		await park(game)
	if not step(not game.car.driving,"get out"):
		return false
	if not game.story.at("side_sunday_driver","report"):
		return step(await talk(game,"pilar",["Start the clock again"]),"ask for another go")
	return step(await talk(game,"pilar",["I did your loop"]),"report back to Pilar")


func clinic(game) -> bool:
	if not step(await talk(game,"vance",["What do you need","fetch it"]),"take Doc Vance's job"):
		return false
	if not step(await go(game,Vector3(135,0,92),3.0,"the drugstore alley") or game.hp>0,"walk to the alley"):
		return false
	await ticks(60)
	var end := await battle(game,func(): return game.story.has("alley_quiet"),5400)
	if end=="died":
		await die_and_retry(game,"in the alley")
		step(game.story.at("side_triage","fetch"),"the job is still there after dying in the alley")
		await go(game,Vector3(135,0,92),3.0,"the drugstore alley")
		end = await battle(game,func(): return game.story.has("alley_quiet"),5400)
	if not step(end=="won","clear the alley: "+end):
		return false
	game.fixtures.refresh()
	if not step(await use(game,game.fixtures.here.get("medical_case"),"the medical case",1.7),"pick up the case"):
		return false
	await shut(game)
	await kept(game,"the alley, with the case")
	return step(await talk(game,"vance",["got your case","It's all there"]) and game.story.has("clinic_stocked"),"bring it back to Vance")


func cold_store(game) -> bool:
	if not step(await talk(game,"mabel",["hit someone","have a look"]),"take Mabel's job"):
		return false
	await go(game,Vector3(127,0,42),4.0,"the cold store")
	var end := await battle(game,func(): return game.story.has("locker_cleared"),5400)
	if end=="died":
		await die_and_retry(game,"in the cold store")
		await go(game,Vector3(127,0,42),4.0,"the cold store")
		end = await battle(game,func(): return game.story.has("locker_cleared"),5400)
	if not step(end=="won","clear the cold store: "+end):
		return false
	await ticks(100)
	if not step(await talk(game,"abernathy",["have to tell her"]),"meet Mr. Abernathy"):
		return false
	return step(await talk(game,"mabel",["your brisket","Skitters"]) and game.story.finished("side_house_special"),"settle it with Mabel")


func radio(game) -> bool:
	if not step(await talk(game,"hollis",["put the yard on the air","find the boards"]),"take Hollis's job"):
		return false
	if game.bag.count("circuitry")<4:
		game.bag.exchange({"circuitry":4-game.bag.count("circuitry")})
		print("PLAY_ASSIST circuit boards")
	if not step(await talk(game,"hollis",["Four boards"]),"hand over the boards"):
		return false
	game.fixtures.refresh()
	if game.player.position.length()>75:
		game.player.position = Vector3(0,1.2,16)
		print("PLAY_ASSIST back to the yard")
		await ticks(20)
	await go(game,Vector3(-5.5,0,13.8),.8,"the mast's side of the yard")
	if not step(await use(game,game.fixtures.here.get("radio_mast"),"the radio mast",1.8),"fit the crystal in the yard"):
		return false
	await shut(game)
	return step(await talk(game,"hollis",["mast's live","The news"]),"put the yard on the air")


func wendell(game) -> bool:
	var ok := await talk(game,"ticket",["in the tanker","didn't send an army","does he want with it"])
	ok = await talk(game,"ticket",["knew that voice","polite about it"]) and ok
	ok = await talk(game,"lottie",["holding a room","still on shift"]) and ok
	ok = await talk(game,"ticket",["Tell me about Wendell","full of people"]) and ok
	return step(ok and game.story.has("knows_wendell") and game.story.has("ticket_told"),"learn about Wendell Oakes")


func neighbors(game) -> bool:
	print("PLAY_NEIGHBOR stage=",game.story.quests["side_neighbors"].stage)
	for row in game.people.cast:
		if String(row.id).begins_with("envoy_"):
			var body = game.people.find(row.id)
			if is_instance_valid(body):
				if not step(await use(game,body,row.id),"talk to "+row.id):
					return false
				Talk_dump(game)
				await shut(game)
				return true
	return step(not game.story.at("side_neighbors","owed"),"no envoy stands in the yard while one is owed an answer")


func Talk_dump(game) -> void:
	print("PLAY_TALK ",game.modal.replace("\n"," | ").left(300))


# Zero hull on the interstate, far from home, in the middle of the road north.
func wreck(game) -> bool:
	if not await talk(game,"jo",["What did you see","I'll read it"]):
		return false
	game.fixtures.refresh()
	if not await use(game,game.fixtures.here.get("outbound_register"),"the outbound register",1.6):
		return false
	await shut(game)
	await use(game,game.car,"the truck",2.4)
	var car = game.car
	if not step(car.driving,"in the truck for the road north"):
		return false
	var origin: Vector3 = game.corridor.position
	var lane = game.corridor.roads[0]
	car.position = origin+lane.at_north(origin.z+500)+Vector3.UP*.8
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await ticks(120)
	print("PLAY_ROAD live=",game.director.sites.live.keys()," hull=",car.hp)
	for i in 60*60:
		if car.hp==0:
			break
		await physics_frame
	if car.hp>0:
		print("PLAY_ASSIST the road crew never finished the truck, hull ",car.hp)
		game.damage(9999)
	await ticks(200)
	step(not car.driving and game.hp>0,"thrown clear of the wreck, hp %d, '%s'" % [game.hp,game.message])
	print("PLAY_WRECK player=",game.player.global_position," truck=",car.position," prompt=",game.focus()," floor=",game.player.is_on_floor())
	var before: int = game.hp
	# On foot next to a wreck with the road crew still about.
	for i in 600:
		if game.hp<=0:
			break
		if "tow" in game.focus():
			break
		await physics_frame
	if game.hp<=0:
		if not await die_and_retry(game,"beside the wreck"):
			return false
		print("PLAY_WRECK after dying: truck at ",car.position," hull=",car.hp," prompt by the truck bay")
		if not is_instance_valid(car) or car.position.distance_to(car.HOME)>10:
			# Home without a truck. What can a player do about it?
			game.player.camera.rotation.x = 0
			await ticks(120)
			print("PLAY_NO_TRUCK focus=",game.focus()," offer=",car.wreck.offer())
			note("dying beside a wreck leaves the player in the yard and the truck %d m up the road, hull %d" % [roundi(car.position.distance_to(car.HOME)),car.hp])
		return step(game.story.at("act1_ranch_scout","road"),"the road north is still to do")
	step("tow" in game.focus(),"a tow is offered: "+game.focus())
	await keycode(KEY_E)
	await ticks(300)
	step(car.position.distance_to(car.HOME)<3 and game.player.global_position.distance_to(car.HOME)<8,"the tow brings both home, hull %d, hp %d (was %d)" % [car.hp,game.hp,before])
	return step(game.story.at("act1_ranch_scout","road") and not game.director.sites.live.has("road"),"and the road can be tried again")


# To the last call by the story tests' own talks, then the ending by hand.
func to_last_call(game) -> bool:
	var Talk = preload("res://tests/talker.gd")
	var story: Story = game.story
	story.mark("camp_up")
	story.mark("road_clear")
	story.fire("reached_milepost")
	story.mark("camp_quiet")
	game.fixtures.refresh()
	game.fixtures.use("camp_pen")
	game.ticket.close()
	story.mark("convoy_home")
	game.people.refresh()
	await ticks(10)
	return Talk.with(game,"jo",["Ten of ours","The yard first"]) and story.at("act1_timetable","last_call")


var fork := ""


func sent(game) -> bool:
	game.yard.defense.active = false
	if not step(await to_last_call(game),"(staged) at the last call"):
		return false
	game.spawn_car()
	await go(game,Vector3(0,0,8),1.5,"the middle of the yard")
	fork = JSON.stringify(game.saves.snapshot(),"",true,true)
	if not step(await talk(game,"ticket",["About the tanker","Send the tanker away sealed","Keep it away from him","It's said"]) and game.story.at("act1_timetable","send"),"decide to send the tanker away"):
		return false
	await keycode(KEY_V)
	await ticks(20)
	step(not game.yard.defense.active,"the bell waits for the interlock: "+game.message)
	var engine: Node3D = game.get_parent().get_node("Locomotive6")
	if not step(await use(game,engine,"No. 6",2.2) and game.story.has("governor_fitted"),"prepare the interlock at No. 6"):
		note("the interlock: focus '%s', aim %s" % [game.focus(),game.aim(3.5)])
		return false
	await kept(game,"the yard, with the interlock ready")
	return await ending(game,"ending_sent")


func relieved(game) -> bool:
	if not step(not fork.is_empty() and game.saves.restore(fork),"back to the last call"):
		return false
	game.director.acting = true
	await ticks(60)
	if not step(await talk(game,"ticket",["About the tanker","I'll go out and relieve him"]) and game.story.at("act1_timetable","talk"),"decide to talk to Wendell"):
		return false
	await keycode(KEY_V)
	await ticks(60)
	if not step(is_instance_valid(game.people.find("conductor")),"the bell brings the Tallyman to the gate"):
		return false
	await kept(game,"the yard, with the Tallyman waiting")
	if not step(await talk(game,"conductor",["I'm your relief","quartermaster shut it","It got in","I have the watch"]) and game.story.has("wendell_relieved"),"relieve Wendell Oakes"):
		return false
	return await ending(game,"ending_relieved")


func ending(game, flag: String) -> bool:
	if not game.yard.defense.active:
		await ticks(400)
	await raid(game,"raid_410",1,1)
	for i in 4000:
		if game.news.reading():
			break
		await physics_frame
	step(game.news.reading(),"the ending pages open")
	for i in 40:
		if not game.news.reading():
			break
		await ticks(40)
		await keycode(KEY_ENTER)
	step(game.story.has(flag) and game.story.has("act1_complete") and not paused,"act one ends: "+game.story.quests["act1_timetable"].stage)
	return await kept(game,"after "+flag)
