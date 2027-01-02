extends "res://world/look/works.gd"
# Round and inside the Super-Duper Mart. Places are metres from the sector's origin; the sales floor's middle is 20 metres east of it.
# The way in is the ramp, x 17 to 23 from z 29 up to the door at z 16. It stays open, and so does a way round every row of shelves.
const SET := {
	"pylon":[[35.,35.,-14.,0.,1.]],
	"post_a":[[6.,38.,20.,0.,1.]],
	"post_b":[[43.,47.,200.,0.,1.]],
	"corral":[[30.,45.,96.,0.,1.]],
	"cartwall":[[27.2,31.4,-22.,0.,1.],[13.2,30.6,24.,0.,1.]],
	"tipped":[[12.,38.,40.,0.,1.],[27.6,53.,160.,0.,1.]],
	"fire_drum":[[25.,33.6,0.,0.,1.1]],
	"drums":[[9.,31.,0.,0.,1.],[-9.,22.,70.,0.,1.]],
	"tyres":[[30.,30.,0.,0.,1.],[2.,45.,80.,0.,1.]],
	"trash_a":[[22.,35.,0.,0.,1.],[33.,50.,90.,0.,1.]],
	"trash_b":[[16.,41.,40.,0.,1.]],
	"rubble_b":[[-1.6,20.,0.,0.,1.6],[3.4,18.6,60.,0.,1.3],[47.,20.,0.,0.,1.4]]}
# On the sales floor, by their height over it.
const SHOP := {
	"fall":[[3.4,-10.8,10.,0.,1.]],
	"coolers_a":[[14.2,-14.9,0.,0.,1.],[23.6,-14.9,0.,0.,1.],[33.,-14.9,0.,0.,1.]],
	"coolers_b":[[18.9,-14.9,0.,0.,1.],[28.3,-14.9,0.,0.,1.]],
	"till_a":[[9.6,12.7,0.,0.,1.]],
	"till_b":[[13.,12.7,0.,0.,1.]],
	"till_c":[[31.2,12.7,0.,0.,1.],[36.,12.7,4.,0.,1.]],
	"claim":[[27.,11.9,-4.,0.,1.]],
	"meats":[[29.6,-8.,0.,4.7,1.]],
	"dairy":[[20.,-8.,0.,4.7,1.]],
	"cans":[[10.5,6.,0.,4.7,1.]],
	"tubes":[[24.,5.,20.,7.6,1.],[11.,-3.,200.,7.6,1.],[38.,-6.,80.,7.6,1.]],
	"den":[[39.4,-11.4,0.,0.,1.1],[41.,-6.6,120.,0.,1.],[37.4,-7.4,60.,0.,.8]],
	"litter_a":[[8.4,-1.,0.,0.,1.],[23.,-4.,10.,0.,1.],[30.,9.,90.,0.,1.],[17.4,7.,0.,0.,1.]],
	"litter_b":[[12.6,4.,0.,0.,1.],[27.6,1.,0.,0.,1.],[36.6,2.,0.,0.,1.],[17.6,-7.,20.,0.,1.],[22.4,-12.2,90.,0.,1.]],
	"bones":[[38.,-9.6,0.,0.,1.1],[30.,-4.,90.,0.,1.],[20.4,-9.,30.,0.,1.]],
	"tipped":[[39.6,6.,200.,0.,1.]],
	"trash_a":[[21.6,3.,0.,0.,1.],[10.4,2.,60.,0.,1.]],
	"trash_b":[[29.4,3.4,0.,0.,1.],[20.,11.,140.,0.,.8],[39.6,0.,30.,0.,1.]],
	"rubble_b":[[1.,-5.6,0.,0.,1.1]]}
