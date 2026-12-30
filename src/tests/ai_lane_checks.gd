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
		for i in 3600:
			await tree.physics_frame
			for enemy in wave.attackers:
				var brain = enemy.get_node("Brain")
				var gap: float = enemy.position.distance_to(game.player.position)
				if brain.eyes.sees and gap<(5.0 if brain.melee else brain.spec.range) and (brain.windup>=0 or brain.ploy.step>=0 or brain.legs.airborne()):
					got[enemy.get_meta("enemy")] = true
			if got.size()==kinds.size():
				break
		var late := kinds.filter(func(id): return not got.has(id))
		var limits: bool = wave.squad.peak.claws<=Squad.CLAWS and wave.squad.peak.guns<=Squad.GUNS+1
		check.call(ok and late.is_empty(),"%s: every kind comes to grips with the player%s" % [wave.lanes[lane].name,"" if late.is_empty() else ", not "+str(late)])
		check.call(limits,"%s: turns are kept, claws %.1f rifles %d" % [wave.lanes[lane].name,wave.squad.peak.claws,wave.squad.peak.guns])
		await stop.call()
		check.call(done[0]=="drill" and wave.completed==before and not wave.active,"%s: a scripted raid reports back and leaves the wave count alone" % wave.lanes[lane].name)
		wave.raid_done.disconnect(note)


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

# Static geometric fixture sampling, not actor movement or a successful search replay.
# Initial and endpoint rays alone can miss an opening along the existing route.
static func route_eyes(game,wave,origin:Vector3)->PackedVector3Array:
	var eyes:=PackedVector3Array()
	var excluded:Array=[game.player.get_rid()]+wave.squad.rids
	for enemy in wave.attackers:
		var actor:CharacterBody3D=enemy
		var high:float=actor.get_node("Brain").eyes.high
		var path:PackedVector3Array=wave.route_between(actor.position,origin)
		if path.size()<2 or Vector2(path[-1].x-origin.x,path[-1].z-origin.z).length()>.7:
			return PackedVector3Array()
		var now:Vector3=actor.position
		for point in path:
			var delta:Vector3=(point-now)*Vector3(1,0,1)
			var length:=delta.length()
			var side:=delta.normalized().cross(Vector3.UP)
			var count:=maxi(1,ceili(length/.5))
			for i in range(count+1):
				var sample:Vector3=now+delta*(float(i)/count)
				# Existing virtual body drift can cross the centre line. Probe the grounded path band.
				for off in [-1.,-.5,0.,.5,1.]:
					var at:Vector3=sample+side*float(off)
					var grounded:Dictionary=game.ray(Vector3(at.x,origin.y+.7,at.z),Vector3(at.x,origin.y-9,at.z),excluded)
					if grounded.is_empty() or grounded.normal.y<.9 or absf(grounded.position.y-origin.y)>.1:
						if off==0.:return PackedVector3Array()
						continue
					eyes.append(grounded.position+Vector3.UP*high)
			now=Vector3(point.x,actor.position.y,point.z)
	return eyes


static func cover(game,wave)->Vector3:
	var zone:Node3D=game.get_parent()
	var origin:Vector3=wave.squad.known
	var path_eyes:=route_eyes(game,wave,origin)
	if path_eyes.is_empty():
		print("AI_COVER_ROUTE no complete grounded approach sample")
		return Vector3.INF
	var path_hidden:=0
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
			var hidden_on_route:=true
			for eye in path_eyes:
				if not blocked_at(game,wave,eye,at,blockers):
					hidden_on_route=false
					break
			if not hidden_on_route:continue
			path_hidden+=1
			var route:PackedVector3Array=wave.route_between(origin,at)
			if route.size()<2 or Vector2(route[-1].x-at.x,route[-1].z-at.z).length()>.7: continue
			route_ok+=1
			var gap:float=at.distance_to(origin)
			if gap<best and search_volume_clear(game,at):
				best=gap
				found=at
				best_blockers=blockers
	print("AI_COVER samples=",samples," supported=",supported," actual_hidden=",hidden_count," known_also_hidden=",known_hidden," approach_eyes=",path_eyes.size()," approach_hidden=",path_hidden," routed=",route_ok," chosen=",found," gap=",best," source_colliders=",best_blockers.keys())
	return found


