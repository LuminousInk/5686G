extends "res://world/look/works.gd"
# What the Asphalt Comanches have made of Nuk-ee's: forecourt roofs, walls of road signs and tyres, an arena under hoops, rigs in bits.
# Places are metres from the sector's origin. Pumps stand every 7 m from x 42 and every 8 m from z -46.
# The gang's chief is at 34, -28. The ways in from the road (z 0 to 8 and z -36 to -20) and every lane between the pumps stay open.
const SET := {
	"canopy_a":[[49.,-38.,0.,0.,1.],[77.,-14.,180.,0.,1.],[105.,-22.,0.,0.,1.],[63.,18.,0.,0.,1.]],
	"canopy_b":[[63.,-38.,180.,0.,1.],[49.,-14.,0.,0.,1.],[91.,-38.,0.,0.,1.],[91.,10.,180.,0.,1.]],
	"signwall_a":[[36.6,-9.6,-90.,0.,1.],[36.8,20.4,-94.,0.,1.],[51.6,34.6,0.,0.,1.],[76.4,35.2,4.,0.,1.],[104.,34.8,-3.,0.,1.]],
	"signwall_b":[[36.4,-4.2,-86.,0.,1.],[37.,11.4,-90.,0.,1.],[60.6,35.,-3.,0.,1.],[90.2,34.6,2.,0.,1.]],
	"tyrewall_a":[[36.9,-14.8,90.,0.,1.],[37.2,15.8,90.,0.,1.],[55.9,34.8,0.,0.,1.],[83.4,35.,0.,0.,1.]],
	"tyrewall_b":[[37.2,25.6,90.,0.,1.],[41.,33.6,12.,0.,1.],[71.8,35.2,0.,0.,1.],[97.2,34.9,0.,0.,1.]],
	"stand":[[135.1,11.,90.,0.,1.],[135.1,18.,90.,0.,1.],[135.1,25.,90.,0.,1.],[135.1,32.,90.,0.,1.],[135.1,39.,90.,0.,1.],
		[165.9,11.,-90.,0.,1.],[165.9,18.,-90.,0.,1.],[165.9,25.,-90.,0.,1.],[165.9,32.,-90.,0.,1.],[165.9,39.,-90.,0.,1.]],
	"rib":[[150.5,9.,0.,0.,1.],[150.5,17.,0.,0.,1.],[150.5,25.,0.,0.,1.],[150.5,33.,0.,0.,1.],[150.5,41.,0.,0.,1.]],
	"facade_a":[[131.9,-56.75,-90.,0.,1.],[131.9,-34.2,-90.,0.,1.],[131.9,-12.7,-90.,0.,1.]],
	"facade_b":[[131.9,-51.25,-90.,0.,1.],[131.9,-18.2,-90.,0.,1.],[131.9,-7.2,-90.,0.,1.]],
	"porch":[[131.9,-43.,-90.,0.,1.]],
	"hoist":[[50.,-58.4,10.,0.,1.],[86.,-58.,-14.,0.,1.]],
	"rig_c":[[72.6,-58.6,12.,0.,1.],[103.6,-57.6,-160.,0.,1.]],
	"rig_a":[[147.,20.,150.,0.,1.]],
	"rig_d":[[154.6,31.,-40.,0.,1.]],
	"tyres":[[57.4,-61.,0.,0.,1.],[77.8,-60.6,70.,0.,1.],[94.4,-60.8,140.,0.,1.],[127.6,-35.,30.,0.,1.],[29.4,-46.6,10.,0.,1.]],
	"drums":[[58.6,-57.4,0.,0.,1.],[80.,-57.2,90.,0.,1.],[127.8,-50.4,20.,0.,1.],[38.4,-50.,50.,0.,1.]],
	"fire_drum":[[38.6,-32.4,0.,0.,1.15],[39.,-.8,20.,0.,1.15],[39.2,8.8,40.,0.,1.15],[59.4,-50.6,0.,0.,1.15],[80.4,-50.6,30.,0.,1.15],[129.,-37.4,0.,0.,1.15],[129.,-48.6,0.,0.,1.15],[143.,9.,0.,0.,1.15],[158.,9.,0.,0.,1.15]],
	"hedgehog":[[31.6,11.4,20.,0.,1.2],[31.2,-3.2,70.,0.,1.2],[32.4,-15.8,110.,0.,1.2]],
	"pike":[[35.,-.6,-90.,0.,1.2],[35.,8.8,-90.,0.,1.2],[35.4,-18.6,-80.,0.,1.1]],
	"rubble_b":[[38.8,-20.,0.,0.,1.1],[126.4,-4.,40.,0.,1.3],[128.,-58.,10.,0.,1.2]]}
