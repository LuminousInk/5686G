class_name Legs
extends RefCounted

# Moves one body: along the lane, over the navigation map, sideways against real colliders, or through the air.
const REPATH := 24
const LIFT := .42
var brain
var body: CharacterBody3D
var push := Vector3.ZERO
var goal := Vector3.INF
# A leap in progress: from, to, ticks, high, age.
var jump := {}
var touched: Object
# Progress watch.
var anchor := Vector3.INF
var wanted := 0
var jam := 0
var shove := 0
var detour := 1.0
var rescues := 0
var blind := 0
var fallen := 0.0
# Ground speed now, metres a second, and the tick it was last asked for.
var now := 0.0
var last := -9
# Still above the ground it should stand on.
var loft := false


func _init(owner) -> void:
	brain = owner
	body = brain.actor


# Nobody is at full speed on the first step, nor walks one way while looking another. Heavy bodies take longer.
func ramp(want: float, way: Vector3) -> float:
	var gain := lerpf(13.0,4.5,clampf(brain.bulk,0,1))/60.0
	if brain.clock-last>1:
		now = maxf(0,now-gain*2*(brain.clock-last))
	last = brain.clock
	var facing: float = (-body.basis.z).dot(way.normalized()) if way.length()>.01 else 1.0
	now = move_toward(now,want*clampf(remap(facing,-.2,.75,.12,1),.12,1),gain if want>now else gain*2)
	return now


func airborne() -> bool:
	return not jump.is_empty()


# Ordinary field skirmish ghouls (including the hardened variant) can meet
# tall solid buildings. Keep separate raid/Bell and other actor movement.
func ordinary_skirmish_ghoul() -> bool:
	return brain.spec.archetype=="ghoul" and body.has_meta("skirmish") and is_instance_valid(body.get_meta("skirmish"))


# Walk towards a point over the host's map. True on arrival.
func go(dest: Vector3, pace := 1.0, weave := 0.0, near := .5) -> bool:
	var flat := (dest-body.position)*Vector3(1,0,1)
	if flat.length()<near:
		return true
	var repath := int(body.get_meta("repath",0))-1
	if repath<=0 or goal.distance_to(dest)>2.5 or not body.has_meta("pursuing"):
		body.set_meta("pursuing",true)
		body.set_meta("path",brain.squad.host.route_between(body.position,dest) if brain.squad else PackedVector3Array())
		body.set_meta("next",1)
		goal = dest
		# Everyone thinks on a different tick.
		repath = REPATH+brain.eyes.serial%9
	body.set_meta("repath",repath)
	var path: PackedVector3Array = body.get_meta("path")
	if path.size()<2:
		return steer(dest,pace)
	if int(body.get_meta("next"))>=path.size():
		# The map ends short of the point: stand under it.
		brain.enter("patrol")
		brain.face(dest)
		return true
	follow(pace,weave)
	return false