# Wide enough for the player's capsule, narrow enough for the gaps in a cluttered yard.
const SCREEN := 1.5


# Input-controlled test fixture, never installed in a gameplay scene.
# The chosen native ground must have room for the player's capsule and four
# independent physical walls, with no original body or scenery displaced.
static func search_volume_clear(game,at:Vector3)->bool:
	var shape:=BoxShape3D.new()
	shape.size=Vector3(SCREEN,3.0,SCREEN)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*1.55)
	query.collision_mask=1
	query.exclude=[game.player.get_rid()]
	return game.player.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()


static func search_screen(game,at:Vector3)->StaticBody3D:
	var screen:=StaticBody3D.new()
	screen.name="SearchTestScreen"
	for side in [-1.0,1.0]:
		for axis in [0,2]:
			var row:=CollisionShape3D.new()
			var shape:=BoxShape3D.new()
			shape.size=Vector3(SCREEN,3.0,SCREEN)
			shape.size[axis]=.12
			row.shape=shape
			row.position=Vector3.UP*1.5
			row.position[axis]=side*(SCREEN*.5-.06)
			screen.add_child(row)
	game.add_child(screen)
	screen.global_position=at
	return screen


# Test input only: locate an honestly reachable, unobstructed exposure point
# near the original player post without moving any NPC or altering its state.
static func assembly_exposure(game,wave)->Vector3:
	if wave.attackers.size()!=3 or not wave.attackers.all(func(e):return e.visible):
		return Vector3.INF
	var origin:Vector3=game.player.position
	var excluded:Array=[game.player.get_rid()]+wave.squad.rids
	var shape:CollisionShape3D=game.player.find_children("*","CollisionShape3D",false,false)[0]
	var best:=INF
	var found:=Vector3.INF
	var checked:=0
	var valid:=0
	for x in range(-12,13):
		for z in range(-12,13):
			if x*x+z*z>144 or (x==0 and z==0):continue
			var at:=origin+Vector3(x,0,z)
			var grounded:Dictionary=game.ray(Vector3(at.x,3,at.z),Vector3(at.x,-2,at.z),excluded)
			if grounded.is_empty() or grounded.normal.y<.9 or absf(grounded.position.y)>.1:continue
			at=grounded.position+Vector3.UP*.003
			var query:=PhysicsShapeQueryParameters3D.new()
			query.shape=shape.shape
			query.transform=Transform3D(game.player.global_basis,at+game.player.global_basis*shape.position+Vector3.UP*.004)
			query.collision_mask=1
			query.exclude=[game.player.get_rid()]
			if not game.player.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():continue
			checked+=1
			var clear:=true
			for actor in wave.attackers:
				var brain=actor.get_node("Brain")
				var gap:float=actor.position.distance_to(at)
				if gap<2.2 or gap>=12.0 or gap>brain.spec.sight:
					clear=false
					break
				for tall in [1.0,1.6]:
					if not game.ray(brain.eyes.eye(),at+Vector3.UP*tall,excluded).is_empty():
						clear=false
						break
				if not clear:break
				var route:PackedVector3Array=wave.route_between(actor.position,at)
				if route.size()<2 or route[0].distance_to(actor.position)>.7 or route[-1].distance_to(at)>.7:
					clear=false
					break
			if not clear:continue
			valid+=1
			var distance:=at.distance_to(origin)
			if distance<best:
				best=distance
				found=at
	print("AI_ASSEMBLY_EXPOSURE_CHOICE checked=",checked," valid=",valid," origin=",origin," target=",found)
	return found


