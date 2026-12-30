class_name Gear
extends RefCounted

# What each of the Horde wears and carries. Rows: piece, bone, place on the standing body, turn in degrees, size.
# Bodies face +Z. The pieces are named nodes in one file; without it they go to war bare.
const FILE := "res://archive/horde/gear.glb"
const L := "b_Left"
const R := "b_Right"
const TOOL := Vector3(65,0,0)
const HEAD := Vector3(0,2.2,.5)
const FACE := Vector3(0,2.08,.52)
const CHEST := Vector3(0,1.47,.36)
const FIST := Vector3(-.82,1.05,.38)
const SHOULDER := Vector3(.46,1.93,.13)
const SHIN := Vector3(.36,.42,.12)
const FLIP := Vector3(-1,1,1)
const BACK := Vector3(0,180,0)
const KIT := {
	"sprue":[["Mask","b_Head",Vector3(0,2.02,.03),Vector3.ZERO,.78],["Club",R+"Hand",Vector3(-.33,1.05,.12),TOOL,.82],
		["Pauldron",L+"UpperArm",Vector3(.17,1.8,-.07),Vector3.ZERO,.62],["Greave",R+"LowerLeg",Vector3(-.15,.45,-.03),Vector3.ZERO,.8]],
	"handler":[["HardHat","b_Head",Vector3(0,2.1,-.02),Vector3.ZERO,.68],["Pole",R+"Hand",Vector3(-.33,1.05,.12),Vector3(20,0,0),.95],
		["Cage","b_UpperChest",Vector3(0,1.62,-.24),Vector3.ZERO,.95],["Apron","b_Hips",Vector3(0,1.1,.09),Vector3.ZERO,.72],["Horn",L+"Hand",Vector3(.33,1.05,.1),Vector3(40,0,0),.7]],
	"doorman":[["Door","b_Hips",Vector3(.26,1.24,1.1),Vector3(0,8,0),1.12],["Pot","b_Head",HEAD,Vector3.ZERO,1.15],
		["Club",R+"Hand",FIST,TOOL,1.0],["Belt","b_Hips",Vector3(0,1.12,.15),Vector3.ZERO,1.58],["Greave",L+"LowerLeg",SHIN,Vector3.ZERO,1.5],["Greave",R+"LowerLeg",SHIN*FLIP,Vector3.ZERO,1.5]],
	"riveter":[["Riveter","b_UpperChest",Vector3(-.3,1.3,.85),Vector3(0,3,0),1.05],["Bottle","b_UpperChest",Vector3(.2,1.62,-.5),Vector3.ZERO,1.1],["Bottle","b_UpperChest",Vector3(-.2,1.62,-.5),Vector3.ZERO,1.1],
		["Mask","b_Head",FACE,Vector3.ZERO,1.3],["Apron","b_Hips",Vector3(0,1.02,.7),Vector3.ZERO,1.05]],
	"foreman":[["HardHat","b_Head",HEAD,Vector3.ZERO,1.2],["Standard","b_UpperChest",Vector3(0,1.75,-.52),Vector3(-5,0,0),1.05],["Hammer",R+"Hand",FIST,TOOL,1.0],
		["Horn",L+"Hand",FIST*FLIP,Vector3(40,0,0),1.0],["Apron","b_Hips",Vector3(0,1.0,.7),Vector3.ZERO,1.1],["Pauldron",L+"UpperArm",SHOULDER,Vector3.ZERO,1.15],["Belt","b_Hips",Vector3(0,1.12,.15),Vector3.ZERO,1.58]],
	"rammer":[["Ram","b_UpperChest",Vector3(-.62,1.25,.5),Vector3.ZERO,1.0],["Pot","b_Head",HEAD,Vector3.ZERO,1.15],["Breastplate","b_UpperChest",CHEST,Vector3.ZERO,1.5],
		["Pauldron",L+"UpperArm",SHOULDER,Vector3.ZERO,1.3],["Pauldron",R+"UpperArm",SHOULDER*FLIP,BACK,1.3],["Spikes",L+"UpperArm",Vector3(.46,2.0,.13),Vector3.ZERO,1.2],
		["Chains","b_Chest",Vector3(0,1.4,.14),Vector3.ZERO,1.6],["Greave",L+"LowerLeg",SHIN,Vector3.ZERO,1.5],["Greave",R+"LowerLeg",SHIN*FLIP,Vector3.ZERO,1.5]],
	"bessemer":[["Furnace","b_UpperChest",Vector3(0,1.6,-.42),Vector3.ZERO,1.1],["Maul",R+"Hand",FIST,TOOL,.92],["Crown","b_Head",HEAD,Vector3.ZERO,1.2],["Mask","b_Head",FACE,Vector3.ZERO,1.3],
		["Breastplate","b_UpperChest",CHEST,Vector3.ZERO,1.5],["Pauldron",L+"UpperArm",SHOULDER,Vector3.ZERO,1.35],["Pauldron",R+"UpperArm",SHOULDER*FLIP,BACK,1.35],
		["Spikes",L+"UpperArm",Vector3(.46,2.0,.13),Vector3.ZERO,1.2],["Spikes",R+"UpperArm",Vector3(-.46,2.0,.13),BACK,1.2],["Chains","b_Chest",Vector3(0,1.4,.14),Vector3.ZERO,1.6],["Apron","b_Hips",Vector3(0,1.1,.7),Vector3.ZERO,1.2]],
	"hound":[["Collar","b_Head",Vector3(0,.93,.42),Vector3(35,0,0),1.0]]
}
# Nobody at the works is quite the same green.
const HIDES := {"sprue":Color(.78,.72,.66),"handler":Color(.66,.64,.6),"doorman":Color(.66,.62,.68),"riveter":Color(.74,.62,.6),"foreman":Color(.6,.6,.56),
	"rammer":Color(.6,.55,.66),"bessemer":Color(.52,.47,.58),"hound":Color(.85,.8,.72)}