# One tick along the stored path.
func follow(pace := 1.0, weave := 0.0) -> void:
	var path: PackedVector3Array = body.get_meta("path")
	var next := int(body.get_meta("next"))
	if next>=path.size():
		return
	var way := (path[next]-body.position)*Vector3(1,0,1)
	var speed: float = ramp(brain.spec.speed*pace*brain.ploy.haste,way)/60.0
	var side := way.normalized().cross(Vector3.UP)
	crowd()
	blind = maxi(0,blind-1)
	var drift := side*weave*sin(brain.clock*.09+brain.eyes.serial)*speed
	if blind or way.length()<1.2:
		drift = Vector3.ZERO
	# A weave can leave the narrow arrival lane and oscillate against a
	# container indefinitely. Ease back toward this segment while there
	# is still room to slide. Free pursuit uses its own navigation path.
	if weave>0 and next>0 and body.has_meta("lane") and not body.has_meta("pursuing"):
		var axis := (path[next]-path[next-1]).cross(Vector3.UP).normalized()
		var offset := axis.dot(body.position-path[next])
		var pull := smoothstep(.7,1.5,absf(offset))
		drift = drift.lerp(-axis*signf(offset)*speed,pull)
	drift += push*speed*.8 if not blind else Vector3.ZERO
	if shove>0:
		shove -= 1
		drift = side*detour*speed
	var step := way.limit_length(speed)
	var before := body.position
	brain.face(body.position+way+drift*25)
	if drift.length()>.001:
		# Off the line only as far as the walls allow; a wall puts it back on the line.
		var hit := slide((step+drift).limit_length(speed*1.15))
		if hit and hit.get_collider() is StaticBody3D:
			blind = 24
	elif ordinary_skirmish_ghoul():
		# Blind/zero-drift travel must still sweep the real capsule. In
		# particular, a collision cannot turn the next ticks into free entry.
		var hit := slide(step)
		if hit and hit.get_collider() is StaticBody3D:
			blind = 24
	else:
		body.position += step
	# Level going needs its floor looked up only every other step.
	if (brain.clock+brain.eyes.serial)%2:
		settle()
	gait_travel(before)
	watch()
	if ((path[next]-body.position)*Vector3(1,0,1)).length()<(.4 if drift.length()>.001 and next<path.size()-1 else .05):
		body.set_meta("next",next+1)


# Without a map: straight on, feeling left and right for walls.
func steer(dest: Vector3, pace: float) -> bool:
	var way := ((dest-body.position)*Vector3(1,0,1)).normalized()
	var speed: float = ramp(brain.spec.speed*pace*brain.ploy.haste,way)/60.0
	if shove>0:
		shove -= 1
		way = way.rotated(Vector3.UP,1.35*detour)
	brain.face(body.position+way*4)
	var before := body.position
	var hit := slide(way*speed)
	if hit and shove==0 and hit.get_collider() is StaticBody3D:
		shove = 34
		detour = -detour if jam%2 else detour
		jam += 1
	settle()
	gait_travel(before)
	watch()
	return false


# The actual ordinary alley diagnostic showed the primary sweep can return
# a tiny contact overlap against an authored solid Town lot. The subsequent
# zero-motion existing-margin recovery did not clear it. Only a verified
# safe prior pose may be restored; never nudge, shrink or change margins.
func primary_alley_wall_contact(hit: KinematicCollision3D) -> bool:
	if not is_instance_valid(hit) or not ordinary_skirmish_ghoul():
		return false
	var arena=body.get_meta("skirmish")
	if brain.game.director.sites.live.get("alley")!=arena:
		return false
	var lot:=hit.get_collider() as StaticBody3D
	if not is_instance_valid(lot) or not is_zero_approx(hit.get_normal().y):
		return false
	return same_alley_wall_overlap(lot,hit.get_collider_rid(),hit.get_collider_shape_index())


func same_alley_wall_overlap(lot: StaticBody3D, blocker_rid: RID, index: int) -> bool:
	if not is_instance_valid(lot) or lot.get_parent()!=brain.game.town or lot.get_rid()!=blocker_rid:
		return false
	var arena=body.get_meta("skirmish")
	if not ordinary_skirmish_ghoul() or brain.game.director.sites.live.get("alley")!=arena:
		return false
	var known:=false
	for row in brain.game.town.plan.lots:
		if str(row.id)==str(lot.name):
			known=true
			break
	if not known:return false
	var owner:=lot.shape_find_owner(index)
	var solid:=lot.shape_owner_get_owner(owner) as CollisionShape3D
	if not is_instance_valid(solid) or not solid.shape is BoxShape3D or solid.disabled:
		return false
	var capsule:CollisionShape3D=null
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D and not child.disabled:
			capsule=child
			break
	if not is_instance_valid(capsule):return false
	var excludes:Array[RID]=[brain.game.player.get_rid()]
	for actor in arena.attackers:
		if is_instance_valid(actor) and actor is CharacterBody3D:excludes.append(actor.get_rid())
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=capsule.shape
	query.transform=capsule.global_transform
	query.collision_mask=body.collision_mask
	query.exclude=excludes
	var hits:=body.get_world_3d().direct_space_state.intersect_shape(query,64)
	if hits.size()>=64:return false
	for overlap:Dictionary in hits:
		if overlap.get("collider")==lot and overlap.get("rid")==blocker_rid and int(overlap.get("shape",-1))==index:
			return true
	return false



