extends RefCounted

const POST := Vector3(3,.003,14)

# The existing all-lane encounter test uses the original session and helper callbacks.
static func run(game,tree:SceneTree,check:Callable,raid:Callable,stop:Callable)->void:
	var wave = game.yard.defense
	var kinds := ["raider","ghoul","security_bot","skitter","stalker","marauder","dragoon","tyrant","heavy","gandy"]
	for lane in 3:
		var done := [""]
		var note := func(label: String): done[0] = label
		wave.raid_done.connect(note)
		var before: int = wave.completed
		var ok: bool = raid.call(kinds.map(func(id): return {"enemy_id":id,"count":1}),POST,[lane])
		ok = ok and wave.attackers.all(func(e): return e.get_meta("lane")==lane)
		var got := {}
		var observer := {"samples":0,"min_gap":INF,"visible_ticks":0,"seen_ticks":0,"near_seen_ticks":0,"match_ticks":0,"last_frame":-1,"active_rows":0,"targeted_rows":0,"turn_owned_ticks":0,"waiting_ticks":0,"other_prey_ticks":0,"near_without_turn_ticks":0,"max_jam":0,"state_counts":{},"initial_allies":game.allies.size(),"initial_placed":game.yard.placed.size()}
		for i in 3600:
			await tree.physics_frame
			for enemy in wave.attackers:
				var brain = enemy.get_node("Brain")
				var gap: float = enemy.position.distance_to(game.player.position)
				if brain.eyes.sees and gap<(5.0 if brain.melee else brain.spec.range) and (brain.windup>=0 or brain.ploy.step>=0 or brain.legs.airborne()):
					got[enemy.get_meta("enemy")] = true
				if lane==2 and enemy.get_meta("enemy")=="ghoul":
					observer.active_rows+=1
					observer.targeted_rows+=int(game.targets.has(enemy))
					observer.turn_owned_ticks+=int(wave.squad.holders.claws.has(brain))
					observer.waiting_ticks+=int(wave.squad.waiting.has(brain))
					observer.other_prey_ticks+=int(is_instance_valid(brain.eyes.prey) and brain.eyes.prey!=game.player)
					observer.near_without_turn_ticks+=int(brain.eyes.sees and gap<5. and not wave.squad.holders.claws.has(brain))
					observer.max_jam=maxi(observer.max_jam,brain.legs.jam)
					var state_label:String=enemy.get_meta("state","")
					observer.state_counts[state_label]=int(observer.state_counts.get(state_label,0))+1
					observer.min_gap=minf(observer.min_gap,gap)
					observer.visible_ticks+=int(enemy.visible)
					observer.seen_ticks+=int(brain.eyes.sees)
					observer.near_seen_ticks+=int(brain.eyes.sees and gap<5.)
					observer.match_ticks+=int(brain.eyes.sees and gap<5. and (brain.windup>=0 or brain.ploy.step>=0 or brain.legs.airborne()))
					observer.last_frame=i
					if i%300==0 or (observer.match_ticks==1 and brain.eyes.sees and gap<5. and (brain.windup>=0 or brain.ploy.step>=0 or brain.legs.airborne())):
						observer.samples+=1
						observe_ghoul(game,wave,enemy,brain,i)
			if got.size()==kinds.size():
				break
		if lane==2:
			for enemy in wave.attackers:
				if enemy.get_meta("enemy")=="ghoul":
					observe_ghoul(game,wave,enemy,enemy.get_node("Brain"),int(observer.last_frame))
					if not got.has("ghoul"):
						observe_terminal_support(game,wave,enemy)
			observer["got"]=got.has("ghoul")
			observer["engine"]=Engine.get_version_info().string
			print("FRONT_GHOUL_AB_SUMMARY ",JSON.stringify(observer))
		var late := kinds.filter(func(id): return not got.has(id))
		var limits: bool = wave.squad.peak.claws<=Squad.CLAWS and wave.squad.peak.guns<=Squad.GUNS+1
		check.call(ok and late.is_empty(),"%s: every kind comes to grips with the player%s" % [wave.lanes[lane].name,"" if late.is_empty() else ", not "+str(late)])
		check.call(limits,"%s: turns are kept, claws %.1f rifles %d" % [wave.lanes[lane].name,wave.squad.peak.claws,wave.squad.peak.guns])
		await stop.call()
		check.call(done[0]=="drill" and wave.completed==before and not wave.active,"%s: a scripted raid reports back and leaves the wave count alone" % wave.lanes[lane].name)
		wave.raid_done.disconnect(note)

	
