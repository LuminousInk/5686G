extends "res://tests/temple_triage_public_fallback_wall_motion_sight_native.gd"

# CONTROLLED DIAGNOSIS ONLY. Natural ordinary startup obtains the actual
# authored Town and real spawned arena actors. Only this fixture deliberately
# positions them for a bounded, deterministic native motion experiment.
# No game source, masks, shapes, margins, player placement, or global physics
# settings are changed; this is not ordinary gameplay qualification.
const PRIOR_ORIGIN := Vector3(130.1975,0.431998,100.1501)
const PRIOR_YAW := 0.144526646839980
const REQUESTED_STEP := Vector3(-0.008113,0.0,-0.055746)
# The actual previous dynamic actor position was not recorded. These are
# explicitly controlled offsets, derived from the observed +X/-Z recovery
# direction and actual two capsule radii, not claimed historical coordinates.
const DIRECTION_XZ := Vector2(-0.92,0.39)
const RADIAL_GAPS := [0.999,0.995,0.99,0.98,0.97]

func actual_capsule(actor:CharacterBody3D) -> CollisionShape3D:
	for child in actor.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D and not child.disabled:
			return child
	return null


func contact_query(actor:CharacterBody3D, capsule:CollisionShape3D, pose:Transform3D) -> Dictionary:
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=capsule.shape
	q.transform=pose*capsule.transform
	q.collision_mask=actor.collision_mask
	var own:Array[RID]=[actor.get_rid()]
	q.exclude=own
	var found:Array=actor.get_world_3d().direct_space_state.intersect_shape(q,64)
	var rows:Array=[]
	for hit:Dictionary in found:
		var collider:Object=hit.get("collider")
		rows.append({"path":str(collider.get_path()) if collider is Node else str(collider),"rid":str(hit.rid),"shape_index":hit.shape,"character":collider is CharacterBody3D,"static":collider is StaticBody3D})
	return {"body_pose":pose,"capsule_pose":q.transform,"mask":q.collision_mask,"query_margin":q.margin,"self_rid":str(actor.get_rid()),"exclude_rids":[str(own[0])],"hits":rows,"count":found.size()}


func captured_collision(hit:KinematicCollision3D) -> Dictionary:
	if hit==null:return {"hit":false}
	var c:Object=hit.get_collider()
	return {"hit":true,"path":str(c.get_path()) if c is Node else str(c),"rid":str(hit.get_collider_rid()),"shape_index":hit.get_collider_shape_index(),"normal":hit.get_normal(),"travel":hit.get_travel(),"remainder":hit.get_remainder()}


func matching_contact(row:Dictionary, path:String, rid:String, index:int) -> bool:
	for hit:Dictionary in row.hits:
		if hit.path==path and hit.rid==rid and int(hit.shape_index)==index:return true
	return false


