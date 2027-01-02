class_name Hammer
extends SkeletonModifier3D

# Swings a hammer with the right arm, over whatever the rest of the body is playing.
const BEAT := .82
const RAISED := [Vector3(-.3,-.15,.8),Vector3(.02,.9,.35)]
const STRUCK := [Vector3(-.2,-.72,.55),Vector3(.12,-.12,1)]
static var tool: Mesh
var clock := randf()*BEAT
var fell := false
var body: Node3D
var held := MeshInstance3D.new()


# Give somebody a hammer, or take it away.
static func hold(who, on: bool) -> void:
	var has: bool = who.has_meta("hammer") and is_instance_valid(who.get_meta("hammer"))
	if on and not has:
		var found: Array = who.figure.find_children("*","Skeleton3D",true,false)
		if found.is_empty() or found[0].find_bone("RightLowerArm")<0:
			return
		var swing := Hammer.new()
		swing.body = who
		found[0].add_child(swing)
		found[0].add_child(swing.held)
		swing.held.mesh = shape()
		who.set_meta("hammer",swing)
	elif has and not on:
		who.get_meta("hammer").held.queue_free()
		who.get_meta("hammer").queue_free()
		who.remove_meta("hammer")


# An ash handle and a steel head, the grip at the origin and the handle along Y.
static func shape() -> Mesh:
	if tool:
		return tool
	var made := ArrayMesh.new()
	for row in [["BoxMesh",Vector3(.026,.34,.034),Vector3(0,.11,0),Color("7c5a37"),0.0,.8],["BoxMesh",Vector3(.042,.046,.13),Vector3(0,.27,.01),Color("6d6c69"),.8,.42]]:
		var box := BoxMesh.new()
		box.size = row[1]
		var kit := SurfaceTool.new()
		kit.append_from(box,0,Transform3D(Basis(),row[2]))
		kit.commit(made)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = row[3]
		paint.metallic = row[4]
		paint.roughness = row[5]
		made.surface_set_material(made.get_surface_count()-1,paint)
	tool = made
	return tool


func _process_modification_with_delta(delta: float) -> void:
	clock = fmod(clock+delta,BEAT)
	var t := clock/BEAT
	# A slow lift, a quick fall, and a moment's rest on the nail.
	var up := smoothstep(0,.55,t) if t<.62 else 1-pow((t-.62)/.16,2) if t<.78 else 0.0
	var struck := t>=.78 and not fell
	fell = t>=.78
	var bones := get_skeleton()
	var chain := [bones.find_bone("RightUpperArm"),bones.find_bone("RightLowerArm"),bones.find_bone("RightHand")]
	if -1 in chain:
		return
	var fore := Vector3.FORWARD
	for n in 2:
		var here := bones.get_bone_global_pose(chain[n])
		var now := (bones.get_bone_global_pose(chain[n+1]).origin-here.origin).normalized()
		fore = STRUCK[n].lerp(RAISED[n],up).normalized()
		if now.cross(fore).length()>.001:
			here.basis = Basis(Quaternion(now,fore))*here.basis
			bones.set_bone_global_pose(chain[n],here)
	# The handle stands off the forearm and the head leads the blow.
	var wrist := bones.get_bone_global_pose(chain[2]).origin
	var side := Vector3.RIGHT
	var shaft := fore.rotated(side,-1.05).normalized()
	held.transform = Transform3D(Basis(side,shaft,side.cross(shaft)).orthonormalized(),wrist+fore*.07)
	# The actual head of the visible hammer, after its current bone pose is
	# set, owns the contact. Keep this close enough to hear the real worker.
	if struck and is_instance_valid(body) and body.is_visible_in_tree() and is_instance_valid(held) and held.is_inside_tree() and not body.get_tree().paused and is_instance_valid(body.game.score) and is_instance_valid(body.game.player):
		var point := held.to_global(Vector3(0,.27,0))
		if point.is_finite() and point.distance_squared_to(body.game.player.global_position)<=16.0*16.0:
			body.game.score.bank.at("work.hammer",point,-6)