# Observer reads the exact existing virtual actor and navigation state; no new ray/path calls, no mutation.
static func observe_ghoul(game,wave,enemy:CharacterBody3D,brain,frame:int)->void:
	var path:PackedVector3Array=enemy.get_meta("path",PackedVector3Array())
	var next:int=int(enemy.get_meta("next",-1))
	var next_point:Variant=path[next] if next>=0 and next<path.size() else null
	var tail:Variant=path[-1] if not path.is_empty() else null
	var eye_target:Variant=str(brain.eyes.prey.get_path()) if is_instance_valid(brain.eyes.prey) else null
	print("FRONT_GHOUL_AB_SAMPLE ",JSON.stringify({
		"frame":frame,"position":enemy.position,"player":game.player.position,
		"gap":enemy.position.distance_to(game.player.position),"state":enemy.get_meta("state",""),
		"visible":enemy.visible,"sees":brain.eyes.sees,"since":brain.eyes.since,"unseen":brain.eyes.unseen,
		"prey":eye_target,"wait":enemy.get_meta("wait",-1),"pursuing":enemy.has_meta("pursuing"),
		"next":next,"path_count":path.size(),"next_point":next_point,"path_tail":tail,
		"goal":brain.legs.goal,"repath":enemy.get_meta("repath",-1),"jam":brain.legs.jam,
		"shove":brain.legs.shove,"rescues":brain.legs.rescues,"loft":brain.legs.loft,
		"action_active":brain.windup>=0 or brain.ploy.step>=0 or brain.legs.airborne(),
		"clock":brain.clock,"nav_iteration":NavigationServer3D.map_get_iteration_id(wave.get_world_3d().navigation_map),
		"squad_tick":wave.squad.now,"squad_fresh":wave.squad.fresh,"squad_known":wave.squad.known,
		"turn_owned":wave.squad.holders.claws.has(brain),"waiting":wave.squad.waiting.get(brain,[]),
		"state_step":brain.ploy.step,"state_left":brain.ploy.left,"state_rest":brain.ploy.rest,
		"actor_targeted":game.targets.has(enemy),"actor_hp":enemy.get_meta("hp",-1),
		"vertical_gap":enemy.position.y-game.player.position.y}))


# Read actual virtual collider only on terminal failing result, after original loop.
static func observe_terminal_support(game,wave,enemy:CharacterBody3D)->void:
	var brain=enemy.get_node("Brain")
	var hits:Array=[]
	for height in [1.0,1.6]:
		var hit:Dictionary=game.ray(brain.eyes.eye(),game.player.position+Vector3.UP*height,wave.squad.rids)
		var body:Node=hit.get("collider")
		hits.append({"height":height,"hit":str(body.get_path()) if is_instance_valid(body) else null,"point":hit.get("position"),"normal":hit.get("normal")})
	print("FRONT_GHOUL_TERMINAL_COLLIDERS ",JSON.stringify(hits))


# Actual occlusion query, not a chosen AI outcome. Both original sight heights must hit a static surface.
static func blocked_at(game,wave,eye:Vector3,target:Vector3,blockers:Dictionary)->bool:
	for tall in [1.0,1.6]:
		var hit:Dictionary=game.ray(eye,target+Vector3.UP*tall,wave.squad.rids+[game.player.get_rid()])
		if hit.is_empty() or not hit.collider is StaticBody3D:
			return false
		# Paper notes are StaticBody3D only because their interaction target
		# is deliberately enlarged around the sheet. That is not architectural
		# cover. Reject the candidate, not the ray or the actual game collider.
		var fixture_id:String=hit.collider.get_meta("fixture","")
		if not fixture_id.is_empty() and game.fixtures.here.get(fixture_id)==hit.collider:
			var fixture:Dictionary=game.fixtures.row_of(fixture_id)
			if not fixture.is_empty() and not fixture.has("model"):
				return false
		blockers[str(hit.collider.get_path())]=true
	return true

static func cover(game,wave)->Vector3:
	var zone:Node3D=game.get_parent()
	var origin:Vector3=wave.squad.known
	var found:=Vector3.INF
	var best:=INF
	var samples:=0
	var supported:=0
	var hidden_count:=0
	var known_hidden:=0
	var route_ok:=0
	var best_blockers:Dictionary={}
	var shape:CollisionShape3D=game.player.find_children("*","CollisionShape3D",false,false)[0]
	for enemy in wave.attackers:
		print("AI_COVER_ACTOR start=",enemy.position," visible=",enemy.visible," eye=",enemy.get_node("Brain").eyes.eye())
	# Fixed one-metre grid of the actual yard, within 24m of last genuine sight.
	# No actor advances, cover is never selected from measured success/failure.
	for x in range(-24,25):
		for z in range(-24,25):
			if x*x+z*z>24*24 or (x==0 and z==0): continue
			var at:=origin+Vector3(x,0,z)
			samples+=1
			var grounded:Dictionary=game.ray(Vector3(at.x,3,at.z),Vector3(at.x,-2,at.z),[game.player.get_rid()]+wave.squad.rids)
			if grounded.is_empty() or grounded.normal.y<.9 or absf(grounded.position.y)>.1: continue
			at=grounded.position+Vector3.UP*.003
			var query:=PhysicsShapeQueryParameters3D.new()
			query.shape=shape.shape
			query.transform=Transform3D(game.player.global_basis,at+game.player.global_basis*shape.position+Vector3.UP*.004)
			query.collision_mask=1
			query.exclude=[game.player.get_rid()]+wave.squad.rids
			if not zone.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): continue
			supported+=1
			var blockers:Dictionary={}
			var hidden:=true
			for enemy in wave.attackers:
				if not blocked_at(game,wave,enemy.get_node("Brain").eyes.eye(),at,blockers):
					hidden=false
					break
			if not hidden: continue
			hidden_count+=1
			# Last-known point itself is also occluded: arrival there is not immediate reacquisition.
			if not blocked_at(game,wave,origin+Vector3.UP*1.5,at,blockers): continue
			known_hidden+=1
			var route:PackedVector3Array=wave.route_between(origin,at)
			if route.size()<2 or Vector2(route[-1].x-at.x,route[-1].z-at.z).length()>.7: continue
			route_ok+=1
			var gap:float=at.distance_to(origin)
			if gap<best:
				best=gap
				found=at
				best_blockers=blockers
	print("AI_COVER samples=",samples," supported=",supported," actual_hidden=",hidden_count," known_also_hidden=",known_hidden," routed=",route_ok," chosen=",found," gap=",best," source_colliders=",best_blockers.keys())
	return found