# Editor-only read-only observation for the separate transaction witness.
var transaction_last_clear:Dictionary={}
var transaction_restores:Array[Dictionary]=[]


func transaction_trace_enabled() -> bool:
	return OS.has_feature("editor") and OS.get_environment("LONESTAR_GHOUL_WALL_DIAG")=="1" and alley_live_ghoul()


func transaction_hit(hit: KinematicCollision3D) -> Dictionary:
	if hit==null:return {"hit":false}
	var collider:Object=hit.get_collider()
	return {"hit":true,"path":str(collider.get_path()) if collider is Node else str(collider),"rid":str(hit.get_collider_rid()),"shape_index":hit.get_collider_shape_index(),"normal":hit.get_normal(),"travel":hit.get_travel(),"remainder":hit.get_remainder()}


func transaction_town_snapshot(stage: String) -> Dictionary:
	var row:Dictionary={"stage":stage,"body_transform":body.global_transform,"town_contacts":[]}
	var capsule:CollisionShape3D=null
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D and not child.disabled:
			capsule=child
			break
	if not is_instance_valid(capsule):
		row["status"]="actual_capsule_missing";return row
	var arena=body.get_meta("skirmish")
	var excludes:Array[RID]=[brain.game.player.get_rid()]
	for actor in arena.attackers:
		if is_instance_valid(actor) and actor is CharacterBody3D:excludes.append(actor.get_rid())
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=capsule.shape;q.transform=capsule.global_transform;q.collision_mask=body.collision_mask;q.exclude=excludes
	var actual:Array=body.get_world_3d().direct_space_state.intersect_shape(q,64)
	row["capsule_transform"]=q.transform
	row["capsule_radius"]=(capsule.shape as CapsuleShape3D).radius
	row["capsule_height"]=(capsule.shape as CapsuleShape3D).height
	row["query_margin"]=q.margin;row["body_safe_margin"]=body.safe_margin
	row["mask"]=q.collision_mask;row["query_hits"]=actual.size()
	if actual.size()>=64:row["status"]="actual_query_saturated"
	for h:Dictionary in actual:
		var lot:=h.get("collider") as StaticBody3D
		if not is_instance_valid(lot) or lot.get_parent()!=brain.game.town:continue
		var known:=false
		for authored in brain.game.town.plan.lots:
			if str(authored.id)==str(lot.name):known=true;break
		if known:
			row.town_contacts.append({"path":str(lot.get_path()),"rid":str(h.rid),"shape_index":h.shape})
	return row


# Projected pose is a hypothetical native test-only report, never applied.
# Use exact same capsule/mask and Town observer exclusions, and separately
# record the actual unchanged actor transform at the time of prediction.
func transaction_projected_town(pose: Transform3D) -> Dictionary:
	var row:Dictionary={"projected_body_transform":pose,"actual_actor_transform":body.global_transform,"town_contacts":[]}
	var capsule:CollisionShape3D=null
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D and not child.disabled:
			capsule=child
			break
	if not is_instance_valid(capsule):
		row["status"]="actual_capsule_missing";return row
	var arena=body.get_meta("skirmish")
	var excludes:Array[RID]=[brain.game.player.get_rid()]
	for actor in arena.attackers:
		if is_instance_valid(actor) and actor is CharacterBody3D:excludes.append(actor.get_rid())
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=capsule.shape;q.transform=pose*capsule.transform;q.collision_mask=body.collision_mask;q.exclude=excludes
	var actual:Array=body.get_world_3d().direct_space_state.intersect_shape(q,64)
	row["projected_capsule_transform"]=q.transform
	row["query_margin"]=q.margin;row["body_safe_margin"]=body.safe_margin;row["mask"]=q.collision_mask
	row["query_hits"]=actual.size()
	if actual.size()>=64:row["status"]="actual_query_saturated"
	for h:Dictionary in actual:
		var lot:=h.get("collider") as StaticBody3D
		if not is_instance_valid(lot) or lot.get_parent()!=brain.game.town:continue
		var known:=false
		for authored in brain.game.town.plan.lots:
			if str(authored.id)==str(lot.name):known=true;break
		if known:row.town_contacts.append({"path":str(lot.get_path()),"rid":str(h.rid),"shape_index":h.shape})
	return row


