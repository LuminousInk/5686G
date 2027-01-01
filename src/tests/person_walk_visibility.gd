extends SceneTree

# Existing Person's real movement and AnimationPlayer on its current public
# original humanoid rig. The fixture has no NPC role substitution or saves.
class TestGround extends Node3D:
	var player: CharacterBody3D

	func ray(from: Vector3,to: Vector3,skip: Array) -> Dictionary:
		var query := PhysicsRayQueryParameters3D.create(from,to)
		var exclude: Array[RID] = []
		for rid in skip:
			exclude.append(rid)
		query.exclude = exclude
		return get_world_3d().direct_space_state.intersect_ray(query)

var stage: TestGround
var person: Person
var life: AnimationPlayer
var skeleton: Skeleton3D
var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print("PERSON_WALK_VISIBILITY ", "PASS " if ok else "FAIL ",label)
	if ok:
		passed+=1
	else:
		failed+=1

func ticks(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame

func phase_changed(before: float) -> bool:
	return absf(life.current_animation_position-before)>.0001

func run() -> void:
	var home := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if home.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(home+"/"):
		quit(2)
		return
	stage = TestGround.new()
	root.add_child(stage)
	var floor := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	var bed := BoxShape3D.new()
	bed.size = Vector3(280,.2,20)
	hit.shape = bed
	floor.add_child(hit)
	stage.add_child(floor)
	floor.position = Vector3(0,-.1,0)
	stage.player = CharacterBody3D.new()
	stage.player.collision_layer = 0
	stage.player.collision_mask = 0
	stage.add_child(stage.player)
	person = Person.new()
	person.process_mode = Node.PROCESS_MODE_DISABLED
	person.sync_to_physics = false
	person.collision_mask = 0
	person.game = stage
	person.spec = {"stay":true,"spots":[{"at":[0.,0.]}]}
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .3
	shape.height = 1.75
	collider.shape = shape
	collider.position.y = .9
	person.add_child(collider)
	stage.add_child(person)
	person.figure = Node3D.new()
	person.figure.name = "VisualRoot"
	person.add_child(person.figure)
	var packed := load("res://first_watch/actors/male.glb") as PackedScene
	if not packed:
		quit(2)
		return
	var body := packed.instantiate()
	person.figure.add_child(body)
	life = body.get_node_or_null("AnimationPlayer") as AnimationPlayer
	skeleton = body.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if not life or not skeleton or not life.has_animation("walk"):
		quit(2)
		return
	person.life = life
	var clip := life.get_animation("walk")
	var pelvis := skeleton.get_bone_rest(skeleton.find_bone("pelvis"))
	check(skeleton.get_bone_count()==65,"actual existing original humanoid rig and walk clip")
	person.position = Vector3(59.8,.003,0)
	person.going = Vector3(85,0,0)
	person.walking = true
	person.play("walk")
	person.process_mode = Node.PROCESS_MODE_INHERIT
	await ticks(2)
	var start := person.position.x
	var phase := life.current_animation_position
	await ticks(3)
	check(person.position.x>start and person.position.x<Person.NEAR and life.active and phase_changed(phase),"near walker advances original clip and real position")
	for i in 60:
		if person.position.x>Person.NEAR+.15:
			break
		await ticks(1)
	start = person.position.x
	phase = life.current_animation_position
	await ticks(12)
	check(start>Person.NEAR and person.position.x>start and person.visible and life.active and phase_changed(phase),"continuous walk across the 60 m animation boundary")

	# A visible yet stationary distant actor retains the lower idle update
	# budget. A stopped actor does not keep moving in the expanded band.
	person.walking = false
	await ticks(2)
	start = person.position.x
	phase = life.current_animation_position
	await ticks(8)
	check(person.visible and not life.active and is_equal_approx(person.position.x,start) and not phase_changed(phase),"distant idle animation stays culled")

	# Existing 96 m movement cutoff still limits physical simulation.
	person.position = Vector3(100,.003,0)
	person.going = Vector3(110,0,0)
	person.walking = true
	await ticks(2)
	start = person.position.x
	phase = life.current_animation_position
	await ticks(8)
	check(person.visible and not life.active and is_equal_approx(person.position.x,start) and not phase_changed(phase),"visible but outside movement radius remains frozen as before")

	# Moving actors re-entering the simulation band resume actual motion,
	# without replacing the source animation or reauthoring the skeleton.
	person.position = Vector3(90,.003,0)
	await ticks(2)
	start = person.position.x
	phase = life.current_animation_position
	await ticks(8)
	check(person.position.x>start and life.active and phase_changed(phase),"walk resumes on return inside movement radius")
	person.position = Vector3(40,.003,0)
	person.walking = false
	await ticks(2)
	check(life.active,"existing near idle animation eligibility unchanged")
	check(life.current_animation=="walk" and life.get_animation("walk")==clip and skeleton.get_bone_rest(skeleton.find_bone("pelvis"))==pelvis,"no clip or rig replacement")
	print("PERSON_WALK_VISIBILITY_RESULT passed=%d failed=%d" % [passed,failed])
	stage.queue_free()
	await process_frame
	quit(0 if failed==0 else 1)