const CRACKS := "res://archive/yardlook/dirt_%s.webp"
static var shelf := {}
static var bodies := {}


static func dress(visual: Node3D, id: String) -> void:
	if not KIT.has(id) or not stocked():
		return
	var skeletons := visual.find_children("*","Skeleton3D",true,false)
	if skeletons.is_empty():
		return
	var sk: Skeleton3D = skeletons[0]
	stain(visual,HIDES[id],id in ["sprue","handler","hound"])
	for row in KIT[id]:
		var bone := sk.find_bone(row[1])
		if bone<0 or not shelf.has(row[0]):
			continue
		var hook := BoneAttachment3D.new()
		hook.name = "%s_%d" % [row[0],sk.get_child_count()]
		sk.add_child(hook)
		hook.bone_name = row[1]
		var piece := MeshInstance3D.new()
		piece.mesh = shelf[row[0]]
		piece.layers |= Visuals.BOUNCED
		var turn: Vector3 = row[3]
		var place := Transform3D(Basis.from_euler(turn*PI/180).scaled(Vector3.ONE*float(row[4])),row[2])
		piece.transform = sk.get_bone_global_rest(bone).affine_inverse()*place
		hook.add_child(piece)


static func stain(visual: Node3D, tint: Color, slim: bool) -> void:
	for part: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		if part.mesh and not slim:
			part.mesh = measured(part.mesh)
		for i in part.mesh.get_surface_count() if part.mesh else 0:
			var paint := part.mesh.surface_get_material(i) as BaseMaterial3D
			# The runners' own maps are finished work; only the big ones need their skin roughened.
			if paint and (paint.resource_name=="Hide" or paint.resource_name=="Rag" and not slim):
				part.set_surface_override_material(i,weathered(paint,tint) if not slim and ResourceLoader.exists(CRACKS % "color") else tinted(paint,tint))


# The same body with every point told where it sits when standing still, so dirt can be laid on in metres.
static func measured(mesh: ArrayMesh) -> ArrayMesh:
	if not bodies.has(mesh):
		var made := ImporterMesh.new()
		var flags := Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		for i in mesh.get_surface_count():
			var rows := mesh.surface_get_arrays(i)
			rows[Mesh.ARRAY_CUSTOM0] = (rows[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array().to_float32_array()
			rows[Mesh.ARRAY_CUSTOM1] = (rows[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array().to_float32_array()
			made.add_surface(Mesh.PRIMITIVE_TRIANGLES,rows,[],{},mesh.surface_get_material(i),mesh.surface_get_name(i),flags)
		made.generate_lods(25,60,[])
		var done := made.get_mesh()
		bodies[mesh] = done
		bodies[done] = done
	return bodies[mesh]


static func tinted(paint: BaseMaterial3D, tint: Color) -> BaseMaterial3D:
	paint = paint.duplicate()
	if paint.resource_name=="Hide":
		paint.albedo_color = tint
		paint.roughness = .74
		paint.normal_scale = 1.6
	return paint


static func weathered(paint: BaseMaterial3D, tint: Color) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://actors/horde_hide.gdshader")
	skin.resource_name = paint.resource_name
	for row in [["skin",paint.albedo_texture],["form",paint.normal_texture],["crack_c",load(CRACKS % "color")],["crack_n",load(CRACKS % "normal")],
			["tint",tint],["cloth",paint.resource_name=="Rag"],["own",randf()]]:
		skin.set_shader_parameter(row[0],row[1])
	return skin


static func stocked() -> bool:
	if shelf.is_empty() and ResourceLoader.exists(FILE,"PackedScene"):
		var box: Node = (load(FILE) as PackedScene).instantiate()
		for part: MeshInstance3D in box.find_children("*","MeshInstance3D",true,false):
			shelf[String(part.name)] = part.mesh
		box.free()
	return not shelf.is_empty()


# One worn piece, by name, or null.
static func worn(body: Node3D, piece: String) -> Node3D:
	for hook in body.find_children(piece+"_*","BoneAttachment3D",true,false):
		return hook.get_child(0) if hook.get_child_count() else null
	return null


# A piece comes off and falls where it was.
static func shed(body: Node3D, piece: String, way: Vector3) -> Node3D:
	var part := worn(body,piece)
	if not part:
		return null
	var at := part.global_transform
	part.get_parent().remove_child(part)
	var home := body.get_parent()
	home.add_child(part)
	part.global_transform = at
	var ground := Vector3(at.origin.x+way.x,body.position.y+.1,at.origin.z+way.z)
	var flat := Basis(Vector3.UP,randf()*TAU)*Basis(Vector3.RIGHT,-PI/2)*Basis.from_scale(at.basis.get_scale())
	var fall := part.create_tween()
	fall.tween_property(part,"global_transform",Transform3D(flat,ground),.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.tween_interval(20)
	fall.tween_callback(part.queue_free)
	return part
