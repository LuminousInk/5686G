extends "res://world/look/works.gd"
# What lies round the reactors at Comanche Peak: the fence, the gate board, fuel casks, transformers and the lines that led away.
# Places are metres from the sector's origin. Trucks arrive at 0, 20. The reactors stand at x -53 and 23, z -42, their doors to the south.
const SET := {
	"sign":[[11.,9.,-22.,0.,1.15]],
	"fence_a":[[-63.,3.2,2.,0.,1.],[-51.,3.,0.,0.,1.],[-45.,3.2,-2.,0.,1.],[-33.,3.,3.,0.,1.],[17.,2.6,0.,0.,1.],[29.,2.8,-2.,0.,1.],[41.,2.6,0.,0.,1.]],
	"fence_b":[[-57.,3.,0.,0.,1.],[-39.,3.2,0.,0.,1.],[11.,2.8,2.,0.,1.],[23.,2.6,0.,0.,1.],[35.,2.6,1.,0.,1.]],
	"cask_a":[[-3.,-47.,10.,0.,1.],[1.2,-51.4,-20.,0.,1.],[-3.2,-55.8,0.,0.,1.],[1.,-60.2,15.,0.,1.]],
	"cask_b":[[1.,-47.2,-10.,0.,1.],[-3.,-51.4,5.,0.,1.],[1.2,-55.8,30.,0.,1.],[-3.,-60.2,-6.,0.,1.]],
	"transformer":[[47.,-30.,90.,0.,1.],[47.,-37.,90.,0.,1.],[47.,-44.,90.,0.,1.],[-77.,-32.,-90.,0.,1.],[-77.,-40.,-90.,0.,1.]],
	"pylon":[[62.,-36.,90.,0.,1.],[70.,16.,80.,0.,1.],[-94.,-36.,90.,0.,1.]],
	"drums":[[44.6,-24.,80.,0.,1.],[-31.,-22.6,30.,0.,1.],[-33.4,-22.,100.,0.,1.],[-4.,-23.6,200.,0.,1.],[2.4,-21.6,60.,0.,1.],[-29.6,-58.,0.,0.,1.]],
	"rubble_a":[[30.,-68.4,0.,0.,2.],[36.6,-67.4,120.,0.,1.9],[24.,-68.6,40.,0.,1.7],[41.,-69.,200.,0.,1.6]],
	"rubble_b":[[-36.,-64.6,20.,0.,1.3],[-62.,-22.,70.,0.,1.3],[27.,-66.,0.,0.,1.6],[33.6,-65.,60.,0.,1.5],[-46.,-22.6,0.,0.,1.2],[-10.6,-27.6,80.,0.,1.2]]}
const SOLID := {
	"sign":[Vector3(6.2,2.6,.6),Vector3(0,1.3,0)],"fence_a":[Vector3(6.,2.5,.25),Vector3(0,1.25,0)],"fence_b":[Vector3(6.,2.,.6),Vector3(0,1.,.2)],"cask_a":[Vector3(2.6,4.8,2.6),Vector3(0,2.4,0)],"cask_b":[Vector3(2.6,4.8,2.6),Vector3(0,2.4,0)],
	"transformer":[Vector3(5.2,3.,3.8),Vector3(0,1.5,0)],"pylon":[Vector3(6.,3.,6.),Vector3(0,1.5,0)],"drums":[Vector3(1.3,.9,1.3),Vector3(.25,.45,.2)],"rubble_a":[Vector3(3.6,.9,3.6),Vector3(0,.45,0)]}
const SPILLS := [[7,-20.,-14.,20.,5.,"1a1a16"],[7,-50.,-20.,130.,4.6,"1a1a16"],[7,24.,-19.,210.,4.6,"1a1a16"],[7,-14.,-44.,40.,5.,"1f1d17"],[7,45.,-37.,10.,4.,"100f0c"],[7,-32.,-24.,80.,3.,"2b3a1c"]]
const LIVE := Color(.34,1.,.84)


func _init() -> void:
	origin = Vector3(-3158,0,-3672)
	level = Vector2(-14,-26)
	pieces = SET
	solid = SOLID
	spills = SPILLS
	rust = 1.
	ruddy = .55
	streaks = 1.
	tall = ["sign","fence_a","fence_b","cask_a","cask_b","transformer","pylon"]
	shady = ["sign","fence_a","fence_b","cask_a","cask_b","transformer","pylon","tower_a","tower_b","dome_a","dome_b","rubble_a"]
	flat = ["rubble_b"]


func here(slot: Node3D, at: Vector3) -> Vector3:
	return global_transform.affine_inverse()*(slot.global_transform.orthonormalized()*at)


# Steam from both towers, pale and slow.
func breathe(slot: Node3D) -> void:
	var node := card(here(slot,Vector3(0,50.,0)),Vector2(86.,100.),preload("res://world/look/smoke.gdshader"))
	node.name = "Steam"
	node.material_override.set_shader_parameter("thick",.62)
	node.material_override.set_shader_parameter("dark",Color(.52,.53,.50))
	node.material_override.set_shader_parameter("lit",Color(.96,.95,.90))


# The split in the containment lights the concrete round it.
func crack(slot: Node3D) -> void:
	glow(here(slot,Vector3(5.2,16.,15.2)),11.,3.2,LIVE)
	flames[-1].distance_fade_begin = 160.


func fill(slot: Node3D) -> void:
	var node := MeshInstance3D.new()
	node.name = "Water"
	node.mesh = meshes["water"]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/look/pool.gdshader")
	mat.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 420.
	add_child(node)
	node.global_transform = slot.global_transform.orthonormalized()*Transform3D(Basis.IDENTITY,Vector3(0,.18,0))
	for x: float in [-32.,0.,32.]:
		glow(here(slot,Vector3(x,3.,4.)),30.,2.2,LIVE)
		flames[-1].distance_fade_begin = 200.
