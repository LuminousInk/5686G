extends "res://world/look/works.gd"
# What lies round Belton Dam: the gates over the weir, the main, rock at the ends, the lake's leavings, the ghouls' beds and Ironhide's charges.
# Places are metres from the sector's origin. Trucks arrive at 0, 20. Ground falls away to the west.
const SET := {
	"penstock":[[-19.,-5.4,-8.,.1,1.]],
	"bank":[[32.6,-13.6,-8.,-.6,1.]],
	"slip":[[-33.4,-12.4,188.,-.8,1.]],
	"charges":[[-15.6,-8.4,20.,0.,1.15],[-10.4,-8.6,70.,0.,1.15],[16.,-8.4,0.,0.,1.15],[-16.4,6.,40.,0.,1.]],
	"plunger":[[-12.4,8.8,-30.,0.,1.]],
	"bulwark_a":[[-13.,14.,-20.,0.,1.]],
	"bulwark_b":[[-19.,25.,40.,0.,1.]],
	"fire_drum":[[-11.,6.2,0.,0.,1.15]],
	"drums":[[-18.6,1.6,70.,0.,1.],[19.8,-7.6,10.,0.,1.]],
	"pike":[[-7.6,12.8,10.,0.,1.15],[-16.4,23.4,-20.,0.,1.15]],
	"totem_b":[[-9.,16.2,0.,0.,.9]],
	"skiff":[[13.6,4.,118.,0.,1.],[-9.6,-26.,40.,0.,1.],[20.,-31.,200.,0.,1.1]],
	"driftwood_a":[[22.,-5.4,12.,0.,1.],[6.,-24.6,80.,0.,1.],[-20.,-23.,0.,0.,1.1],[27.,14.,40.,0.,.8]],
	"driftwood_b":[[10.2,-7.6,50.,0.,1.],[-3.,-27.,10.,0.,1.2],[30.,-24.,110.,0.,1.1],[-36.,8.,70.,0.,1.]],
	"bedding":[[2.8,-7.4,10.,0.,1.],[-3.4,-7.2,80.,0.,1.],[-.4,-21.4,30.,0.,1.]],
	"bones":[[-6.4,-5.6,0.,0.,1.1],[6.6,-5.,70.,0.,1.1],[1.,-4.4,200.,0.,1.]],
	"rubble_a":[[24.6,-7.,0.,0.,1.8],[-24.,-7.2,90.,0.,1.7],[11.,-19.4,40.,0.,1.9],[-12.,-19.,10.,0.,1.9],[-35.,-19.,10.,0.,2.]],
	"rubble_b":[[7.8,-8.6,0.,0.,1.5],[-7.9,-8.8,70.,0.,1.5],[29.6,-5.,120.,0.,1.7],[-19.,-17.6,20.,0.,1.6],[17.6,1.6,40.,0.,1.]],
	"cage":[[3.1,-11.6,15.,8.6,1.35]]}
const SOLID := {
	"penstock":[Vector3(17.,2.1,1.7),Vector3(8.5,1.05,0)],"bank":[Vector3(9.,5.,6.),Vector3(5.,2.,0)],"charges":[Vector3(1.1,.9,1.1),Vector3(0,.45,0)],"plunger":[Vector3(1.,1.,.7),Vector3(0,.5,0)],
	"bulwark_a":[Vector3(5.2,3.8,.9),Vector3(0,1.9,-.3)],"bulwark_b":[Vector3(5.2,3.8,.9),Vector3(0,1.9,-.3)],"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"drums":[Vector3(1.3,.9,1.3),Vector3(.25,.45,.2)],"totem_b":[Vector3(.5,4.,.5),Vector3(0,2.,0)],
	"skiff":[Vector3(1.3,.9,4.2),Vector3(0,.45,0)],"driftwood_a":[Vector3(3.4,.6,1.8),Vector3(0,.3,0)],"driftwood_b":[Vector3(2.4,.5,1.4),Vector3(0,.25,0)]}
const SPILLS := [[7,0.,-7.,30.,6.,"1a1c12"],[7,-13.,-6.6,80.,5.,"17170f"],[7,12.,-7.,140.,4.,"1f1d14"],[7,-15.,6.,10.,3.4,"100d0a"],[7,-14.,1.,210.,4.4,"17170f"],[7,4.,2.,60.,4.,"1f1a12"]]


func _init() -> void:
	origin = Vector3(-403,0,105)
	level = Vector2(0,-9)
	pieces = SET
	solid = SOLID
	spills = SPILLS
	rust = 1.05
	ruddy = .42
	streaks = 1.
	fires = [[-11.,6.2,.82,Vector2(1.1,1.5),.34,true]]
	tall = ["bank","slip","penstock","bulwark_a","bulwark_b","totem_b","skiff","gates"]
	shady = ["penstock","bulwark_a","bulwark_b","skiff","gates","mono_w","mono_a","mono_b","mono_e","spillway","powerhouse","driftwood_a","brute_b"]
	flat = ["rubble_b","bones","bedding"]


# The crest is level, so blocks lower on the hill are drawn taller than the block that stops you. Shots should stop up there too.
func raise(slot: Node3D, high: float) -> void:
	var stands: float = slot.get_meta("fallback_greybox").size[1]
	if high>stands:
		block(global_transform.affine_inverse()*slot.global_transform.orthonormalized(),Vector3(12.6,high-stands,4.6),Vector3(0,(high+stands)*.5,-.9))


# Piers, footbridge and two curved gates over the weir.
func gate_house(slot: Node3D) -> void:
	var node := MeshInstance3D.new()
	node.name = "gates"
	node.mesh = meshes["gates"]
	node.material_override = scrap
	node.lod_bias = .6 if phone else 1.5
	node.visibility_range_end = 420.
	add_child(node)
	node.global_transform = slot.global_transform.orthonormalized()
	for x in [-5.9,0.,5.9]:
		block(node.transform,Vector3(1.4 if x!=0. else 1.,12.,6.),Vector3(x,6.,-.2))
