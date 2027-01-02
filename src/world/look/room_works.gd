extends "res://world/look/works.gd"
# What stands in the rooms that were bare: the vault at Dealey Crater, the control room at Poseidon, the two shelters at Connally.
# Places are metres from the middle of the room's floor. The door is to the south in all of them, and the way from it to everything in the room stays open.
const SETS := {
	"corporate_vault":{
		"tiles":[[0.,0.,0.,0.,1.]],
		"boxes_a":[[-9.5,1.75,90.,0.,.95],[-9.5,-4.6,90.,0.,.95],[9.5,-1.75,-90.,0.,.95]],
		"boxes_b":[[-9.5,4.6,90.,0.,.95],[-9.5,-1.75,90.,0.,.95],[9.5,-4.6,-90.,0.,.95]],
		"cage":[[-5.7,-1.44,90.,0.,1.04],[-5.7,4.8,90.,0.,1.04],[-5.7,7.92,90.,0.,1.04]],
		"cage_door":[[-5.7,1.68,90.,0.,1.04]],
		"great_door":[[9.46,3.15,-90.,0.,1.]],
		"shelves_a":[[3.4,-9.48,0.,0.,1.],[8.2,-9.48,0.,0.,1.]],
		"shelves_b":[[5.8,-9.48,0.,0.,1.],[9.48,8.05,-90.,0.,1.]],
		"counting":[[-.6,1.3,-8.,0.,1.]],
		"money_a":[[-3.9,5.2,12.,0.,1.]],
		"money_b":[[2.9,-3.4,-64.,0.,1.],[-3.6,-2.6,160.,0.,1.]],
		"stool":[[-.9,.1,0.,0.,1.],[-7.3,7.6,0.,0.,1.]],
		"drift_a":[[-2.2,2.9,0.,0.,1.],[5.2,-6.4,90.,0.,1.],[-7.6,2.6,90.,0.,1.]],
		"drift_b":[[6.4,1.4,0.,0.,1.],[.8,-4.6,40.,0.,1.],[-7.5,-3.2,20.,0.,1.]]},
	"reactor_control":{
		"plates":[[0.,0.,0.,0.,1.]],
		"console_a":[[-1.64,-5.98,0.,0.,1.],[1.64,-5.98,0.,0.,1.],[6.48,0.,-90.,0.,1.]],
		"console_b":[[-6.48,4.64,90.,0.,1.]],
		"mimic":[[0.,-5.99,0.,1.98,1.25]],
		"switchboard":[[-4.9,-5.98,0.,0.,.98]],
		"manifold":[[4.88,-5.98,0.,0.,.93]],
		"icon":[[-6.48,0.,90.,0.,1.]],
		"shelves_a":[[6.48,4.64,-90.,0.,1.]],
		"tray":[[-3.05,1.1,0.,6.,1.],[3.05,1.1,0.,6.,1.]],
		"stool":[[-1.7,-4.5,0.,0.,1.],[2.1,-4.4,0.,0.,1.],[5.1,.5,0.,0.,1.]]},
	"blast_bunker_01":{
		"slabs":[[0.,0.,0.,0.,1.]],
		"bunk_a":[[-9.96,-5.3,90.,0.,1.],[-9.96,1.7,90.,0.,1.],[-9.96,5.5,90.,0.,1.],[-3.6,-3.3,-90.,0.,1.],[-3.6,1.1,-88.,0.,1.]],
		"bunk_b":[[-9.96,-3.1,90.,0.,1.],[-9.96,3.6,90.,0.,1.],[-3.6,-1.1,-90.,0.,1.],[-3.3,3.5,-82.,0.,1.]],
		"lockers_a":[[-4.6,-6.48,0.,0.,1.],[9.96,3.5,-90.,0.,1.]],
		"lockers_b":[[-2.5,-6.48,0.,0.,1.]],
		"armoury":[[2.,-6.48,0.,0.,1.],[4.2,-6.48,0.,0.,1.]],
		"shelves_a":[[9.96,-3.4,-90.,0.,1.]],
		"map_table":[[4.8,.6,9.,0.,1.]],
		"stool":[[7.9,-3.2,0.,0.,1.]]},
	"blast_bunker_03":{
		"slabs":[[0.,0.,0.,0.,1.]],
		"medicine":[[.9,-6.48,0.,0.,1.],[2.1,-6.48,0.,0.,1.]],
		"lockers_a":[[-9.96,-3.4,90.,0.,1.]],
		"lockers_b":[[9.96,3.6,-90.,0.,1.]],
		"bunk_a":[[9.96,-5.3,-90.,0.,1.]],
		"screen":[[1.5,-2.6,84.,0.,1.],[-6.4,2.4,70.,0.,1.]]}}
