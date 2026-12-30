class_name StormFolk
extends Node3D

# People: who sees it first, who says so, who goes indoors, and what the ones inside it look like.
const LINES := [
	[-140,"Deacon","South road. That's a mountain. We don't have a mountain."],
	[-116,"Quartermaster","Dirt storm, mile wide. Two minutes, about. Whatever you love, get it under a roof."],
	[-72,"Deacon","There go the ravens. Ravens can't read a clock and they still beat us."],
	[-54,"Quartermaster","Lamps up. If they can't see a lamp, folks walk in circles till they're bones."],
	[-11,"Deacon","Mouths shut. Here it is."],
	[24,"Deacon","Listen. That was a buckle. None of ours wear buckles.","raiders"],
	[Weather.HOLD+20,"Quartermaster","Well. Now we're all the one colour. Shake your guns out."]]
var storm
var game
var said := 0
var beat := 0.0
var eyes := {}


func _init(owner) -> void:
	storm = owner
	game = storm.game


func jumped() -> void:
	said = 0
	while said<LINES.size() and LINES[said][0]<storm.clock-2:
		said += 1


func _process(delta: float) -> void:
	while said<LINES.size() and storm.clock>=LINES[said][0]:
		if LINES[said].size()<4 or storm.came:
			game.news.say(LINES[said][1],LINES[said][2])
		said += 1
	light_eyes()
	beat -= delta
	if beat>0:
		return
	beat = 1
	if storm.clock>-126 and storm.clock<-44:
		stare()
	elif storm.clock>=-44:
		shelter(storm.clock<Weather.HOLD+16)


func near() -> Array:
	return game.people.here.values().filter(func(body): return is_instance_valid(body) and Vector2(body.global_position.x,body.global_position.z).length()<60)


# Work stops. Everybody looks the same way.
func stare() -> void:
	for body in near():
		if body.walking or body.busy or body.hiding or body.spec.get("clip","")=="sit":
			continue
		body.wait = maxf(body.wait,4)
		var to := atan2(-Weather.HEADING.x,-Weather.HEADING.y)
		if absf(angle_difference(body.figure.rotation.y,to))>.15:
			body.figure.create_tween().tween_property(body.figure,"rotation:y",body.figure.rotation.y+angle_difference(body.figure.rotation.y,to),randf_range(.5,1.4))
			body.play("look")


# The same posts they take in a raid. A raid's own call always wins.
func shelter(on: bool) -> void:
	if game.yard.defense.active:
		return
	for body in near():
		if not body.busy:
			body.alarm(on)


# Two points of lamplight on goggles or a visor, out ahead of any shape.
func light_eyes() -> void:
	for body in game.yard.defense.attackers:
		if is_instance_valid(body) and not eyes.has(body.get_instance_id()) and storm.core()>.2:
			eyes[body.get_instance_id()] = [body,pair(body)]
	var at: Vector3 = game.get_viewport().get_camera_3d().global_position if game.get_viewport().get_camera_3d() else Vector3.ZERO
	for id in eyes.keys():
		var row: Array = eyes[id]
		if not is_instance_valid(row[0]) or not is_instance_valid(row[1]):
			eyes.erase(id)
			continue
		var away: float = row[0].global_position.distance_to(at)
		var shine: float = storm.core()*exp(-away/lerpf(26,13,storm.gust)) if game.targets.has(row[0]) else 0.0
		row[1].visible = shine>.02
		for eye in row[1].get_children():
			eye.mesh.material.albedo_color.a = clampf(shine*1.6,0,1)


func pair(body: Node3D) -> Node3D:
	var big: bool = String(body.get_meta("enemy","")) in ["heavy","gandy","conductor","tyrant"]
	var hold: Node3D
	var bones := body.find_children("*","Skeleton3D",true,false)
	var tall := Creatures.middle(body).y-body.global_position.y
	for skeleton in bones:
		for i in skeleton.get_bone_count():
			if skeleton.get_bone_name(i).to_lower().trim_prefix("mixamorig_").trim_suffix(".x") in ["head","def-head","bip01 head"]:
				hold = BoneAttachment3D.new()
				hold.bone_name = skeleton.get_bone_name(i)
				skeleton.add_child(hold)
				break
		if hold:
			break
	var set_of := Node3D.new()
	(hold if hold else body).add_child(set_of)
	if hold:
		set_of.top_level = false
	else:
		set_of.position.y = tall*1.55
	for side in [-1,1]:
		var spark := ShotFx.sprite(.15 if big else .11,Color("ff7a22") if big else Color("ffc65c"),3.2)
		spark.mesh.material.disable_fog = true
		spark.set_meta("side",side)
		set_of.add_child(spark)
	# Placed in the body's own frame, so any skeleton will do.
	var face: Vector3 = body.global_basis*Vector3(0,0,-1)
	for spark in set_of.get_children():
		var side: Vector3 = body.global_basis.x*float(spark.get_meta("side"))*(.055 if big else .036)
		spark.global_position = set_of.global_position+face*(.2 if big else .13)+side+Vector3.UP*(.12 if hold else 0.0)
	return set_of


func finish() -> void:
	for row in eyes.values():
		if is_instance_valid(row[1]):
			row[1].queue_free()
	if not game.yard.defense.active:
		for body in near():
			body.alarm(false)
