extends "res://world/look/works.gd"
# What the Order of the Ashen Rose keeps round the mission: a field clinic under canvas, a low wall, candles, graves, and whoever came for shelter.
# The way in runs up x 53 from the road to the chapel door. It stays clear, and so does the ground round Mother Superia, her clinic and Deliverance.
const SET := {
	"dyke":[[33.,3.,0.,0.,1.],[37.1,3.1,2.,0.,1.],[41.2,2.9,-2.,0.,1.],[45.2,3.,1.,0.,1.],[60.8,3.,0.,0.,1.],[64.9,3.1,3.,0.,1.],[69.,3.,-2.,0.,1.],[73.1,2.9,1.,0.,1.],[30.9,.9,90.,0.,1.],[75.3,.9,90.,0.,1.]],
	"standard":[[47.,1.9,0.,0.,1.],[59.,1.9,0.,0.,1.],[46.6,-36.4,0.,0.,1.],[59.4,-36.4,0.,0.,1.]],
	"awning":[[45.6,-25.2,90.,0.,1.],[61.8,-27.4,0.,0.,1.]],
	"cot_a":[[44.6,-27.,0.,0.,1.],[46.4,-27.1,3.,0.,1.],[60.5,-27.6,-2.,0.,1.],[63.4,-27.5,2.,0.,1.]],
	"cot_b":[[44.5,-24.4,178.,0.,1.],[61.9,-27.6,1.,0.,1.]],
	"washing":[[62.2,-31.6,4.,0.,1.],[43.5,-32.4,-8.,0.,1.]],
	"casks":[[42.2,-21.8,20.,0.,1.],[65.4,-24.6,100.,0.,1.],[42.,-6.6,200.,0.,1.]],
	"candles":[[46.6,-35.2,8.,0.,1.],[59.4,-35.2,-8.,0.,1.],[66.4,7.,180.,0.,.9]],
	"fuel":[[66.2,-15.6,-90.,0.,1.]],
	"cart":[[42.6,-10.8,35.,0.,1.],[70.,9.6,-120.,0.,1.]],
	"tent":[[38.2,11.,24.,0.,1.],[31.6,8.4,-10.,0.,1.]],
	"grave_b":[[63.,7.6,2.,0.,1.],[64.7,7.5,-3.,0.,1.],[68.2,7.4,1.,0.,1.],[63.2,11.,4.,0.,1.],[65.,11.2,-1.,0.,1.],[66.8,11.,2.,0.,1.]],
	"fire_drum":[[46.6,-7.4,0.,0.,1.],[60.6,-9.4,70.,0.,1.],[35.6,14.,40.,0.,1.]],
	"stores":[[61.4,-18.6,8.,0.,1.],[41.8,-15.4,90.,0.,1.]],
	"bags":[[31.2,-4.4,90.,0.,1.],[75.2,-3.,90.,0.,1.]],
	"rubble_b":[[61.2,-38.4,40.,0.,.9],[44.,-38.,200.,0.,.9]]}
const SOLID := {
	"dyke":[Vector3(4.,1.,.6),Vector3(0,.5,0)],"standard":[Vector3(.4,3.,.4),Vector3(0,1.5,0)],"cot_a":[Vector3(.78,.55,1.9),Vector3(0,.27,0)],"cot_b":[Vector3(.78,.55,1.9),Vector3(0,.27,0)],
	"casks":[Vector3(1.1,.9,1.),Vector3(.28,.45,.25)],"candles":[Vector3(1.5,.4,.55),Vector3(0,.2,0)],"fuel":[Vector3(1.1,1.4,.6),Vector3(0,.7,0)],"cart":[Vector3(1.2,1.2,2.),Vector3(0,.6,0)],
	"tent":[Vector3(3.4,1.6,5.),Vector3(0,.8,0)],"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"stores":[Vector3(2.6,.8,1.1),Vector3(.1,.4,.1)],"bags":[Vector3(2.5,.66,.5),Vector3(0,.33,0)]}
const SPILLS := [[7,47.2,-12.,20.,3.,"241b14"],[7,60.,-22.,130.,3.4,"241b14"]]


func _init() -> void:
	origin = Vector3(-824,0,7559)
	level = Vector2(53,-20)
	pieces = SET
	stone = "limestone"
	stone_metres = 2.1
	solid = SOLID
	spills = SPILLS
	fires = [[46.6,-7.4,.72,Vector2(.85,1.05),.16,true],[60.6,-9.4,.72,Vector2(.85,1.05),.16,true],[35.6,14.,.72,Vector2(.85,1.05),.16,true]]
	smoke = [[170.,-260.,24.,90.,.45]]
	tall = ["standard","awning","tent","dyke","washing"]
	shady = ["standard","awning","tent","dyke"]
	flat = ["rubble_b","candles"]