const SOLID := {
	"boxes_a":[Vector3(2.85,2.8,.56),Vector3(0,1.4,.28)],"boxes_b":[Vector3(2.85,2.8,.56),Vector3(0,1.4,.28)],"cage":[Vector3(3.1,2.9,.1),Vector3(0,1.45,0)],
	"cage_door":[Vector3(1.66,2.9,.1),Vector3(-.73,1.45,0)],"great_door":[Vector3(3.1,3.2,.7),Vector3(0,1.6,.35)],
	"shelves_a":[Vector3(2.4,2.5,.44),Vector3(0,1.25,.22)],"shelves_b":[Vector3(2.4,2.5,.44),Vector3(0,1.25,.22)],"counting":[Vector3(2.3,.8,1.05),Vector3(0,.4,0)],
	"money_a":[Vector3(1.2,.55,1.),Vector3(0,.28,0)],"money_b":[Vector3(1.2,.4,1.),Vector3(0,.2,0)],
	"console_a":[Vector3(3.2,1.45,.76),Vector3(0,.72,.38)],"console_b":[Vector3(2.4,1.45,.76),Vector3(0,.72,.38)],"switchboard":[Vector3(3.,3.,.46),Vector3(0,1.5,.23)],
	"lockers_a":[Vector3(2.1,1.9,.52),Vector3(0,.95,.26)],"lockers_b":[Vector3(1.26,1.9,.52),Vector3(0,.95,.26)],"bunk_a":[Vector3(.9,1.5,2.),Vector3(0,.75,1.)],"bunk_b":[Vector3(.9,1.5,2.),Vector3(0,.75,1.)],
	"armoury":[Vector3(1.95,1.8,.36),Vector3(0,.9,.18)],"medicine":[Vector3(1.,1.8,.38),Vector3(0,.9,.19)],"map_table":[Vector3(2.2,.8,1.1),Vector3(0,.4,0)],"screen":[Vector3(1.75,1.7,.1),Vector3(0,.85,.1)],
	"manifold":[Vector3(3.2,3.,.55),Vector3(0,1.5,.28)],"icon":[Vector3(2.4,2.6,.9),Vector3(0,1.3,.45)]}
const GLOWS := {
	"corporate_vault":[[-.4,1.05,1.05,5.5,1.5,Color(1.,.80,.50)]],
	"reactor_control":[[-5.2,0.,1.1,4.5,1.2,Color(1.,.60,.28)],[0.,-4.9,2.9,5.5,.7,Color(1.,.70,.42)]],
	"blast_bunker_01":[[5.3,.4,1.25,5.,1.1,Color(1.,.80,.52)]],
	"blast_bunker_03":[[-5.5,.2,1.5,4.5,1.,Color(1.,.84,.62)]]}
const REACH := 34.	# seen through the door from no further than this


func furnish(room: Node3D, id: String, maps: Dictionary, kit: PackedScene) -> void:
	var deck: Vector3 = room.get_node("PermanentShell/FloorCenter").global_position
	origin = Vector3(deck.x,0,deck.z)
	pieces = SETS[id]
	solid = SOLID
	glows = GLOWS[id]
	rust = .35
	ruddy = .5
	upkeep = 1.5
	flat = ["slabs","tiles","plates","drift_a","drift_b","mimic","stool","tray"]
	crisp = ["slabs","tiles","plates","counting","console_a","console_b"]
	build(func(_x: float, _z: float) -> float: return deck.y,maps,kit)
	scrap.set_shader_parameter("dust",.4)
	name = "Room"
	# The lines painted on the old floor lie under the new one.
	for line in ["LeftLane","RightLane"]:
		var strip := room.get_node_or_null("PermanentShell/"+line) as GeometryInstance3D
		if strip!=null:
			strip.visibility_range_begin = REACH


func lay(id: String, rows: Array[Transform3D], mesh: Mesh) -> void:
	super(id,rows,mesh)
	for node in get_children():
		if node is MeshInstance3D and node.mesh==mesh:
			node.visibility_range_end = REACH
			node.lod_bias = 1. if phone else 2.
