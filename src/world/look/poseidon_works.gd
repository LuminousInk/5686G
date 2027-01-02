extends "res://world/look/works.gd"
# What the Ordo Machina has set round its engines at Poseidon: an altar, hangings, fires, mains and tar.
# Places are metres from the sector's origin. Trucks arrive at 0, 20. The control room is at -19, -27, its door to the south.
const SET := {
	"altar":[[-33.4,-17.4,24.,0.,1.]],
	"mains":[[-12.,-38.,182.,0.,1.],[-24.4,-38.4,182.,0.,1.],[-45.,-15.,8.,0.,1.],[-62.,-14.,4.,0.,1.],[14.,-20.,100.,0.,1.]],
	"fire_drum":[[-29.2,-15.4,0.,0.,1.15],[-36.6,-12.6,40.,0.,1.15],[-24.6,-15.6,80.,0.,1.15],[-14.4,-16.4,0.,0.,1.15],[-44.6,-45.,10.,0.,1.15],[-60.6,-45.6,10.,0.,1.15],[-76.4,-45.,10.,0.,1.15]],
	"drums":[[4.,-24.,30.,0.,1.],[-88.,-22.,120.,0.,1.],[-13.4,-12.6,10.,0.,1.],[-63.,7.,70.,0.,1.],[-43.4,-4.,80.,0.,1.],[-23.6,-3.,200.,0.,1.],[-51.,-43.6,10.,0.,1.],[-82.,-9.,0.,0.,1.],[-24.,18.6,50.,0.,1.]],
	"rubble_b":[[-28.,-36.,0.,0.,1.5],[-39.,-50.,80.,0.,1.5],[-86.,-47.,20.,0.,1.7],[-10.4,-30.,140.,0.,1.3]]}
const SOLID := {
	"altar":[Vector3(5.2,2.4,2.9),Vector3(0,1.2,0)],"mains":[Vector3(12.,1.,2.5),Vector3(6.,.5,0)],"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"drums":[Vector3(1.3,.9,1.3),Vector3(.25,.45,.2)]}
const SPILLS := [[7,-33.,-2.,20.,5.,"060505"],[7,-28.4,-1.4,80.,4.6,"060505"],[7,-37.6,-3.,140.,4.6,"060505"],[7,-73.,-1.6,0.,5.,"060505"],[7,-78.,-4.,90.,4.6,"060505"],[7,-68.,-2.,210.,4.6,"060505"],[7,-35.6,15.,40.,3.6,"0b0907"],[7,-35.6,37.,100.,3.6,"0b0907"],[7,-58.,15.,170.,3.6,"0b0907"],[7,-58.4,37.,20.,3.6,"0b0907"],[7,-12.,4.,60.,4.,"0b0907"],[7,-2.,-12.,200.,4.6,"0b0907"],[7,-48.,-34.,10.,4.6,"080706"]]


func _init() -> void:
	origin = Vector3(1460,0,7002)
	level = Vector2(-20,-18)
	pieces = SET
	solid = SOLID
	spills = SPILLS
	rust = 1.1
	ruddy = .5
	streaks = 1.
	upkeep = .35
	for d: Array in SET.fire_drum:
		fires.append([d[0],d[1],.82,Vector2(1.1,1.5),.30,true])
	glows = [[-33.,-16.,1.7,7.,1.8]]
	smoke = [[-64.,-160.,34.,150.,.7]]
	tall = ["altar","mains"]
	shady = ["altar","mains","hall_w","hall_s","hall_a","hall_b","hall_c","flare_a","flare_b","flare_c","catwalk","tank","jack_a","jack_b","beam_a","beam_b","beam_c","tanker","odessa"]
	flat = ["rubble_b"]


# The gas still burns at the top of the three stacks.
func light_flare(slot: Node3D, high: float) -> void:
	var at := global_transform.affine_inverse()*(slot.global_position+Vector3(0,high-.6,0))
	var flame := card(at,Vector2(6.5,11.),preload("res://world/look/fire.gdshader"))
	flame.name = "Flare"
	plume(at+Vector3(0,6.,0),Vector2(15.,46.),.55)
	glow(at+Vector3(0,3.,0),34.,5.)
	flames[-1].distance_fade_begin = 260.


# Lengths of crimson down the near side of the catwalk.
func hang(slot: Node3D) -> void:
	for x: float in [-27.,-15.,-3.,9.,21.,33.]:
		var node := MeshInstance3D.new()
		node.name = "hanging"
		node.mesh = meshes["hanging"]
		node.material_override = scrap
		node.lod_bias = .8 if phone else 2.
		node.visibility_range_end = 260.
		add_child(node,true)
		node.global_transform = slot.global_transform.orthonormalized()*Transform3D(Basis.IDENTITY,Vector3(x,4.,2.05))