func controlled_case(arena) -> bool:
	var hardened:CharacterBody3D=null
	var ordinary:CharacterBody3D=null
	for actor in arena.attackers:
		if not is_instance_valid(actor) or not actor is CharacterBody3D:return false
		if actor.get_meta("enemy")=="ghoul_hardened":hardened=actor
		elif actor.get_meta("enemy")=="ghoul" and not is_instance_valid(ordinary):ordinary=actor
	if not is_instance_valid(hardened) or not is_instance_valid(ordinary):return false
	var cap:=actual_capsule(hardened)
	var other_cap:=actual_capsule(ordinary)
	if not is_instance_valid(cap) or not is_instance_valid(other_cap):return false
	var r1:float=(cap.shape as CapsuleShape3D).radius
	var r2:float=(other_cap.shape as CapsuleShape3D).radius
	if r1!=.5 or r2!=.5 or (cap.shape as CapsuleShape3D).height!=2. or (other_cap.shape as CapsuleShape3D).height!=2.:
		return false
	if hardened.collision_mask!=1 or ordinary.collision_mask!=1 or hardened.collision_layer!=1 or ordinary.collision_layer!=1:
		return false
	if not is_equal_approx(hardened.safe_margin,.001) or not is_equal_approx(ordinary.safe_margin,.001):return false
	var lot:=public_alley_right
	if not is_instance_valid(lot) or str(lot.name)!="lot_11":return false
	var lot_shape:CollisionShape3D=null
	for n in lot.get_children():
		if n is CollisionShape3D and n.shape is BoxShape3D and not n.disabled:
			lot_shape=n;break
	if not is_instance_valid(lot_shape):return false
	var lot_path:=str(lot.get_path())
	var lot_rid:=str(lot.get_rid())
	var bounds:=public_solid_lot_bounds(lot_shape)
	# Confirm source-authored actual south face corresponds to documented
	# failing pose, without changing the current geometry.
	if not is_equal_approx(bounds.end.z,99.65):return false
	var prior:=Transform3D(Basis(Vector3.UP,PRIOR_YAW),PRIOR_ORIGIN)
	# Freeze only the ordinary arena's AI tick for this controlled experiment.
	# The actual bodies, shape owners, collision layer/mask and native physics
	# server remain enabled and unchanged. Remaining two actors are returned
	# to their exact authored homes to avoid an unrelated third contact.
	arena.set_physics_process(false)
	for actor in arena.attackers:
		if actor!=hardened and actor!=ordinary:
			actor.global_position=actor.get_node("Brain").ploy.home
			actor.force_update_transform()
	release_move();push_fire(false)
	print("TEMPLE_CONTROLLED_NATIVE_SCOPE ",JSON.stringify({"mode":"controlled_actor_placement_not_natural_gameplay","source_lot":lot_path,"lot_rid":lot_rid,"actual_box_size":(lot_shape.shape as BoxShape3D).size,"actual_box_transform":lot_shape.global_transform,"actual_south_face":bounds.end.z,"hardened_id":hardened.get_instance_id(),"hardened_rid":str(hardened.get_rid()),"ordinary_id":ordinary.get_instance_id(),"ordinary_rid":str(ordinary.get_rid()),"hardened_kind":hardened.get_meta("enemy"),"ordinary_kind":ordinary.get_meta("enemy"),"hardened_radius":r1,"ordinary_radius":r2,"hardened_height":(cap.shape as CapsuleShape3D).height,"ordinary_height":(other_cap.shape as CapsuleShape3D).height,"hardened_mask":hardened.collision_mask,"ordinary_mask":ordinary.collision_mask,"hardened_layer":hardened.collision_layer,"ordinary_layer":ordinary.collision_layer,"hardened_margin":hardened.safe_margin,"ordinary_margin":ordinary.safe_margin,"documented_prior":prior,"documented_step":REQUESTED_STEP,"blocker_direction":DIRECTION_XZ.normalized(),"controlled_distances":RADIAL_GAPS}))
	for d:float in RADIAL_GAPS:
		# Actual historical blocker pose was unknown: this controlled test
		# reports its true source actor transform and actual hit, not a guess.
		var side:=DIRECTION_XZ.normalized()*d*(r1+r2)
		var blocker_pose:=Transform3D(Basis.IDENTITY,PRIOR_ORIGIN+Vector3(side.x,0.,side.y))
		hardened.global_transform=prior
		ordinary.global_transform=blocker_pose
		hardened.force_update_transform();ordinary.force_update_transform()
		await physics_frame
		await physics_frame
		var initial:=contact_query(hardened,cap,hardened.global_transform)
		var blocker_initial:=contact_query(ordinary,other_cap,ordinary.global_transform)
		var row:Dictionary={"distance":d,"actual_prior":hardened.global_transform,"actual_blocker_pose":ordinary.global_transform,"initial":initial,"blocker_initial":blocker_initial,"original_mask":hardened.collision_mask,"original_margin":hardened.safe_margin}
		# Require actual dynamic occupancy only; no original Town/static
		# overlap and no other actor may be mistaken for the selected pair.
		if hardened.global_transform!=prior or ordinary.global_transform!=blocker_pose or initial.count!=1 or not matching_contact(initial,str(ordinary.get_path()),str(ordinary.get_rid()),0) or blocker_initial.count!=1 or not matching_contact(blocker_initial,str(hardened.get_path()),str(hardened.get_rid()),0):
			row["status"]="controlled_prior_not_exact_dynamic_only"
			print("TEMPLE_CONTROLLED_NATIVE_CASE ",JSON.stringify(row))
			continue
		if not initial.hits[0].character or initial.hits[0].static or not blocker_initial.hits[0].character or blocker_initial.hits[0].static:return false
		var predicted_hit:=hardened.move_and_collide(REQUESTED_STEP,true)
		var predicted:=captured_collision(predicted_hit)
		row["before_test"]=prior
		row["after_test"]=hardened.global_transform
		row["actor_unchanged"]=hardened.global_transform==prior
		row["prediction"]=predicted
		if not row.actor_unchanged:return false
		var projected:=prior
		if predicted_hit:
			projected.origin+=predicted_hit.get_travel()
			row["projected"]=contact_query(hardened,cap,projected)
		var actual_hit:=hardened.move_and_collide(REQUESTED_STEP)
		var actual:=captured_collision(actual_hit)
		row["actual"]=actual
		row["actual_after"]=contact_query(hardened,cap,hardened.global_transform)
		row["predicted_pose_matches_actual"]=projected==hardened.global_transform
		var actual_normal:Vector3=actual.get("normal",Vector3.ZERO)
		var matched:bool=predicted.hit and actual.hit and predicted.path==lot_path and actual.path==lot_path and predicted.rid==lot_rid and actual.rid==lot_rid and predicted.shape_index==actual.shape_index and predicted.normal==actual.normal and predicted.travel==actual.travel and predicted.remainder==actual.remainder and is_zero_approx(actual_normal.y) and row.predicted_pose_matches_actual
		if matched:
			matched=matching_contact(row.projected,lot_path,lot_rid,int(actual.shape_index)) and matching_contact(row.actual_after,lot_path,lot_rid,int(actual.shape_index))
		row["status"]="actual_controlled_same_native_contact_match" if matched else "controlled_no_exact_match"
		print("TEMPLE_CONTROLLED_NATIVE_CASE ",JSON.stringify(row))
		if matched:
			print("TEMPLE_CONTROLLED_NATIVE_DIAGNOSIS_RESULT matched=1 scope=controlled_actual_scene_not_natural_gameplay_not_production_admission")
			return true
	return false