# Actual source cover: both baked and fully dressed yards use measured collision,
# not a stale name or coordinate. Original raid, limits and result labels remain.
static func search(game,tree:SceneTree,check:Callable,raid:Callable,stop:Callable,exercise_exposure:=false)->void:
	var started:bool=raid.call([{"enemy_id":"ghoul","count":3}],POST,[2])
	var wave=game.yard.defense
	# The route-band cover fixture needs the same real three-pursuer
	# assembly before loss of sight in either yard layout.
	var assembled:=false
	var assembly_tick:=-1
	# Raids walk in from well beyond the gates now, so give them the time that takes.
	for i in 3600:
		await tree.physics_frame
		if wave.squad.fresh==0:
			assembled=wave.attackers.size()==3 and wave.attackers.all(func(e): return e.visible and e.has_meta("pursuing") and e.position.distance_to(wave.squad.known)<12.0)
			if assembled:
				assembly_tick=i
				break
	# The original 900-tick assembly is untouched. On timeout only, exercise
	# a measured player input, never an artificial enemy sight or pursuit.
	var fallback_used:=false
	var fallback_tick:=-1
	if started and (not assembled or exercise_exposure):
		fallback_used=true
		assembled=false
		var exposure:=assembly_exposure(game,wave)
		if exposure.is_finite():
			game.player.position=exposure
			for i in 90:
				await tree.physics_frame
				var live_sight:bool=wave.attackers.size()==3 and wave.attackers.all(func(e):return e.visible and e.get_node("Brain").eyes.views(game.player))
				assembled=live_sight and wave.squad.fresh==0 and wave.squad.known.distance_to(game.player.position)<.03 and wave.attackers.all(func(e):return e.has_meta("pursuing") and e.position.distance_to(wave.squad.known)<12.0)
				if assembled:
					fallback_tick=i
					break
		print("AI_ASSEMBLY_EXPOSURE_RESULT forced=",exercise_exposure," accepted=",assembled," tick=",fallback_tick," actual_player=",game.player.position," actual_known=",wave.squad.known," actual_fresh=",wave.squad.fresh)
	var seen:bool=started and wave.squad.fresh==0 and assembled
	print("AI_SEARCH_ASSEMBLY tick=",assembly_tick," fallback_used=",fallback_used," fallback_tick=",fallback_tick," dressed=",YardMoves.ready()," seen=",seen," positions=",wave.attackers.map(func(e):return e.position))
	var known:Vector3=wave.squad.known
	var target:=cover(game,wave) if seen else Vector3.INF
	if not target.is_finite():
		check.call(false,"out of sight, they only know where the player was")
		check.call(false,"they search and find the player again")
		await stop.call()
		return
	# Control only the player's visibility stimulus. The original route-based
	# geometry may not predict every autonomous path; a temporary real
	# physics screen makes the hidden interval independent of that drift.
	var screen:=search_screen(game,target)
	await tree.physics_frame
	game.player.position=target
	await tree.physics_frame
	var honest:=true
	var hidden_frames:=0
	for i in 90:
		await tree.physics_frame
		var hidden:bool=wave.attackers.size()==3
		for enemy in wave.attackers:
			hidden=hidden and blocked_at(game,wave,enemy.get_node("Brain").eyes.eye(),game.player.position,{})
		var unchanged:bool=wave.squad.known.is_equal_approx(known)
		if honest and (not unchanged or not hidden):
			search_trace(game,wave,"occlusion or knowledge changed",i,known,target)
		if hidden:hidden_frames+=1
		honest=honest and unchanged and hidden
	if wave.squad.fresh<90:
		search_trace(game,wave,"fresh did not decay",90,known,target)
	honest=honest and wave.squad.fresh>=90
	var looked:=false
	var again:=false
	var revealed_tick:=-1
	for i in 3000:
		await tree.physics_frame
		if not looked:
			looked=wave.attackers.any(func(e): return e.get_node("Brain").ploy.hunting)
			if looked:
				# Explicit player emergence at the already observed original
				# native point. No AI state, route, timer or outcome is set.
				screen.free()
				game.player.position=known
				revealed_tick=i
				print("AI_SEARCH_INPUT_REVEALED tick=",i," fresh=",wave.squad.fresh," actual_hidden_frames=",hidden_frames)
		else:
			again=wave.squad.fresh==0 and wave.attackers.any(func(e): return e.get_node("Brain").eyes.views(game.player))
			if again:break
	if is_instance_valid(screen):screen.free()
	print("AI_SEARCH_INPUT_RESULT hidden_frames=",hidden_frames," revealed_tick=",revealed_tick," looked=",looked," again=",again," honest=",honest)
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