# The rollback safety check includes dynamic bodies and the entire actual
# collision mask, excluding only this body. The separate Town-wall query
# above still uses the exact original witness exclusions and blocker identity.
func alley_live_ghoul() -> bool:
	return ordinary_skirmish_ghoul() and brain.game.director.sites.live.get("alley")==body.get_meta("skirmish")


func alley_pose_clear(pose: Transform3D) -> bool:
	var capsule:CollisionShape3D=null
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D and not child.disabled:
			capsule=child
			break
	if not is_instance_valid(capsule):return false
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=capsule.shape
	query.transform=pose*capsule.transform
	query.collision_mask=body.collision_mask
	var own:Array[RID]=[body.get_rid()]
	query.exclude=own
	# Any hit (including a moving collider) is unsafe; a saturated query
	# cannot be confused with empty. No margin or mask is enlarged.
	var actual:Array=body.get_world_3d().direct_space_state.intersect_shape(query,64)
	if transaction_trace_enabled():
		var raw:Array=[]
		for h:Dictionary in actual:
			var collider:Object=h.get("collider")
			raw.append({"path":str(collider.get_path()) if collider is Node else str(collider),"rid":str(h.get("rid")),"shape_index":h.get("shape"),"dynamic_character":collider is CharacterBody3D})
		transaction_last_clear={"requested_body_transform":pose,"actual_capsule_query_transform":query.transform,"mask":query.collision_mask,"query_margin":query.margin,"body_safe_margin":body.safe_margin,"self_rid":str(body.get_rid()),"exclude_rids":[str(own[0])],"query_hits":actual.size(),"hits":raw,"clear":actual.is_empty()}
	return actual.is_empty()


# Same physics tick, no await. Recheck against the current world immediately
# before restoring the exact previously clear pose. The postcheck uses the
# actual restored transform, not an assumed offset or nominal clearance.
func restore_alley_safe_pose(pose: Transform3D, proven_clear: bool) -> bool:
	var tracing:=transaction_trace_enabled()
	var observed:Dictionary={"requested_pose":pose,"previously_proven_clear":proven_clear}
	if not proven_clear:
		if tracing:
			observed["restored"]=false;observed["reason"]="prior_not_proven"
			transaction_restores.append(observed)
		return false
	var revalidated:=alley_pose_clear(pose)
	if tracing:observed["revalidation"]=transaction_last_clear.duplicate(true)
	if not revalidated:
		if tracing:
			observed["restored"]=false;observed["reason"]="current_world_not_clear"
			transaction_restores.append(observed)
		return false
	body.global_transform=pose
	body.force_update_transform()
	var exact:=body.global_transform==pose
	var result:=exact and alley_pose_clear(body.global_transform)
	if tracing:
		observed["actual_restored_pose"]=body.global_transform;observed["exact_pose"]=exact
		if exact:observed["postclear"]=transaction_last_clear.duplicate(true)
		observed["restored"]=result
		transaction_restores.append(observed)
	return result