const SOLID := {
	"canopy_a":[],"canopy_b":[],
	"signwall_a":[Vector3(5.2,3.,1.1),Vector3(0,1.5,-.4)],"signwall_b":[Vector3(5.2,3.,1.1),Vector3(0,1.5,-.4)],"tyrewall_a":[Vector3(3.9,1.5,.95),Vector3(0,.75,.1)],"tyrewall_b":[Vector3(3.9,1.5,.95),Vector3(0,.75,.1)],
	"stand":[Vector3(7.,3.2,3.2),Vector3(0,1.6,1.65)],"hoist":[Vector3(2.6,2.8,1.5),Vector3(0,1.4,0)],"rig_a":[Vector3(2.,1.4,5.2),Vector3(0,.7,.2)],"rig_c":[Vector3(2.,1.4,5.2),Vector3(0,.7,.2)],"rig_d":[Vector3(2.,1.9,4.6),Vector3(0,.95,.1)],
	"tyres":[Vector3(1.6,.9,1.2),Vector3(.2,.45,.2)],"drums":[Vector3(1.3,.9,1.3),Vector3(.25,.45,.2)],"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"hedgehog":[Vector3(1.3,1.4,1.3),Vector3(0,.7,0)]}
const SPILLS := [[7,45.5,-24.,20.,4.6,"080706"],[7,66.,-55.6,130.,5.4,"080706"],[7,84.,-56.,200.,4.6,"080706"],[7,59.5,-4.,300.,4.4,"0a0807"],[7,80.6,6.,70.,4.8,"080706"],[7,150.,24.,10.,6.,"120806"],[7,31.,-34.,10.,4.,"080706"]]


func _init() -> void:
	origin = Vector3(-713,0,-3533)
	level = Vector2(60,-10)
	pieces = SET
	solid = SOLID.duplicate()
	solid.erase("canopy_a")
	solid.erase("canopy_b")
	spills = SPILLS
	wrecks = [["pickup",94.6,-52.6,70.,0.,Vector3.ZERO,false],["hauler",122.6,8.,8.,0.,Vector3.ZERO,false],["pickup",158.,38.6,100.,0.,Vector3.ZERO,true]]
	ruddy = .8
	for d: Array in SET.fire_drum:
		fires.append([d[0],d[1],.82,Vector2(1.1,1.5),.30,true])
	glows = [[32.,26.6,5.6,16.,1.8,Color(.45,1.,.50)],[32.,27.,13.4,13.,1.5,Color(.45,1.,.45)],[126.6,-43.,4.6,11.,1.6,Color(1.,.80,.55)],[49.,-38.,4.4,10.,1.1,Color(1.,.82,.6)],[49.,-14.,4.4,10.,1.1,Color(1.,.82,.6)],[66.,-62.,2.6,8.,1.3]]
	smoke = [[158.,38.6,5.,34.,.9],[107.,-88.,7.,46.,.85],[30.,-140.,22.,110.,.8]]
	tall = ["canopy_a","canopy_b","stand","rib","facade_a","facade_b","porch","signwall_a","signwall_b"]
	shady = ["canopy_a","canopy_b","signwall_a","signwall_b","porch","beaver","stand","pump_a","pump_b","pump_c","rig_a","rig_b","rig_c","rig_d"]
	flat = ["rubble_b"]


func build(relief: Callable, maps: Dictionary, packed: PackedScene, also: PackedScene = null) -> void:
	super(relief,maps,packed,also)
	# A roof stands on two posts, and you walk under the rest.
	for id in ["canopy_a","canopy_b"]:
		for spot: Array in SET[id]:
			for z in [-4.5,4.5]:
				block(Transform3D(Basis.IDENTITY,Vector3(spot[0],relief.call(origin.x+spot[0],origin.z+spot[1]),spot[1])),Vector3(1.,5.,1.),Vector3(0,2.5,z))
