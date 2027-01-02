extends "res://world/look/works.gd"
# What lies in and round the River Walk. Places are metres from the sector's origin; the canal runs along x -51 from z -44 to 40, with a walk
# on each bank from 5 to 10 metres out. A way 2.4 metres wide stays open down the middle of the canal.
const BANK := .38	# the walks are this much higher than the canal's bed
const SET := {
	"jam_a":[[-53.9,26.4,0.,0.,1.],[-48.1,12.2,130.,0.,1.],[-54.,-15.8,70.,0.,1.]],
	"jam_b":[[-47.7,26.6,40.,0.,1.],[-54.3,1.,200.,0.,1.],[-47.6,-28.6,310.,0.,1.],[-54.2,-40.4,90.,0.,1.]],
	"barge":[[-54.3,-29.6,4.,0.,1.],[-47.8,-1.8,171.,0.,1.]],
	"block_a":[[-54.2,19.2,0.,0.,1.],[-47.8,-22.8,180.,0.,1.]],
	"block_b":[[-47.8,-9.4,0.,0.,1.],[-54.2,5.,180.,0.,1.]],
	"den_a":[[-54.,11.6,0.,0.,1.],[-47.8,34.6,80.,0.,1.]],
	"den_b":[[-54.,33.8,0.,0.,1.],[-47.7,-37.4,140.,0.,1.]],
	"cafe_a":[[-59.7,26.2,0.,BANK,.9],[-42.3,-16.4,70.,BANK,.9],[-59.6,-32.,140.,BANK,.9]],
	"cafe_b":[[-42.3,11.8,30.,BANK,.9],[-59.7,-1.8,100.,BANK,.9],[-42.2,-29.6,200.,BANK,.9]],
	"flags_a":[[-51.,26.,0.,3.95,1.],[-51.,-2.,0.,3.95,1.],[-51.,-30.,0.,3.95,1.]],
	"flags_b":[[-51.,12.,180.,3.95,1.],[-51.,-16.,180.,3.95,1.]],
	"standard":[[-61.,-46.,0.,0.,1.],[-41.,-46.,0.,0.,1.],[-75.4,31.2,0.,0.,1.],[-84.6,31.2,0.,0.,1.]],
	"candles":[[-58.4,-45.6,180.,0.,1.],[-43.6,-45.6,180.,0.,1.],[-80.,31.4,0.,0.,1.]],
	"stores":[[-39.,-43.,90.,0.,1.],[-75.,20.6,90.,0.,1.]],
	"casks":[[-63.6,-45.4,0.,0.,1.],[-75.2,24.2,0.,0.,1.]],
	"tent":[[-70.4,-52.,30.,0.,1.]],
	"cart":[[-28.6,-31.,70.,0.,1.]]}
const SOLID := {
	"jam_a":[Vector3(2.2,1.2,2.2),Vector3(0,.6,0)],"jam_b":[Vector3(1.7,1.,1.7),Vector3(0,.5,0)],"barge":[Vector3(2.5,1.,7.4),Vector3(0,.5,0)],
	"block_a":[Vector3(3.3,1.9,.7),Vector3(0,.95,0)],"block_b":[Vector3(3.3,1.9,.7),Vector3(0,.95,0)],"cafe_a":[Vector3(1.1,.7,1.1),Vector3(0,.35,0)],"cafe_b":[Vector3(1.1,.7,1.1),Vector3(0,.35,0)],
	"standard":[Vector3(.4,3.,.4),Vector3(0,1.5,0)],"candles":[Vector3(1.5,.4,.55),Vector3(0,.2,0)],"stores":[Vector3(2.6,.8,1.1),Vector3(.1,.4,.1)],"casks":[Vector3(1.1,.9,1.),Vector3(.28,.45,.25)],
	"tent":[Vector3(3.4,1.6,5.),Vector3(0,.8,0)],"cart":[Vector3(1.2,1.2,2.),Vector3(0,.6,0)]}


func _init() -> void:
	origin = Vector3(-921,0,7365)
	level = Vector2(-51,0)
	pieces = SET
	solid = SOLID
	stone = "limestone"
	stone_metres = 2.1
	rust = 1.
	ruddy = .8
	streaks = .5
	upkeep = .2
	tall = ["barge","standard","flags_a","flags_b","tent","block_a","block_b"]
	shady = ["needle","barge","standard","block_a","block_b","jam_a","back_8","back_11","back_15","back_18","back_8b","back_11b","back_15b","back_18b"]
	flat = ["candles","flags_a","flags_b","den_a","den_b"]
	crisp = ["flags_a","flags_b"]


# The street side of the terraces. Their heights go in turn, as in paseo.gd: 8 and 15.2 metres to the west, 18.8 and 11.6 to the east.
func backs(relief: Callable, packed: PackedScene) -> void:
	if not meshes.has("back_8"):
		learn(packed)
	var y: float = relief.call(origin.x-51.,origin.z)
	for i in 6:
		for side: float in [-1.,1.]:
			# One of each three has its name on it still.
			var id: String = (["back_8","back_15"] if side<0. else ["back_18","back_11"])[i%2]+("" if i/2==1 else "b")
			hang(id,Vector3(-51.+side*18.4,y,-37.+14.*i),side*PI/2.)
	hang("end_8",Vector3(-65.4,y,-44.),PI)
	hang("end_18",Vector3(-36.6,y,-44.),PI)
	hang("end_15",Vector3(-65.4,y,40.),0.)
	hang("end_11",Vector3(-36.6,y,40.),0.)


func hang(id: String, at: Vector3, turn: float) -> void:
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = meshes[id]
	node.material_override = scrap
	node.transform = Transform3D(Basis(Vector3.UP,turn),at)
	node.lod_bias = 1.5 if phone else 3.
	node.visibility_range_end = 260. if phone else 420.
	if phone and not id in shady:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node,true)


func here(slot: Node3D, at: Vector3) -> Vector3:
	return global_transform.affine_inverse()*(slot.global_transform.orthonormalized()*at)


# The Sisters' fire, up on the gallery.
func watch(slot: Node3D) -> void:
	for a: float in [.5,2.8]:
		var at := here(slot,Vector3(cos(a)*7.9-1.5,58.5,sin(a)*7.9))
		card(at,Vector2(1.7,2.5),preload("res://world/look/fire.gdshader")).name = "Fire"
		plume(at+Vector3(0,1.6,0),Vector2(5.,17.),.55)
		glow(at+Vector3(0,1.,0),12.,2.4)
		flames[-1].distance_fade_begin = 400.
