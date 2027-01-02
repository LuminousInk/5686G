extends "res://world/look/works.gd"
# What lies in the bottom of the Paluxy canyon: fallen chalk, dead cedar, drift, and the leavings of something very large.
# Places are metres from the sector's origin. The canyon runs north and south about x -5, its floor some 30 metres wide. The bridge crosses at z -26.
const SET := {
	"talus_a":[[-22.,-60.,-8.,-.3,1.],[15.,-50.,172.,-.3,1.],[-21.,-8.,10.,-.3,1.1],[14.6,16.,186.,-.3,1.],[-24.,38.,0.,-.3,1.1]],
	"talus_b":[[13.,-74.,170.,-.3,1.],[-22.6,-38.,-12.,-.3,1.],[15.4,-12.,182.,-.3,1.],[-23.6,20.,8.,-.3,1.],[13.4,42.,176.,-.3,1.1],[-20.6,58.,-4.,-.3,1.]],
	"snag_a":[[-17.4,-46.,20.,0.,1.],[9.6,-36.,140.,0.,.9],[-18.6,28.,80.,0.,1.1],[10.4,52.,200.,0.,1.]],
	"snag_b":[[8.6,-62.,60.,0.,1.],[-17.,8.,10.,0.,1.1],[9.4,4.,250.,0.,1.],[-16.,48.,300.,0.,1.]],
	"ribs":[[-13.6,-22.,70.,0.,1.15],[6.6,30.,20.,0.,1.]],
	"nest":[[7.2,-20.,0.,0.,1.2]],
	"bones":[[6.4,-18.4,0.,0.,1.3],[8.4,-22.4,70.,0.,1.3],[-10.6,-33.,120.,0.,1.2],[-12.6,-10.6,30.,0.,1.2],[3.4,22.4,80.,0.,1.2],[-14.,38.,200.,0.,1.2]],
	"driftwood":[[-14.6,-66.,90.,0.,1.],[7.4,-6.,70.,0.,1.],[-12.,62.,100.,0.,1.1],[8.,66.,80.,0.,1.]],
	"rubble_b":[[-16.,-54.,0.,0.,1.7],[10.,-46.,90.,0.,1.7],[9.6,10.,40.,0.,1.6],[-17.6,16.,10.,0.,1.7],[8.6,46.,70.,0.,1.7],[-15.,-2.,30.,0.,1.5]]}
const SOLID := {
	"talus_a":[Vector3(6.,2.,4.6),Vector3(3.,.8,0)],"talus_b":[Vector3(4.6,1.6,3.8),Vector3(2.3,.6,0)],"snag_a":[Vector3(.6,3.,.6),Vector3(0,1.5,0)],"snag_b":[Vector3(.6,2.6,.6),Vector3(0,1.3,0)],
	"ribs":[Vector3(5.6,1.1,1.3),Vector3(-.2,.55,0)],"driftwood":[Vector3(3.,.5,1.6),Vector3(0,.25,0)]}
const SPILLS := [[7,7.2,-20.,0.,5.,"3a1a12"],[7,-11.,10.,30.,5.,"15130f"],[7,-8.,16.,120.,4.,"15130f"]]


func _init() -> void:
	origin = Vector3(-3169,0,-3448)
	level = Vector2(-5,0)
	pieces = SET
	solid = SOLID
	spills = SPILLS
	rust = .9
	ruddy = .5
	streaks = .35
	tall = ["talus_a","talus_b","snag_a","snag_b","ribs","driftwood","nest"]
	shady = ["talus_a","talus_b","snag_a","snag_b","ribs","wreck","nest","cliff_0w","cliff_0e","cliff_1w","cliff_1e","cliff_2w","cliff_2e","cliff_3w","cliff_3e","cliff_4w","cliff_4e","cliff_5w","cliff_5e","cliff_6w","cliff_6e"]
	flat = ["rubble_b","bones"]