# Actual source cover: both baked and fully dressed yards use measured collision,
# not a stale name or coordinate. Original raid, limits and result labels remain.
static func search(game,tree:SceneTree,check:Callable,raid:Callable,stop:Callable)->void:
	var started:bool=raid.call([{"enemy_id":"ghoul","count":3}],POST,[2])
	var wave=game.yard.defense
	# In the dressed yard the first glimpse occurs far outside the plaza.
	# Require the actual three pursuers to be present before testing loss of sight.
	var assembled:=false
	for i in 900:
		await tree.physics_frame
		if wave.squad.fresh==0:
			assembled=wave.attackers.size()==3 and wave.attackers.all(func(e): return e.visible and e.has_meta("pursuing") and e.position.distance_to(wave.squad.known)<12.0)
			if not YardMoves.ready() or assembled: break
	var seen:bool=started and wave.squad.fresh==0 and (not YardMoves.ready() or assembled)
	var known:Vector3=wave.squad.known
	var target:=cover(game,wave) if seen else Vector3.INF
	if not target.is_finite():
		check.call(false,"out of sight, they only know where the player was")
		check.call(false,"they search and find the player again")
		await stop.call()
		return
	game.player.position=target
	await tree.physics_frame
	var honest:=true
	for i in 90:
		await tree.physics_frame
		var unchanged:bool=wave.squad.known.is_equal_approx(known)
		if honest and not unchanged:
			search_trace(game,wave,"knowledge changed",i,known,target)
		honest=honest and unchanged
	if wave.squad.fresh<90:
		search_trace(game,wave,"fresh did not decay",90,known,target)
	honest=honest and wave.squad.fresh>=90
	var looked:=false
	var again:=false
	for i in 3000:
		await tree.physics_frame
		looked=looked or wave.attackers.any(func(e): return e.get_node("Brain").ploy.hunting)
		again=looked and wave.squad.fresh==0
		if again: break
	if not looked or not again:
		search_trace(game,wave,"search incomplete",3000,known,target)
		print("AI_SEARCH_ACTUAL_RESULT ",JSON.stringify({"looked":looked,"again":again,"honest":honest}))
	check.call(seen and honest,"out of sight, they only know where the player was")
	check.call(looked and again,"they search and find the player again")
	await stop.call()

# Read-only failure receipt of real combat sight, independent of cover selection.
static func search_trace(game,wave,reason:String,tick:int,known:Vector3,target:Vector3)->void:
	var rows:Array=[]
	for enemy in wave.attackers:
		if not is_instance_valid(enemy):continue
		var brain=enemy.get_node("Brain")
		var eye:Vector3=brain.eyes.eye()
		var rays:Array=[]
		for tall in [1.,1.6]:
			var hit:Dictionary=game.ray(eye,game.player.position+Vector3.UP*tall,wave.squad.rids)
			var c=hit.get("collider")
			rays.append({"height":tall,"collider":str(c.get_path()) if c is Node else str(c),"hit":str(hit.get("position",Vector3.INF))})
		rows.append({"position":str(enemy.position),"eye":str(eye),"sees":brain.eyes.sees,"since":brain.eyes.since,"unseen":brain.eyes.unseen,"hunting":brain.ploy.hunting,"post":str(brain.ploy.post),"goal":str(brain.legs.goal),"path_next":enemy.get_meta("next",-1),"rays":rays})
	print("AI_SEARCH_ACTUAL_FAILURE ",JSON.stringify({"reason":reason,"tick":tick,"old_known":str(known),"known":str(wave.squad.known),"fresh":wave.squad.fresh,"chosen":str(target),"player":str(game.player.position),"actors":rows}))
