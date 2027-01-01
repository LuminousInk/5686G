extends SceneTree

# Test-only physical qualification for the EXISTING Milepost 9 site. The
# prior quest history is validated then staged in a fresh disposable scene.
# The initial approach is a fixture position on the real I-35 ribbon, not a
# claim of a full Brazos road trip. From there only real movement, interaction,
# dialogue and combat methods may advance arrival/guard/release state.
const Talk = preload("res://tests/talker.gd")
const CAMP := Vector3(-14,0,-1190)
const Q := "act1_ranch_scout"
const HISTORY := ["t_followed","pilot_accept","t_met","randy_inspect","randy_reactivate",
	"pilot_tag_found","pilot_clinic","t_lit","t_built","t_640","dealer_unlock","dealer_accept",
	"t_shown","dealer_ledger","dealer_teel","dealer_double","t_named","t_915","scout_unlock",
	"scout_accept","t_hired","scout_register_read"]
var game
var checks := 0
var walked := 0.
var shots := 0
var hits := 0

func _initialize() -> void:
	run.call_deferred()

func admit(ok: bool, message: String) -> bool:
	print("MILEPOST9_PASS " if ok else "MILEPOST9_HOLD ",message)
	if not ok:
		quit(2)
	else:
		checks+=1
	return ok

