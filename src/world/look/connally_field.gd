extends "res://world/look/works.gd"
# What the Brotherhood has set out on the apron at Connally. Places are metres from the sector's origin.
# Hangars stand at z -32, shelters at z 7. Trucks arrive at 0, 20 and the highway runs down x -37. The apron between them stays clear.
const SET := {
	"fuselage":[[4.,-34.,-28.,0.,1.]],
	"bowser":[[14.6,-12.,70.,0.,1.]],
	"pole":[[43.6,20.6,0.,0.,1.],[52.6,20.6,0.,0.,1.]],
	"banner":[[44.06,20.6,0.,7.36,.62],[53.06,20.6,0.,7.36,.62]],
	"flood":[[63.6,25.,200.,0.,1.],[16.6,6.,60.,0.,1.]],
	"nest":[[17.,30.,-30.,0.,1.],[88.,24.,30.,0.,1.]],
	"carrier":[[57.6,-12.6,84.,0.,1.]],
	"twall_a":[[22.,17.4,0.,0.,1.],[12.,10.,84.,0.,1.],[11.4,-1.6,88.,0.,1.],[25.2,17.4,0.,0.,1.],[90.6,17.4,0.,0.,1.]],
	"twall_b":[[28.4,17.5,2.,0.,1.],[11.8,6.6,86.,0.,1.],[11.2,-5.,90.,0.,1.],[87.4,17.4,0.,0.,1.]],
	"tent":[[60.,-26.,0.,0.,1.],[53.4,-27.,-6.,0.,1.],[56.6,-36.,4.,0.,1.]],
	"stores":[[62.,3.4,86.,0.,1.],[56.,2.,86.,0.,1.],[20.6,10.4,92.,0.,1.],[56.8,-20.,0.,0.,1.]],
	"basket":[[13.,26.,70.,0.,1.],[17.4,36.,-60.,0.,1.],[96.4,16.4,86.,0.,1.],[-2.,-20.,4.,0.,1.],[15.,-17.,2.,0.,1.],[96.,8.,88.,0.,1.],[96.2,12.,92.,0.,1.],[14.2,34.4,62.,0.,1.],[22.6,33.6,-24.,0.,1.],[92.4,20.6,90.,0.,1.],[93.,25.,86.,0.,1.]],
	"hedgehog":[[8.6,37.,20.,0.,1.1],[12.,40.,70.,0.,1.1],[4.4,39.6,110.,0.,1.1],[97.,31.,40.,0.,1.1],[1.,36.4,160.,0.,1.1],[100.,26.,80.,0.,1.1]]}
const SOLID := {
	"fuselage":[Vector3(3.2,3.2,13.),Vector3(0,1.6,0)],"bowser":[Vector3(2.,2.3,4.2),Vector3(0,1.15,-.1)],"pole":[Vector3(.4,3.,.4),Vector3(0,1.5,0)],"flood":[Vector3(1.9,1.4,2.4),Vector3(0,.7,-.1)],"nest":[Vector3(3.3,1.,1.6),Vector3(0,.5,.7)],"carrier":[Vector3(2.5,2.3,6.2),Vector3(0,1.15,0)],
	"twall_a":[Vector3(3.,2.1,.65),Vector3(0,1.05,0)],"twall_b":[Vector3(3.,2.1,.65),Vector3(0,1.05,0)],"tent":[Vector3(3.4,1.6,5.),Vector3(0,.8,0)],"stores":[Vector3(2.6,.8,1.1),Vector3(.1,.4,.1)],"basket":[Vector3(3.4,1.2,1.2),Vector3(0,.6,0)],"hedgehog":[Vector3(1.3,1.4,1.3),Vector3(0,.7,0)]}
const SPILLS := [[7,14.,-9.,20.,4.,"14110e"],[7,66.,20.,200.,3.,"1f1a16"],[7,36.,-14.,130.,5.,"1f1a16"],[7,78.,-14.,40.,5.,"1f1a16"],[7,4.,-26.,300.,4.6,"161210"]]


func _init() -> void:
	origin = Vector3(-19,0,-2299)
	level = Vector2(50,15)
	pieces = SET
	solid = SOLID
	spills = SPILLS
	rust = .8
	ruddy = .55
	streaks = .7
	upkeep = 1.5
	smoke = [[70.,-240.,26.,90.,.45]]
	tall = ["fuselage","bowser","pole","banner","flood","nest","carrier","twall_a","twall_b","tent","basket"]
	shady = ["fuselage","bowser","flood","nest","carrier","twall_a","twall_b","tent","basket","hangar_a","hangar_b","radar","transport","scout","paladin"]
	flat = ["banner"]