# A free step that stops at walls and slides along them. Kerbs and rails are stepped over.
func slide(step: Vector3) -> KinematicCollision3D:
	step.y = 0
	body.position.y += LIFT
	var prior := body.global_transform
	var safe_prior := alley_live_ghoul() and alley_pose_clear(prior)
	var tracing:=transaction_trace_enabled()
	var initial:Dictionary=transaction_last_clear.duplicate(true) if tracing else {}
	var data:Dictionary={}
	var prediction:Dictionary={}
	var projected:=prior
	if tracing:
		transaction_restores.clear()
		if not safe_prior:
			# Native test_only uses the same default margin/recovery
			# arguments as the actual primary. Never restore or move here.
			var predicted_hit:=body.move_and_collide(step,true)
			prediction={"before_test_pose":prior,"after_test_pose":body.global_transform,"actor_unchanged":body.global_transform==prior,"predicted_hit":transaction_hit(predicted_hit)}
			if predicted_hit:
				projected.origin+=predicted_hit.get_travel()
				prediction["projected_town"]=transaction_projected_town(projected)
	var hit := body.move_and_collide(step)
	if hit:
		var rest := hit.get_remainder().slide(hit.get_normal())
		rest.y = 0
		if primary_alley_wall_contact(hit):
			var blocker := hit.get_collider() as StaticBody3D
			var blocker_rid := hit.get_collider_rid()
			var blocker_index := hit.get_collider_shape_index()
			if tracing:
				data={"actor":body.get_instance_id(),"role":body.get_meta("enemy"),"physics_frame":Engine.get_physics_frames(),"brain_clock":brain.clock,"requested_step":step,"pre_primary":initial,"primary":transaction_hit(hit),"after_primary":transaction_town_snapshot("after_primary"),"unchanged_tangent_requested":rest}
				if not prediction.is_empty():
					prediction["actual_primary_pose"]=body.global_transform
					prediction["predicted_pose_matches_actual"]=projected==body.global_transform
					data["unsafe_prior_prediction"]=prediction
			var primary_restored:=restore_alley_safe_pose(prior,safe_prior)
			if tracing:data["after_primary_restore"]=transaction_town_snapshot("after_primary_restore")
			if primary_restored:
				var tangent_prior := body.global_transform
				var safe_tangent := alley_pose_clear(tangent_prior)
				if tracing:data["pre_tangent"]=transaction_last_clear.duplicate(true)
				if safe_tangent:
					var tangent_hit:=body.move_and_collide(rest)
					if tracing:
						data["tangent"]=transaction_hit(tangent_hit)
						data["after_tangent"]=transaction_town_snapshot("after_tangent")
					if same_alley_wall_overlap(blocker,blocker_rid,blocker_index):
						restore_alley_safe_pose(tangent_prior,safe_tangent)
					if tracing:data["after_tangent_transaction"]=transaction_town_snapshot("after_tangent_transaction")
		else:
			body.move_and_collide(rest)
	body.position.y -= LIFT
	if not data.is_empty():
		data["after_lower"]=transaction_town_snapshot("after_lower")
		data["restores"]=transaction_restores.duplicate(true)
		print("TEMPLE_TRIAGE_SAFE_MOTION_TRANSACTION_TRIGGER_ACTUAL ",JSON.stringify(data))
	return hit


# Sidestep, back off or circle: a free step with feet and gait.
func shift(way: Vector3, speed: float, look: Vector3) -> KinematicCollision3D:
	speed = ramp(speed,look-body.position)
	var before := body.position
	var hit := slide(way.normalized()*speed/60.0)
	brain.face(look)
	settle()
	gait_travel(before)
	return hit


func others() -> Array:
	return (brain.squad.rids if brain.squad else [body.get_rid()])+[brain.game.player.get_rid()]


# Keep the feet on the actual collision surface. Navigation cells are coarse.
func settle() -> void:
	var skip := others()
	var hit: Dictionary = brain.game.ray(body.position+Vector3.UP*.7,body.position+Vector3.DOWN*9,skip)
	# Past the edge of the ground there is nothing to stand on but the lane itself.
	if hit.is_empty():
		return
	var gap: float = hit.position.y-body.position.y
	fallen = minf(fallen+.006,.3) if gap<-.7 else 0.0
	body.position.y += maxf(gap,-fallen) if fallen else clampf(gap,-.14,.14)
	loft = gap<-.15


