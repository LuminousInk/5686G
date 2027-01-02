extends RefCounted
# Source-defined original ward and well, with external actor roles held until admitted.
const Art = preload("res://world/owner_mission/kit.gd")
const IRON := "46362f"
const PIPE := "8c5336"
const CREAM := "deb77a"
var body := StaticBody3D.new()
var art := Art.new()
var dust := preload("res://world/owner_mission/dust.gd").new()
var world
var datum: Vector3
var held_roles := []

func begin(corridor,parent: Node3D) -> void:
	world = corridor
	datum = world.sectors.location("mission",[0,0,0])
	body.name = "OriginalMissionCourtyard"
	body.set_meta("owner_original_mission_geometry",true)
	parent.add_child(body)
	body.global_position = datum
	art.slot = "hospital"

func at(x: float,z: float) -> Vector3:
	return world.sectors.location("mission",[x,0,z])-datum

func hire(key: String,who: String,x: float,z: float,yaw: float,line: String,offer := "",loadout := "",lift := 0.) -> void:
	# Record exact missing role without placing a stand-in or granting resources.
	held_roles.append([key,who,x,z,yaw,line,offer,loadout,lift])

func part(style: String,p: Vector3,d: Vector3,tint: String,basis := Basis.IDENTITY,solid := false) -> void:
	art.place(style,p,d,tint,basis)
	if solid:
		shape(p,d,basis)

func finish() -> void:
	var root := Node3D.new()
	root.name = "OriginalCourtyardArt"
	body.add_child(root)
	art.publish(root,"wayfinding",Vector3.ONE)
	dust.finish(body)
	body.set_meta("held_exact_actor_roles",held_roles)

func shape(p: Vector3,d: Vector3,basis := Basis.IDENTITY) -> void:
	var box := BoxShape3D.new()
	box.size = d
	var owner := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner,Transform3D(basis,p))
	body.shape_owner_add_shape(owner,box)


func plank_sign(at_sign: Vector3,text: String,w: float,background: String,yaw := 0.,h := .78) -> void:
	var front := Basis(Vector3.UP,yaw)
	part("steel",at_sign,Vector3(w,h,.14),background,front)
	for s: float in [-1.,1.]:
		part("steel",at_sign+front*Vector3(0,s*(h*.5-.037),.075),Vector3(w+.08,.055,.044),CREAM,front)
		for sy: float in [-1.,1.]:
			part("round",at_sign+front*Vector3(s*(w*.5-.097),sy*(h*.5-.12),.085),Vector3.ONE*.057,PIPE)
	var label := Label3D.new()
	label.name = "HandLettering"
	label.font = preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
	label.text = text
	label.font_size = 90
	label.outline_size = 2
	label.modulate = Color("ffdfa3")
	var dims := label.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,90)
	label.pixel_size = minf((w-.38)/dims.x,.79*h/dims.y)
	label.position = at_sign+front.z*.106
	label.basis = front
	label.visibility_range_end = 236.
	body.add_child(label)


