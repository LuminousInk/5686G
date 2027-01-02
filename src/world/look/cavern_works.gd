extends "res://world/look/works.gd"
# Inner Space Cavern, inside and out. Places are metres from the sector's origin.
# The cave runs north and south between two masses of rock, from x -24 to x -16, and z -14 to 14. Bunks stand along x -22. The way down its east side stays open.
const SET := {
	"vault":[[-20.,-1.5,0.,0.,1.]],
	"stones_a":[[-24.2,-10.6,0.,0.,1.],[-16.,-9.,180.,0.,.8],[-27.6,16.4,90.,0.,.7]],
	"stones_b":[[-15.9,.6,180.,0.,.7],[-15.9,-3.6,180.,0.,.75],[-24.1,-13.,0.,0.,.9]],
	"leaf":[[-26.6,15.4,14.,0.,1.]],
	"board":[[-2.6,24.,24.,0.,1.]],
	"booth":[[-12.4,18.4,-16.,0.,1.]],
	"rails":[[-15.6,19.4,4.,0.,1.],[-15.4,25.6,-3.,0.,1.],[-24.8,20.4,-6.,0.,1.]],
	"fungus_a":[[-23.2,-5.,0.,0.,1.],[-16.6,-6.4,60.,0.,1.1],[-23.4,2.8,140.,0.,.9],[-16.5,2.4,200.,0.,.8]],
	"fungus_b":[[-23.5,-11.,30.,0.,1.2],[-16.6,-11.8,90.,0.,1.1],[-23.4,11.4,0.,0.,.8],[-16.6,7.2,20.,0.,.7]],
	"den":[[-22.4,-11.4,0.,0.,1.],[-17.6,-13.2,80.,0.,.9]],
	"fire_drum":[[-14.4,15.8,0.,0.,1.1]],
	"hedgehog":[[-24.6,26.6,20.,0.,1.1],[-10.4,27.,70.,0.,1.1],[-27.6,28.,110.,0.,1.2],[-7.4,29.6,10.,0.,1.1]],
	"bags":[[-25.,17.6,10.,0.,1.],[-14.6,21.8,80.,0.,1.],[-27.4,18.6,40.,0.,1.],[-14.4,24.2,96.,0.,1.]],
	"drums":[[-26.,13.4,0.,0.,1.],[-9.6,20.,60.,0.,1.],[-4.,30.,20.,0.,1.],[-23.4,13.2,90.,0.,.9]],
	"tyres":[[-28.6,24.,0.,0.,1.],[-6.,19.4,80.,0.,1.],[-.6,34.,30.,0.,1.]],
	"pike_a":[[-25.4,22.4,10.,0.,1.1],[-13.,25.6,-20.,0.,1.1]],
	"bones":[[-21.4,-3.,20.,0.,1.1],[-18.6,12.6,100.,0.,1.],[-20.,19.8,60.,0.,1.1]],
	"trash_a":[[-18.,18.6,0.,0.,1.],[-22.6,7.2,90.,0.,.8]],
	"trash_b":[[-21.6,22.4,40.,0.,1.],[-17.,-1.6,0.,0.,.8]],
	"rubble_b":[[-20.8,-7.6,0.,0.,1.1],[-27.,20.6,30.,0.,1.4],[-12.6,13.,90.,0.,1.5],[-29.,-17.,0.,0.,1.7],[-11.,-17.,50.,0.,1.7]]}
const SOLID := {
	"stones_a":[Vector3(1.,1.2,4.8),Vector3(.4,.5,0)],"stones_b":[Vector3(1.,1.2,4.8),Vector3(.4,.5,0)],"rails":[Vector3(.2,1.1,6.),Vector3(0,.5,0)],"drums":[Vector3(1.3,.9,1.3),Vector3(.25,.45,.2)],"tyres":[Vector3(1.6,.9,1.2),Vector3(.2,.45,.2)],"pike_a":[Vector3(.3,2.,.3),Vector3(0,1.,0)],
	"leaf":[Vector3(3.6,3.,1.1),Vector3(0,1.5,-.3)],"board":[Vector3(5.8,3.4,.4),Vector3(0,1.7,-.1)],"booth":[Vector3(2.5,2.4,2.5),Vector3(0,1.2,0)],"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"hedgehog":[Vector3(1.3,1.4,1.3),Vector3(0,.7,0)],"bags":[Vector3(2.2,.7,.5),Vector3(0,.35,0)]}
const SPILLS := [[7,-19.4,-9.,20.,2.6,"1c0a06"],[7,-18.6,16.6,100.,2.2,"1c0a06"]]
const PALE := Color(.45,1.,.85)


func _init() -> void:
	origin = Vector3(-284,0,2136)
	level = Vector2(-20,0)
	pieces = SET
	solid = SOLID
	spills = SPILLS
	rust = .9
	ruddy = .6
	streaks = .5
	for d: Array in SET.fire_drum:
		fires.append([d[0],d[1],.82,Vector2(1.1,1.5),.30,true])
	# Two lamps somebody keeps going, and the fungus.
	glows = [[-22.9,7.8,1.9,6.5,1.5,Color(1.,.66,.34)],[-17.4,10.2,1.5,5.5,1.2,Color(1.,.66,.34)],[-23.,-5.,.7,5.,1.5,PALE],[-16.8,-6.4,.7,5.,1.4,PALE],[-23.2,-11.,.8,5.5,1.6,PALE],[-16.8,2.4,.6,3.6,.9,PALE]]
	wrecks = [["pickup",2.,26.6,64.,0.,Vector3.ZERO,false],["hauler",-32.,31.,-20.,0.,Vector3.ZERO,false],["pickup",-10.6,33.4,110.,0.,Vector3.ZERO,false]]
	tall = ["vault","board","booth","leaf"]
	shady = ["mass_w","mass_e","vault","frame","board","booth","leaf"]
	flat = ["rubble_b","trash_a","trash_b","fungus_a","fungus_b"]


func lay(id: String, rows: Array[Transform3D], mesh: Mesh) -> void:
	super(id,rows,mesh)
	if id=="den":
		# Loose bedding has no coarser shape that still reads as bedding.
		for node in get_children():
			if node is MeshInstance3D and node.mesh==mesh:
				node.lod_bias = 2.
	if id=="vault":
		for node in get_children():
			if node is MeshInstance3D and node.mesh==mesh:
				# It rests on the two masses, which stand where their blocks stood, not on the floor under it.
				node.visibility_range_end = 240.
				node.lod_bias = .6 if phone else 1.


func stand_for(id: String, packed: PackedScene, slot: Node3D, near: float, far := 0., turn := 0.) -> void:
	super(id,packed,slot,near,far,turn)
	if id.begins_with("bunk"):
		for node in get_children():
			if node is MeshInstance3D and node.mesh==meshes[id]:
				node.lod_bias = 2.
