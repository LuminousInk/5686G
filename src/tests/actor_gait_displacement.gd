extends SceneTree

# Real Jolt contact and the existing Quaternius 65-bone walk clip.
# This isolated visual-rate witness has no story, battle or persistent state.
class FloorWorld extends Node3D:
	var player: CharacterBody3D

	func ray(from: Vector3, to: Vector3, skip: Array) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(from,to)
		var excluded: Array[RID] = []
		for rid in skip:
			excluded.append(rid)
		q.exclude = excluded
		return get_world_3d().direct_space_state.intersect_ray(q)

class MotionOwner extends RefCounted:
	const WALKER := 2.57
	var actor: CharacterBody3D
	var game: FloorWorld
	var animator: AnimationPlayer
	var form := {"stride":WALKER,"scale":1.0}
	var spec := {"speed":3.0}
	var eyes := {"serial":0}
	var ploy := {"haste":1.0}
	var bulk := 0.
	var clock := 0
	var squad = null

	# This fixture keeps the original forward-facing body orientation.
	func face(_point: Vector3) -> void:
		pass

var pass_count := 0
var fail_count := 0
var stage: FloorWorld
var actor: CharacterBody3D
var owner: MotionOwner
var legs: Legs
var animator: AnimationPlayer
var skeleton: Skeleton3D

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, text: String) -> void:
	print("GAIT_DISPLACEMENT ", "PASS " if ok else "FAIL ", text)
	if ok:
		pass_count+=1
	else:
		fail_count+=1

func static_box(at: Vector3, size: Vector3) -> StaticBody3D:
	var solid := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	solid.add_child(collider)
	stage.add_child(solid)
	solid.position = at
	return solid

func step_rate(before: Vector3) -> float:
	var d := actor.position-before
	return Vector2(d.x,d.z).length()*60./MotionOwner.WALKER

func step_matches(before: Vector3) -> bool:
	return absf(animator.speed_scale-step_rate(before))<.002

func run() -> void:
	var home := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if home.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(home+"/"):
		quit(2)
		return
	stage = FloorWorld.new()
	root.add_child(stage)
	static_box(Vector3(0,-.1,0),Vector3(12,.2,12))
	var wall := static_box(Vector3(0,1.5,-1),Vector3(4,3,.2))
	var player := CharacterBody3D.new()
	player.collision_layer = 0
	player.collision_mask = 0
	stage.add_child(player)
	stage.player = player
	actor = CharacterBody3D.new()
	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .3
	shape.height = 1.75
	capsule.shape = shape
	capsule.position.y = .9
	actor.add_child(capsule)
	stage.add_child(actor)
	actor.position = Vector3(0,.003,2)
	var packed := load("res://first_watch/actors/male.glb") as PackedScene
	if not packed:
		quit(2)
		return
	var visual := packed.instantiate()
	actor.add_child(visual)
	animator = visual.get_node_or_null("AnimationPlayer") as AnimationPlayer
	skeleton = visual.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if not animator or not skeleton or not animator.has_animation("walk"):
		quit(2)
		return
	check(skeleton.get_bone_count()==65,"existing original 65-bone body and embedded walk")
	var original := animator.get_animation("walk")
	var rest := skeleton.get_bone_rest(skeleton.find_bone("pelvis"))
	preload("res://actors/humanoid.gd").animate(visual,"walk")
	owner = MotionOwner.new()
	owner.actor = actor
	owner.game = stage
	owner.animator = animator
	legs = Legs.new(owner)
	actor.set_meta("state","rush")
	await physics_frame
	await physics_frame

	# Real free steering validates the unchanged physical movement and the
	# visual playback rate on the source path (not a synthetic Animation).
	var before := actor.position
	owner.clock += 1
	legs.steer(actor.position+Vector3.FORWARD*6.,1.)
	check(step_rate(before)>.01 and step_matches(before),"free steering gait matches actual horizontal travel")
	var matched := true
	var touched_wall := false
	var blocked_frames := 0
	var requested_when_blocked := false
	for i in 100:
		owner.clock += 1
		before = actor.position
		var hit := legs.shift(Vector3.FORWARD,3.,actor.position+Vector3.FORWARD*4.)
		matched = matched and step_matches(before)
		if hit and hit.get_collider()==wall:
			touched_wall = true
		if i>=70 and step_rate(before)<.01:
			blocked_frames+=1
			requested_when_blocked = requested_when_blocked or legs.now>1.
		await physics_frame
	check(matched and touched_wall,"straight shift uses real Jolt wall contact and actual pace")
	check(blocked_frames>=20 and requested_when_blocked and animator.speed_scale<.01,"blocked gait stops advancing although movement is still requested")

	# A glancing contact still moves along the wall; use actual distance,
	# not the commanded diagonal. No alteration to collision nor routing.
	owner.clock += 1
	before = actor.position
	var glide := legs.shift(Vector3(.7,0,-1.),3.,actor.position+Vector3.FORWARD*4.)
	check(glide and glide.get_collider()==wall and step_rate(before)>.01 and step_matches(before) and animator.speed_scale<legs.now/MotionOwner.WALKER,"wall slide uses actual shorter travel")
	await physics_frame

	# Stage a short remaining waypoint in the isolated fixture. The original
	# lane arrival caps its step; animation must follow that distance.
	actor.position = Vector3(0,.003,2)
	await physics_frame
	before = actor.position
	actor.set_meta("path",PackedVector3Array([before,before+Vector3.FORWARD*.005]))
	actor.set_meta("next",1)
	owner.clock += 1
	legs.follow()
	check(actor.get_meta("next")==2 and step_matches(before) and animator.speed_scale<legs.now/MotionOwner.WALKER,"final short waypoint keeps original arrival and follows actual pace")

	# Grounding may change Y. The original idle/attack dispatch, state and
	# non-locomotion rate must remain independent of this helper.
	actor.set_meta("state","attack")
	animator.speed_scale = 1.25
	owner.clock += 1
	legs.shift(Vector3.FORWARD,3.,actor.position+Vector3.FORWARD*4.)
	check(is_equal_approx(animator.speed_scale,1.25) and actor.get_meta("state")=="attack","non-locomotion presentation and state unchanged")
	check(animator.current_animation=="walk" and animator.get_animation("walk")==original and skeleton.get_bone_rest(skeleton.find_bone("pelvis"))==rest,"same authored clip and rig rest, no substituted animation")
	print("GAIT_DISPLACEMENT_RESULT passed=%d failed=%d" % [pass_count,fail_count])
	stage.queue_free()
	await process_frame
	quit(0 if fail_count==0 else 1)