const SOLID := {
	"pylon":[Vector3(4.,3.,1.3),Vector3(0,1.5,0)],"post_a":[Vector3(.4,3.,.4),Vector3(0,1.5,0)],"post_b":[Vector3(.4,3.,.4),Vector3(0,1.5,0)],"corral":[Vector3(1.4,1.1,4.),Vector3(0,.55,0)],
	"cartwall":[Vector3(4.6,1.9,1.1),Vector3(0,.95,.1)],"tipped":[Vector3(2.2,.9,1.2),Vector3(.5,.45,.2)],"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"drums":[Vector3(1.3,.9,1.3),Vector3(.25,.45,.2)],"tyres":[Vector3(1.6,.9,1.2),Vector3(.2,.45,.2)],
	"fall":[Vector3(4.6,1.3,3.2),Vector3(0,.65,0)],"coolers_a":[Vector3(4.6,2.2,.8),Vector3(0,1.1,0)],"coolers_b":[Vector3(4.6,2.2,.8),Vector3(0,1.1,0)],
	"till_a":[Vector3(.8,.9,2.3),Vector3(0,.45,0)],"till_b":[Vector3(.8,.9,2.3),Vector3(0,.45,0)],"till_c":[Vector3(.8,.9,2.3),Vector3(0,.45,0)],"claim":[Vector3(1.9,1.4,1.),Vector3(0,.7,0)]}
const SPILLS := [[7,23.,40.,20.,3.,"15110c"],[7,10.,46.,100.,2.6,"15110c"]]
# What of the plain shell the modelled one stands in for, near to. What holds you up and keeps you out stays as it was.
const SHELL := ["Foundation/Panel","Deck/Panel","Lintel/Panel","LeftFace/Panel","RightFace/Panel","LeftJamb","RightJamb","LeftPlinth","RightPlinth","Portal","Beacon"]
var sales := Vector3.INF	# the middle of the sales floor


func _init() -> void:
	origin = Vector3(-121,0,2621)
	level = Vector2(20,32)
	pieces = SET.duplicate()
	for id: String in SHOP:
		# The same piece may stand outside as well.
		pieces[id] = SET.get(id,[])+SHOP[id]
	solid = SOLID
	spills = SPILLS
	rust = .9
	ruddy = .7
	streaks = .55
	for d: Array in SET.fire_drum:
		fires.append([d[0],d[1],.82,Vector2(1.1,1.5),.30,true])
	wrecks = [["pickup",8.4,45.,74.,0.,Vector3.ZERO,true],["hauler",39.,55.,-64.,0.,Vector3.ZERO,false],["pickup",-8.,27.,10.,0.,Vector3.ZERO,false]]
	tall = ["pylon","post_a","post_b","cartwall"]
	shady = ["shopfront","podium","roof","rampside","pylon","cartwall","corral","aisle_a","aisle_b"]
	crisp = ["pylon","claim","meats","dairy","cans"]
	leans = ["wreck","tyres","drums","corral","cartwall","tipped","trash_a","trash_b","fire_drum"]
	flat = ["rubble_b","trash_a","trash_b","bones","den","litter_a","litter_b"]


func lay(id: String, rows: Array[Transform3D], mesh: Mesh) -> void:
	var outside: int = SET.get(id,[]).size()
	if sales==Vector3.INF:
		rows.resize(outside)
	for i in range(outside,rows.size()):
		rows[i].origin.y = sales.y+pieces[id][i][3]
	super(id,rows,mesh)
	if id=="pylon":
		for node in get_children():
			if node is MeshInstance3D and node.mesh==mesh:
				node.visibility_range_end = 420.


func house(room: Node3D, packed: PackedScene) -> void:
	const NEAR := 220.
	for path: String in SHELL:
		var part := room.get_node_or_null(path) as GeometryInstance3D
		if part!=null:
			part.visibility_range_begin = NEAR
	learn(packed)
	for id: String in ["shopfront","podium","floor","roof","rampside"]:
		var node := MeshInstance3D.new()
		node.name = id
		node.mesh = meshes[id]
		node.material_override = scrap
		node.lod_bias = 2. if phone else 4.
		node.visibility_range_end = NEAR
		if id=="floor" or phone and not id in shady:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node,true)
		node.global_transform = Transform3D(Basis.IDENTITY,sales+(Vector3(0,0,15.9) if id=="rampside" else Vector3.ZERO))
	# The set somebody at Wattz left running.
	glow(Vector3(26.8,sales.y+1.7,12.6),4.5,1.1,Color(.40,1.,.82))