func run() -> void:
	var scratch:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if outcome!="clinic" or path!="gate" or not OS.has_feature("editor") or OS.get_environment("LONESTAR_CONTROLLED_NATIVE_DIAG")!="1" or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT) or OS.get_environment("LONESTAR_CONVOY_INTRO")!="0":
		quit(2);return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:quit(2);return
	await scene_changed
	await process_frame
	host=current_scene
	if not check(is_instance_valid(host.startup) and host.startup.title.visible and host.startup.title.cursor=="new","controlled setup real fresh title"):quit(1);return
	await tap(KEY_ENTER)
	for i in 30000:
		if is_instance_valid(host.game) and is_instance_valid(host.game.watch) and not host.menu.loading:break
		await process_frame
	if not is_instance_valid(host.game) or not is_instance_valid(host.game.watch):quit(1);return
	game=host.game;w=game.watch
	if not await handover() or not await normal_dawn() or not public_fallback_town() or not await accept_triage() or not await access_approach(false,Engine.get_physics_frames()):
		await shutdown_expected_negative();return
	for i in 120:
		if game.director.sites.live.has("alley"):break
		await physics_frame
	var arena=game.director.sites.live.get("alley")
	if not check_alley_spawn_homes() or not spawn_clear or not is_instance_valid(arena) or arena.attackers.size()!=4 or not await public_fallback_alley_rays():
		await shutdown_expected_negative();return
	if not await controlled_case(arena):
		print("TEMPLE_CONTROLLED_NATIVE_DIAGNOSIS_HOLD no exact reproduced prediction/actual contact")
		await shutdown_expected_negative();return
	# Controlled experiment ends here; no game reward/save/ordinary success marker.
	await host.shutdown()
