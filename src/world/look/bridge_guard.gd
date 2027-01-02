extends "res://world/look/works.gd"
# The Brotherhood's line at the south end of Waco Bridge. Places are metres from the sector's origin, the middle of the bridge.
# The road runs down x 0 and stays clear from verge to verge. Rigs are stopped at z 77; the south, where travellers come from, is +z.
const SET := {
	"leg":[[7.62,77.,0.,0.,1.],[-7.62,77.,180.,0.,1.]],
	"banner":[[-5.9,77.34,0.,4.98,.76],[5.9,77.34,0.,4.98,.76]],
	"carrier":[[-15.6,87.,4.,0.,1.]],
	"nest":[[12.8,90.,0.,0.,1.],[-11.4,97.6,8.,0.,1.]],
	"finder":[[19.6,80.6,20.,0.,1.]],
	"flood":[[10.6,98.,150.,0.,1.],[-12.2,82.2,40.,0.,1.]],
	"basket":[[14.4,75.,0.,0.,1.],[17.9,75.4,4.,0.,1.],[21.4,75.9,6.,0.,1.],[-14.4,75.,0.,0.,1.],[-17.9,75.5,-5.,0.,1.],[-21.4,76.1,-7.,0.,1.],[17.,92.6,20.,0.,1.],[-17.6,98.6,-14.,0.,1.]],
	"concertina":[[15.4,97.6,10.,0.,1.],[19.9,96.6,14.,0.,1.],[-17.,102.4,-10.,0.,1.],[-21.4,101.4,-14.,0.,1.],[24.2,95.2,20.,0.,1.]],
	"hedgehog":[[9.6,103.4,20.,0.,1.],[-9.8,104.6,70.,0.,1.],[12.2,105.6,110.,0.,1.],[-12.6,106.6,10.,0.,1.],[-9.4,109.,40.,0.,1.]],
	"jersey_a":[[9.2,94.6,86.,0.,1.],[-8.9,101.,94.,0.,1.]],
	"jersey_b":[[-9.,97.2,90.,0.,1.],[9.3,98.4,92.,0.,1.]],
	"tent":[[21.,88.,-14.,0.,1.],[-23.,91.,18.,0.,1.],[-23.6,84.2,10.,0.,1.]],
	"stores":[[13.4,84.6,10.,0.,1.],[-12.,92.4,84.,0.,1.],[17.,84.,80.,0.,1.],[-19.6,80.2,0.,0.,1.]],
	"fire_drum":[[9.4,85.8,0.,0.,1.],[-18.8,92.4,70.,0.,1.]],
	"bags":[[9.5,80.4,90.,0.,1.],[-9.5,80.4,90.,0.,1.]],
	"tyres":[[-10.2,89.4,30.,0.,1.]],
	"rubble_b":[[11.,71.4,40.,0.,1.1],[-11.4,71.,200.,0.,1.1],[14.,109.,10.,0.,1.2]]}
const SOLID := {
	"leg":[Vector3(.8,5.,.9),Vector3(0,2.5,0)],"carrier":[Vector3(2.5,2.3,6.2),Vector3(0,1.15,0)],"nest":[Vector3(3.3,1.,1.6),Vector3(0,.5,.7)],"finder":[Vector3(1.,3.,1.),Vector3(0,1.5,0)],"flood":[Vector3(1.9,1.4,2.4),Vector3(0,.7,-.1)],
	"concertina":[Vector3(4.5,1.,.5),Vector3(0,.5,0)],"jersey_a":[Vector3(3.,.8,.6),Vector3(0,.4,0)],"jersey_b":[Vector3(3.,.8,.6),Vector3(0,.4,0)],"basket":[Vector3(3.4,1.2,1.2),Vector3(0,.6,0)],
	"tent":[Vector3(3.4,1.6,5.),Vector3(0,.8,0)],"stores":[Vector3(2.6,.8,1.1),Vector3(.1,.4,.1)],"hedgehog":[Vector3(1.3,1.4,1.3),Vector3(0,.7,0)],"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"bags":[Vector3(2.5,.66,.5),Vector3(0,.33,0)],"tyres":[Vector3(1.5,.8,1.2),Vector3(.3,.4,.3)]}
# Where Ironhide's scouts got to.
const SPILLS := [[7,-10.4,113.,20.,4.6,"161210"],[7,12.4,112.,200.,4.,"161210"],[7,9.6,101.,130.,3.,"1f1a16"],[7,-14.,106.,300.,3.6,"1f1a16"]]


func _init() -> void:
	origin = Vector3(-56,0,-1943)
	level = Vector2(0,84)
	pieces = SET
	solid = SOLID
	spills = SPILLS
	wrecks = [["hauler",-14.6,114.,38.,0.,Vector3.ZERO,true],["pickup",13.4,113.6,-62.,0.,Vector3.ZERO,true]]
	rust = .8
	ruddy = .55
	streaks = .7
	upkeep = .8
	for d: Array in SET.fire_drum:
		fires.append([d[0],d[1],.72,Vector2(.85,1.05),.16,true])
	smoke = [[-14.6,114.,5.,22.,.55],[-190.,-260.,26.,90.,.5]]
	tall = ["leg","banner","carrier","finder","flood","basket","tent","nest","jersey_a","jersey_b"]
	shady = ["leg","carrier","nest","flood","tent","basket","house_w","house_e","twall_a","twall_b","paladin"]
	flat = ["rubble_b","concertina","banner"]