# Playback follows actual horizontal travel, not the requested step. The
# movement paths still use their original ramp and collision handling.
func gait_travel(before: Vector3) -> void:
	var travel := body.position-before
	gait(Vector2(travel.x,travel.z).length()*60.0)


func gait(speed: float) -> void:
	if brain.animator and brain.actor.get_meta("state","") in ["rush","cover"]:
		brain.animator.speed_scale = speed/(brain.form.get("stride",brain.WALKER)*brain.form.get("scale",1.0))


# Shoulder room between squadmates, looked at every few ticks.
func crowd() -> void:
	if not brain.squad or (brain.clock+brain.eyes.serial)%4:
		return
	push = Vector3.ZERO
	for other in brain.squad.brains:
		if other==brain or not is_instance_valid(other):
			continue
		var gap: Vector3 = (body.position-other.actor.position)*Vector3(1,0,1)
		var room: float = 1.15+brain.bulk+other.bulk
		if gap.length()<room:
			push += (gap.normalized() if gap.length()>.05 else Vector3.RIGHT.rotated(Vector3.UP,brain.eyes.serial))*(1-gap.length()/room)
	push = push.limit_length(1)


# A body that wants to walk and does not gets a sidestep, then a new route, then a lift to the next corner.
func watch() -> void:
	wanted += 1
	if wanted<50:
		return
	wanted = 0
	if anchor!=Vector3.INF and body.position.distance_to(anchor)<.4:
		jam += 1
		body.set_meta("repath",0)
		detour = -detour
		shove = 26
		if brain.squad:
			brain.squad.stuck += 1
		if jam>3:
			rescue()
	else:
		jam = 0
	anchor = body.position


func rescue() -> void:
	jam = 0
	shove = 0
	rescues += 1
	var path: PackedVector3Array = body.get_meta("path",PackedVector3Array())
	var next := int(body.get_meta("next",1))
	if next<path.size():
		if ordinary_skirmish_ghoul():
			# Same bounded recovery intent, now via the existing swept
			# horizontal slide. Replan on the next regular movement tick.
			var toward := body.position.move_toward(path[next],1.6)-body.position
			slide(toward)
			body.set_meta("repath",0)
		else:
			body.position = body.position.move_toward(path[next],1.6)
		blind = 40
	else:
		slide(Vector3.RIGHT.rotated(Vector3.UP,randf()*TAU)*1.2)


# Throw the body along an arc. Whatever solid it meets first ends the flight.
func leap(to: Vector3, ticks: int, high: float) -> void:
	jump = {"from":body.position,"to":to,"ticks":ticks,"high":high,"age":0}
	touched = null
	body.set_meta("repath",0)


func fly() -> void:
	jump.age += 1
	var t: float = float(jump.age)/jump.ticks
	var at: Vector3 = jump.from.lerp(jump.to,t)+Vector3.UP*4*jump.high*t*(1-t)
	var hit := body.move_and_collide(at-body.position)
	if hit:
		touched = hit.get_collider()
		# Bounce off a person instead of coming to rest on his head.
		if touched is CharacterBody3D:
			slide(((jump.from-jump.to)*Vector3(1,0,1)).normalized()*.45)
	if (hit and not (hit.get_normal().y>.6 and t<.5)) or t>=1:
		jump = {}
		settle()
		brain.ploy.landed(touched)


# A place to come down near a point, or INF.
func landing(at: Vector3, drop := 3.5) -> Vector3:
	var skip := others()
	var hit: Dictionary = brain.game.ray(at+Vector3.UP*1.2,at+Vector3.DOWN*drop,skip)
	return hit.position if hit and hit.normal.y>.6 else Vector3.INF
