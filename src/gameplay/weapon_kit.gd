extends RefCounted

# Existing First Watch Quaternius props. The item IDs, archive paths and stats
# remain authoritative. Ember and Zenith share the longarm in this kit.
const KITS := {
	"ember":{"prop":"longarm","scale":.51,"hip":Vector3(.18,-.24,-.39),"eye":.565},
	"rattler":{"prop":"smg","scale":.51,"hip":Vector3(.17,-.22,-.34),"eye":.39},
	"sundog":{"prop":"shotgun","scale":.58,"hip":Vector3(.18,-.207,-.405),"eye":.445},
	"arcwell":{"prop":"pistol","scale":.46,"hip":Vector3(.137,-.168,-.46),"eye":.48},
	"zenith":{"prop":"longarm","scale":.57,"hip":Vector3(.165,-.263,-.525),"eye":.61}
}
# Original mesh space, +Z forward. Use the visual tip, not the bounding box
# (the pistol has an off-centre blade). The rear grip is at the export origin.
const MARKS := {
	"longarm":{"tip":Vector3(0,.2033,1.0193),"top":.3213,"support":Vector3(0,.113,.50)},
	"smg":{"tip":Vector3(0,.2044,.7936),"top":.2752,"support":Vector3(0,.135,.435)},
	"shotgun":{"tip":Vector3(0,.1604,.9674),"top":.2213,"support":Vector3(0,.041,.593)},
	"pistol":{"tip":Vector3(0,.1504,.5101),"top":.2259,"support":Vector3(0,-.048,.06)}
}


static func has_mesh(model: Node3D) -> bool:
	var meshes := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	return meshes.any(func(part): return part.mesh and part.mesh.get_surface_count()>0)


# Keep the validated instance. Switching should never load the same scene twice.
static func authored(spec: Dictionary) -> Node3D:
	var path: String = spec.get("mesh_path","")
	if path.is_empty() or not ResourceLoader.exists(path,"PackedScene"):
		return null
	var packed := load(path) as PackedScene
	var raw: Node = packed.instantiate() if packed else null
	var model := raw as Node3D
	if not model:
		if is_instance_valid(raw):raw.free()
		return null
	if has_mesh(model) and RiggedGun.compatible(spec.id,model):
		return model
	model.free()
	return null


static func _prop(parent: Node3D, path: String) -> Node3D:
	var model := Visuals.mount(parent,{"mesh_path":path})
	if model and not has_mesh(model):
		model.free()
		return null
	return model


static func mount(parent: Node3D, fit: Dictionary, player: bool) -> Node3D:
	var model := _prop(parent,"res://first_watch/kit/%s.glb" % fit.prop)
	if not model:
		return null
	var marks: Dictionary = MARKS[fit.prop]
	model.basis = Basis(Vector3.UP,PI if player else 0.0).scaled(Vector3.ONE*fit.scale)
	Visuals.pivot(parent,"MuzzlePoint",model.transform*marks.tip)
	return model


static func aimed(fit: Dictionary) -> Vector3:
	# Leave the centre of the sight picture clear, including the rear stock.
	return Vector3(0,-MARKS[fit.prop].top*fit.scale-.004,-fit.eye)


# PlotGuards supplies the aiming pose. Mount a world prop without camera hands
# or lens overrides. Keep the original Ember pose whenever its scene is present.
static func guard(sk: Skeleton3D, joint: String, archive: String, glare: Node3D) -> bool:
	var hand := sk.get_bone_global_pose(sk.find_bone(joint))
	var hook := BoneAttachment3D.new()
	sk.add_child(hook)
	hook.bone_name = joint
	var grip := Visuals.pivot(hook,"Carried")
	var model := _prop(grip,archive)
	if model:
		grip.transform = hand.affine_inverse()*Transform3D(Basis(Vector3.UP,PI),hand.origin+Vector3(.03,.03,-.18))
	else:
		if not mount(grip,KITS.ember,false):
			hook.free()
			return false
		var finger := sk.find_bone("RightMiddleProximal" if joint=="RightHand" else "middle_01_r")
		var palm := hand.origin+Vector3(.025,.015,.075)
		if finger>=0:
			palm = hand.origin.lerp(sk.get_bone_global_pose(finger).origin,.82)
		grip.transform = hand.affine_inverse()*Transform3D(Basis.IDENTITY,palm)
	var tip := grip.find_child("MuzzlePoint",true,false) as Node3D
	if glare and tip:
		glare.reparent(tip,false)
		glare.transform = Transform3D.IDENTITY
		# The archived Ember faces -Z. The guard's flash travels along +Z.
		if model:
			glare.rotation.y = PI
	return true