func distance_xz(a: Vector3,b: Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func ground(at: Vector3) -> Dictionary:
	return game.ray(at+Vector3.UP*15,at-Vector3.UP*15,[game.player.get_rid(),game.car.get_rid()])

func step_toward(goal: Vector3) -> void:
	var offset: Vector3 = goal-game.player.global_position
	offset.y = 0
	var local: Vector3 = game.player.global_basis.inverse()*offset.normalized()
	game.player.move(Vector2(local.x,local.z))

func walk(goal: Vector3, tolerance: float, limit: int) -> bool:
	var previous: Vector3 = game.player.global_position
	for i in limit:
		if game.hp<=0:
			break
		if distance_xz(game.player.global_position,goal)<tolerance:
			game.player.move(Vector2.ZERO)
			for n in 12:
				await physics_frame
			return game.player.is_on_floor()
		step_toward(goal)
		await physics_frame
		var at: Vector3 = game.player.global_position
		walked+=distance_xz(at,previous)
		previous=at
	game.player.move(Vector2.ZERO)
	print("MILEPOST9_WALK_STOP ",game.player.global_position," goal=",goal," hp=",game.hp)
	for i in game.player.get_slide_collision_count():
		print("MILEPOST9_CONTACT ",game.player.get_slide_collision(i).get_collider())
	return false

func aim_at(where: Vector3) -> void:
	var delta: Vector3 = where-game.player.camera.global_position
	game.player.rotation.y = atan2(-delta.x,-delta.z)
	game.player.camera.rotation.x = atan2(delta.y,Vector2(delta.x,delta.z).length())
	game.player.camera.force_update_transform()

func real_use(body: Node3D, label: String, lift: float) -> bool:
	aim_at(body.global_position+Vector3.UP*lift)
	await physics_frame
	var focus: String = game.focus()
	var aimed = game.aim(3.5)
	print("MILEPOST9_USE ",body.name," at=",body.global_position," focus=",focus," aimed=",aimed)
	return aimed==body and focus==label and game.interact()

func win(arena) -> bool:
	var previous: Vector3 = game.player.global_position
	for i in 2400:
		if game.story.has("camp_quiet"):
			game.player.move(Vector2.ZERO)
			return game.hp>0
		if game.hp<=0:
			break
		var eye: Vector3 = game.player.camera.global_position
		var chosen: CharacterBody3D
		var target := Vector3.INF
		var nearest := INF
		for enemy in arena.attackers:
			if not is_instance_valid(enemy) or not game.targets.has(enemy):
				continue
			var spot: Vector3 = enemy.get_child(0).global_position if enemy.get_child_count()>0 else enemy.global_position+Vector3.UP*.8
			if game.ray(eye,spot,[game.player.get_rid()]).get("collider")!=enemy:
				continue
			var gap := eye.distance_to(spot)
			if gap<nearest:
				chosen=enemy
				target=spot
				nearest=gap
		# Approach the existing ring; no position changes after fixture setup.
		if not is_instance_valid(chosen) or nearest>24.:
			step_toward(CAMP+Vector3(0,0,14))
		else:
			game.player.move(Vector2.ZERO)
		if is_instance_valid(chosen) and nearest<38. and game.delay<=0:
			if game.rounds==0:
				game.reload_weapon()
			else:
				aim_at(target)
				await physics_frame
				if is_instance_valid(chosen) and game.targets.has(chosen):
					var hp: int = int(chosen.get_meta("hp",0))
					if game.shoot():
						shots+=1
						await physics_frame
						if not is_instance_valid(chosen) or int(chosen.get_meta("hp",hp))<hp:
							hits+=1
		await physics_frame
		var at: Vector3 = game.player.global_position
		walked+=distance_xz(at,previous)
		previous=at
	game.player.move(Vector2.ZERO)
	print("MILEPOST9_FIGHT_STOP hp=",game.hp," shots=",shots," hits=",hits," at=",game.player.global_position)
	return false

func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not admit(not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/"),"fresh isolated profile"):
		return
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game=zone.get_node("Game")
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode=Node.PROCESS_MODE_DISABLED
	for i in 15:
		await physics_frame
	var story: Story = game.story
	var replay := {"order":HISTORY,"marks":["met_ticket","tag_read","teel_turned"],"regard":{},"read":["outbound_register"],"tracked":Q}
	if not admit(story.valid(replay),"validated disposable prior quest history"):
		return
	story.restore(replay,[])
	if not admit(story.at(Q,"road") and story.at("act1_timetable","road") and story.has("ranch_register_checked") and story.has("teel_double") and not story.has("camp_quiet") and not story.has("gang_freed") and not story.has("convoy_home"),"fixture prior progression only; camp arrival/release untouched"):
		return
	var road = game.corridor.roads[0]
	var start: Vector3 = game.corridor.position+road.at_north(8390.)
	game.player.position=start+Vector3.UP*.1
	game.player.rotation=Vector3.ZERO
	game.player.camera.rotation=Vector3.ZERO
	await game.corridor.refresh(start)
	for i in 90:
		await physics_frame
	var support := ground(start)
	print("MILEPOST9_ROAD_START ",start," support=",support.get("position",Vector3.INF)," body=",support.get("collider"))
	if not admit(game.corridor.active and road.nearby(start-game.corridor.position,0) and not support.is_empty() and support.normal.y>.6 and distance_xz(start,CAMP)>150. and story.at(Q,"road"),"actual native I-35 approach support outside arrival radius"):
		return
	# Initial fixture settlement only; all subsequent XZ motion is through move().
	game.player.position=support.position+Vector3.UP*.004
	for i in 20:
		await physics_frame
	var box: Node3D = game.fixtures.here.get("call_box")
	if not admit(is_instance_valid(box) and story.has("camp_up") and not game.fixtures.here.has("camp_pen"),"existing callbox streamed and pen correctly withheld before clear"):
		return
	var box_at: Vector3 = box.global_position
	var toward := box_at+Vector3(0,0,2.3)
	if not admit(await walk(toward,.32,1700),"physical walk from road to callbox"):
		return
	if not admit(story.at(Q,"camp") and story.order.count("scout_there")==1 and not game.director.sites.live.has("camp"),"real 150m arrival once, actual guard ring not entered"):
		return
	if not admit(await real_use(box,"Use the call box",.75),"real ray and interaction reach existing callbox"):
		return
	for i in 5:
		await process_frame
	if not admit(Talk.says(game,"[Forged order]"),"existing radio release-order option selected through real dialogue"):
		return
	Talk.listen(game)
	game.ticket.close()
	if not admit(story.has("camp_fooled") and not story.has("camp_split") and not story.has("camp_warned") and not story.has("gang_freed") and not story.has("camp_quiet"),"existing callbox changes guards, never releases prisoners remotely"):
		return
	if not admit(await walk(CAMP+Vector3(0,0,84),.6,1000),"physical route crosses real camp encounter threshold"):
		return
	for i in 60:
		if game.director.sites.live.has("camp"):
			break
		await physics_frame
	var arena = game.director.sites.live.get("camp")
	if not admit(is_instance_valid(arena) and arena.attackers.size()==3 and not story.has("camp_quiet") and not game.fixtures.here.has("camp_pen"),"natural guard spawn and real three-guard radio branch; pen still gated"):
		return
	var roster := []
	for enemy in arena.attackers:
		roster.append(enemy.get_meta("enemy",""))
	print("MILEPOST9_CAMP_NATIVE center=",arena.center," guards=",arena.attackers.size()," roster=",roster)
	var order: Node3D = game.fixtures.here.get("camp_order")
	if not admit(is_instance_valid(order) and is_instance_valid(game.people.find("ruth_camp")) and is_instance_valid(game.people.find("dale_camp")) and is_instance_valid(game.people.find("camp3")),"existing work order and three distinct authored prisoners loaded"):
		return
	if not admit(await win(arena),"actual ordinary combat clears existing guard encounter") or not admit(shots>0 and hits>0 and story.has("camp_quiet") and not story.has("gang_freed"),"real damage/clear; prisoners not released yet"):
		return
	for i in 20:
		await physics_frame
	var pen: Node3D = game.fixtures.here.get("camp_pen")
	if not admit(is_instance_valid(pen) and pen.is_inside_tree(),"existing native pen gate becomes interactable only after clear"):
		return
	var pen_at: Vector3 = pen.global_position
	if not admit(await walk(pen_at+Vector3(2.25,0,0),.35,1400),"living player physically reaches pen gate"):
		return
	if not admit(await real_use(pen,"Open the pen",1.0),"real aim and use open the actual pen"):
		return
	if not admit(story.has("gang_freed") and story.at(Q,"report") and story.order.count("scout_free")==1 and not story.has("convoy_home"),"ordinary pen advances existing rescue once, no forced home"):
		return
	game.ticket.close()
	for i in 12:
		await physics_frame
	if not admit(not game.fixtures.here.has("camp_pen") and story.valid(story.snapshot()),"spent pen removed; actual resulting story replay valid"):
		return
	print("MILEPOST9_NATIVE_RESULT PASS checks=",checks," walked=",walked," shots=",shots," hits=",hits," hp=",game.hp,"; staged prior history, no forced arrival/clear/release")
	quit(0)
