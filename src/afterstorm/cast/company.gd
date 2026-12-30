extends RefCounted

# These actors fill vacant archive slots. All own one skin and share one
# movement library per source rig. The gameplay collision body stays in charge.
const Face = preload("res://afterstorm/cast/expression.gd")
const Sight = preload("res://afterstorm/cast/sight.gd")
const Turn = preload("res://afterstorm/cast/turn.gd")
const Sinew = preload("res://afterstorm/cast/sinew.gd")
const ROOT := "res://afterstorm/cast/"
const WOMEN := ["vance","reyes","baca","tran","wheelock","greer","ruth","town_c","town_e"]
const STRIDE := {"carry":3.0747,"carry_walk":1.4024,"advance":1.4024,"charge":5.8395}
const COLORS := [Color("ffffff"),Color("b2b7a3"),Color("cab4a6"),Color("999c9f")]
const ROLES := {
	"gunner":{"idle":"armed","run":"carry","attack":"volley"},
	"heavy":{"idle":"aim","run":"advance","attack":"aim"},
	"feral":{"idle":"feral","run":"charge","attack":"claw"},
	"slag":{"attack":"smash","attack2":"smash"},
	"wild":{"stand":"idle"},
}


static func mount(figure: Node3D, id: String, role := "") -> Node3D:
	var model := Visuals.mount(figure,{"mesh_path":ROOT+id+".glb"})
	if not model:
		return null
	var sex := "f" if id in WOMEN else "m"
	var path := ROOT+sex+".res"
	var skin := model.get_node_or_null("Performer/Skeleton3D") as Skeleton3D
	if not skin or not ResourceLoader.exists(path):
		model.free()
		return null
	var animator := AnimationPlayer.new()
	animator.name = "Motion"
	skin.get_parent().add_child(animator)
	animator.add_animation_library("",load(path) as AnimationLibrary)
	animator.set_meta("role",role)
	animator.set_meta("frame",sex)
	var body := figure.get_parent()
	var seed_value := String(body.name).hash() if role.is_empty() else (body.get_index()+57)*101
	if id in ["foreman","dealer"]:
		var pivot := Turn.new()
		pivot.bind(figure,skin)
		figure.set_meta("footwork",pivot)
	var expression := Face.new()
	expression.name = "Expression"
	expression.bind(skin,seed_value,id=="ghoul",id)
	if expression.acting:
		expression.acting.player = animator
	figure.set_meta("expression",expression)
	figure.set_meta("motion",animator)
	figure.set_meta("anatomy",skin)
	figure.set_meta("offset",float(seed_value%173)/173.)
	figure.set_meta("eye_level",1.605 if sex=="f" else 1.676)
	match id:
		"raider": _wear(skin,"Head","dust_wrap")
		"foreman":
			_wear(skin,"UpperChest","punch")
			_wear(skin,"Head","brim")
		"dealer":
			_wear(skin,"UpperChest","token")
			_wear(skin,"Head","readers")
	# The head has its own surface. Tint the workwear and keep faces intact.
	if not role.is_empty():
		var mesh: MeshInstance3D = skin.get_node("Clothes")
		var cloth := mesh.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		cloth.albedo_color = COLORS[seed_value%COLORS.size()]
		figure.set_meta("workwear",cloth)
		mesh.set_surface_override_material(0,cloth)
		if role in ["gunner","heavy"]:
			equip(figure)
	return model


static func _wear(skin: Skeleton3D, joint: String, prop: String) -> void:
	var socket := BoneAttachment3D.new()
	socket.bone_name = joint
	skin.add_child(socket)
	Visuals.mount(socket,{"mesh_path":ROOT+prop+".glb"})


static func enemy(figure: Node3D, spec: Dictionary) -> Node3D:
	if spec.archetype=="bot":
		var machine := Visuals.mount(figure,{"mesh_path":"res://afterstorm/workshop/signalman.glb"})
		if machine:
			figure.set_meta("signalman",true)
		return machine
	if spec.id=="gandy":
		var suit := mount(figure,"heavy","slag")
		if suit:
			suit.scale *= 1.285
			var helmet: Skeleton3D = figure.get_meta("anatomy")
			_wear(helmet,"Head","weld")
			_wear(helmet,"UpperChest","boiler")
			_wear(helmet,"LeftLowerArm","glove")
			_wear(helmet,"RightLowerArm","glove")
			_wear(helmet,"LeftHand","knuckles")
			_wear(helmet,"RightHand","knuckles")
			figure.get_parent().set_meta("hoist",helmet)
			figure.get_meta("motion").set_meta("stride",3.0747*1.285)
		return suit
	if spec.archetype=="ghoul":
		var scavenger := mount(figure,"ghoul","feral")
		if not scavenger:
			return null
		var lunge := preload("res://afterstorm/cast/lunge.gd").new()
		lunge.bind(figure.get_meta("anatomy"))
		figure.get_parent().set_meta("terrain_pose",lunge)
		if spec.id=="ghoul_hardened":
			_wear(figure.get_meta("anatomy"),"RightUpperArm","dressing")
			_wear(figure.get_meta("anatomy"),"LeftLowerArm","dressing")
		return scavenger
	if spec.archetype=="raider":
		if spec.id in ["heavy","conductor"]:
			return mount(figure,"heavy","heavy")
		var rifleman := mount(figure,"raider","gunner")
		if rifleman and spec.id=="raider_veteran":
			_wear(figure.get_meta("anatomy"),"Head","cap")
		return rifleman
	if spec.archetype in ["beast","deathclaw"]:
		var id: String = "longtooth" if spec.archetype=="deathclaw" else spec.id
		var animal := Visuals.mount(figure,{"mesh_path":ROOT+id+".glb"},["Skeleton3D"])
		if animal:
			var skin: Skeleton3D = animal.find_child("Skeleton3D",true,false)
			var player: AnimationPlayer = animal.find_child("AnimationPlayer",true,false)
			if not skin or not player:
				animal.free()
				return null
			player.set_meta("role","wild")
			player.set_meta("stride",float(spec.speed))
			var motion := Sinew.new()
			motion.bind(skin)
			figure.get_parent().set_meta("terrain_pose",motion)
			if skin.find_bone("Spur")>=0:
				var tip := BoneAttachment3D.new()
				tip.bone_name = "Spur"
				skin.add_child(tip)
				figure.get_parent().set_meta("stinger",tip)
		return animal
	return null


