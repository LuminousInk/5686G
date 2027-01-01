extends SceneTree

# Timing fixture only: real embedded public Quaternius authored clips are
# bound to test role names; these are not equipped campaign weapon poses.
# No new keyframes, body, equipment, combat event or persistent role mapping.
var passed := 0
var failed := 0
var person: Person
var adapter
var animator: AnimationPlayer
var skeleton: Skeleton3D

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print("AUTHORED_AIM_LOOP ", "PASS " if ok else "FAIL ",label)
	if ok:
		passed+=1
	else:
		failed+=1

func keys(clip: Animation) -> Array:
	var rows := []
	for i in clip.get_track_count():
		var times := []
		for j in clip.track_get_key_count(i):
			times.append([clip.track_get_key_time(i,j),clip.track_get_key_value(i,j)])
		rows.append([clip.track_get_path(i),clip.track_get_type(i),times])
	return rows

func bones() -> Array[Transform3D]:
	skeleton.force_update_all_bone_transforms()
	var result: Array[Transform3D] = []
	for i in skeleton.get_bone_count():
		result.append(skeleton.get_bone_global_pose(i))
	return result

func cue_and_return() -> bool:
	person.flash.show()
	adapter._physics_process(1./60.)
	person.flash.hide()
	var started: bool = adapter.state=="pass" and animator.current_animation=="pass"
	for i in ceili(animator.get_animation("pass").length*60.)+4:
		adapter._physics_process(1./60.)
		if adapter.state=="low":
			return started
	return false

func run() -> void:
	var home := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if home.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(home+"/"):
		quit(2)
		return
	person = Person.new()
	person.process_mode = Node.PROCESS_MODE_DISABLED
	person.spec = {"raid":{"clip":"aim"}}
	person.hiding = true
	root.add_child(person)
	person.figure = Node3D.new()
	person.add_child(person.figure)
	var stock := Node3D.new()
	person.figure.add_child(stock)
	person.flash = Node3D.new()
	person.figure.add_child(person.flash)
	person.flash.hide()
	var packed := load("res://first_watch/actors/male.glb") as PackedScene
	if not packed:
		quit(2)
		return
	var model := packed.instantiate() as Node3D
	if not model:
		quit(2)
		return
	animator = model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	skeleton = model.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if not animator or not skeleton:
		quit(2)
		return
	var binding := {"idle":"rest","walk":"walk","aim":"low","action":"pass","hurt":"take","down":"sit"}
	for clip: String in binding.values():
		if not animator.has_animation(clip):
			quit(2)
			return
	check(skeleton.get_bone_count()==65,"original 65-bone model and six existing authored test clips")
	var aim := animator.get_animation("low")
	var original_loop := aim.loop_mode
	var original_keys := keys(aim)
	var length := aim.length
	# Exercise the native LOOP_LINEAR configuration on this original clip,
	# never a synthesized pose or animation. Restore the imported flag below.
	aim.loop_mode = Animation.LOOP_LINEAR
	if not person.install_authored_presentation(model,binding,Vector3.ZERO,1.):
		quit(2)
		return
	adapter = person.authored_presentation
	check(adapter!=null and not stock.visible,"existing optional visual adapter installed only in isolated fixture")
	var wraps := 0
	var half_open := true
	var distinct := {}
	for i in ceili(length*60.)*3+3:
		var before: float = adapter.clock
		adapter._physics_process(1./60.)
		if adapter.clock<before:
			wraps+=1
		half_open = half_open and adapter.state=="low" and adapter.clock>=0. and adapter.clock<length and animator.current_animation=="low"
		if i%12==0:
			distinct[str(bones()[skeleton.find_bone("pelvis")])] = true
	check(wraps>=2 and half_open and distinct.size()>3,"authored linear aim test loop wraps and actual native bones change")
	check(cue_and_return() and adapter.clock<.034 and animator.current_animation=="low","action cue returns to the beginning of an authored aim loop")
	var phase: float = adapter.clock
	adapter._physics_process(1./60.)
	check(adapter.clock>phase and adapter.clock<length,"loop continues through the existing sampling path")

	# Same genuine source clip configured as a finite transition retains
	# the previous settled endpoint after a visual action cue.
	aim.loop_mode = Animation.LOOP_NONE
	check(cue_and_return() and is_equal_approx(adapter.clock,length),"finite one-shot aim retains original completed endpoint")
	var settled := bones()
	for i in 12:
		adapter._physics_process(1./60.)
	var stable := true
	var now := bones()
	for i in settled.size():
		stable = stable and settled[i].is_equal_approx(now[i])
	check(stable and is_equal_approx(adapter.clock,length),"finite native pose holds without authored-loop restart")
	aim.loop_mode = original_loop
	check(keys(aim)==original_keys and aim.length==length and aim.loop_mode==original_loop,"original authored clip keys and configuration restored")
	var detached := person.clear_authored_presentation()
	check(detached==model and detached.get_parent()==null and stock.visible,"original optional visibility and detached source restored")
	detached.free()
	person.queue_free()
	await process_frame
	print("AUTHORED_AIM_LOOP_RESULT passed=%d failed=%d" % [passed,failed])
	quit(0 if failed==0 else 1)