# Grip placement is the exact inverse of the solved wrist in combat.py.
static func equip(figure: Node3D) -> void:
	if not figure.has_meta("anatomy"):
		return
	if figure.has_meta("rifle"):
		figure.get_meta("rifle").show()
		return
	var skin: Skeleton3D = figure.get_meta("anatomy")
	var mount_point := BoneAttachment3D.new()
	mount_point.name = "Grip"
	mount_point.bone_name = "RightHand"
	skin.add_child(mount_point)
	var rifle := Visuals.mount(mount_point,{"mesh_path":ROOT+"switchback.glb"})
	if not rifle:
		mount_point.free()
		return
	rifle.transform = Transform3D(Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT).transposed(),Vector3(0,.093,.036))
	figure.set_meta("rifle",rifle)
	var pose := Sight.new()
	pose.bind(skin,rifle)
	figure.get_parent().set_meta("rifle_pose",pose)


static func flash(figure: Node3D, effect: Node3D) -> void:
	if figure.has_meta("rifle"):
		figure.get_meta("rifle").add_child(effect)
		effect.position = Sight.TIP
	else:
		figure.add_child(effect)
		if figure.has_meta("signalman"):
			effect.position = Vector3(-.52,1.09,.755)


static func animate(player: AnimationPlayer, action: String, again: bool, pace: float) -> bool:
	if not player.has_meta("role"):
		return false
	var role: String = player.get_meta("role")
	var label: String = ROLES.get(role,{}).get(action,action)
	if role=="slag" and action=="attack2" and player.speed_scale<.9:
		label = "heave" if player.speed_scale<.6 else "hammer"
	if not player.has_animation(label):
		return false
	if role=="wild":
		var clip := player.get_animation(label)
		clip.loop_mode = Animation.LOOP_LINEAR if label in ["idle","run"] else Animation.LOOP_NONE
	if again and player.current_animation==label:
		player.stop(true)
	if again or player.current_animation!=label:
		player.play(label,.084 if label in ["attack","claw","stagger"] else .16,pace)
	return true


static func gait(player: AnimationPlayer, speed: float, scale: float) -> bool:
	if player.has_meta("stride"):
		# A raging Tyrant reaches 12.075 m/s on a 4.2 m/s stride.
		player.speed_scale = clampf(speed/float(player.get_meta("stride")),.3,2.9)
		return true
	if not player.has_meta("role"):
		return false
	var clip := String(player.current_animation)
	if not STRIDE.has(clip):
		return false
	if clip in ["carry","carry_walk"]:
		var wanted := "carry_walk" if speed<1.84 else "carry"
		if wanted!=clip:
			player.play(wanted,.16)
			clip = wanted
	player.speed_scale = clampf(speed/(STRIDE[clip]*scale),.32,1.65)
	return true


static func pace(player: AnimationPlayer, id: String, speed: float) -> float:
	if not player.has_meta("frame"):
		return 1.
	var female: bool = player.get_meta("frame")=="f"
	var rate := 1.2946 if female else 1.4024
	if id=="run":
		rate = 3.1572 if female else 3.0747
	return speed/rate


static func dialogue(body: Node3D, focus: bool, words := "") -> void:
	if not is_instance_valid(body):
		return
	var figure := body.get_node_or_null("VisualRoot")
	if not figure or not figure.has_meta("expression"):
		return
	var face: Face = figure.get_meta("expression")
	face.focused = focus
	face.say(words)
	# People with a schedule choose the matching dialogue gesture themselves.
	if body.has_method("gesture"):
		return
	var animator: AnimationPlayer = figure.get_meta("motion")
	var label := "listen" if focus else "idle2"
	if not words.is_empty():
		label = ["talk","talk2","talk3"][words.hash()%3]
	if animator.has_animation(label):
		animator.play(label,.28)


# Start on actual audio playback, after the dialogue line has become visible.
static func voice(body: Node3D, words: String, levels: PackedFloat32Array, hz := 50.,
		source: AudioStreamPlayer3D = null) -> bool:
	if not is_instance_valid(body):
		return false
	var figure := body.get_node_or_null("VisualRoot")
	if not figure or not figure.has_meta("expression"):
		return false
	var face: Face = figure.get_meta("expression")
	face.say(words,levels,hz,source)
	return true


static func stop_voice(body: Node3D) -> void:
	if not is_instance_valid(body):
		return
	var figure := body.get_node_or_null("VisualRoot")
	if figure and figure.has_meta("expression"):
		var face: Face = figure.get_meta("expression")
		if face.voice:
			face.say("")
