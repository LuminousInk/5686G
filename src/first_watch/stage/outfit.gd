extends RefCounted

const Kit = preload("res://first_watch/stage/hardware.gd")
var k: Kit
var drink: Node3D
var book: Node3D
var bulbs: Node3D
var cook: Node3D


func lay_out(kit: Kit, camp) -> void:
	k = kit
	var chair: Node3D = camp.station(camp,"chair")
	bench(chair)
	k.solid(chair,Vector3(0,.233,0),Vector3(1.01,.476,.42),"chair")
	drink = mug(chair,Vector3(.218,.457,-.018),"6")
	k.block(chair,Vector3(-.191,.48,.018),Vector3(.221,.052,.219),k.OVERALL,0,.024)
	k.tube(chair,Vector3(-.197,.514,.036),Vector3(-.197,.52,.036),.039,k.TRIM,.73)
	k.weld(chair)
	var net: Node3D = camp.people.nettie
	var bench_root := k.pivot(net,"Perch",Vector3(0,0,-.189))
	bench(bench_root)
	k.weld(bench_root)
	cook = camp.station(camp,"nettie")
	for i in 7:
		var x := .36-.067*(i%4)
		var z := .563-.057*(i/4)
		var p := Vector3(x,.04+i*.019,z)
		k.tube(cook,p,p+Vector3.UP*.079,.053,"c4b89a",.33,1.65)
		k.tube(cook,p+Vector3.UP*.079,p+Vector3.UP*.082,.082,k.OVERALL,.42,1.03)
	k.prop(cook,"case",Vector3(-.912,.007,-.032),.227,.84)
	k.lantern(cook,Vector3(-.936,.351,-.027),.96)
	k.weld(cook)
	book = k.pivot(camp,"Book",camp.xy("ticket")+Vector3(-.674,.013,.577),-.4)
	k.prop(book,"case",Vector3.ZERO,.024)
	k.block(book,Vector3(-.073,.418,0),Vector3(.26,.036,.361),k.LEATHER,.0,.009)
	k.block(book,Vector3(-.075,.44,.006),Vector3(.229,.019,.299),k.IVORY)
	for i in 7:
		k.block(book,Vector3(-.09,.45,.111-i*.035),Vector3(.138,.001,.005),k.IRON)
	k.lantern(book,Vector3(.187,.417,-.093),1.25)
	k.weld(book)
	k.solid(book,Vector3(0,.196,0),Vector3(.607,.401,.474),"ticket")
	_lights(camp)


func pack(camp, packed: bool) -> void:
	bulbs.visible = not packed
	cook.visible = not packed
	book.position = camp.xy("ticket")+Vector3(-.674,.013,.577)


func _lights(camp) -> void:
	bulbs = k.pivot(camp,"StringLights")
	var a: Vector3 = Vector3(.032,3.67,-.015)+camp.xy("colors")
	var b: Vector3 = camp.xy("tent")+Vector3(-1.65,1.727,1.65)
	k.sag(bulbs,a,b,.34,.011,k.IRON)
	for i in 7:
		var u := (i+.5)/7.
		var p := a.lerp(b,u)+Vector3.DOWN*.34*4*u*(1-u)
		k.tube(bulbs,p,p-Vector3.UP*.087,.025,k.DARK)
		k.ball(bulbs,p-Vector3.UP*.121,Vector3(.079,.106,.079),"ffd788",.0,3.6 if i not in [2,5] else .86)
	var post: Vector3 = camp.xy("deacon")+Vector3(.617,0,.033)
	k.tube(camp,post,post+Vector3.UP*1.91,.038,k.OAK)
	k.weld(k.lantern(camp,post+Vector3.UP*1.956,1.95))
	k.lamp(bulbs,camp.xy("ticket")+Vector3(.2,2.56,-1.22),"ffd7a0",1.41,3.88)
	k.lamp(bulbs,camp.xy("ticket")+Vector3(-1.19,2.37,1.68),"9dbbff",3.2,4.94)
	k.lamp(camp,camp.xy("lyle")+Vector3(1.19,2.01,-.14),"ffa467",2.02,4.1)
	k.lamp(bulbs,camp.xy("colors")+Vector3(1.39,3.56,.685),"fff3bd",1.61,4.68)


func bench(root: Node3D) -> void:
	for sign_x in [-1.,1.]:
		for sign_z in [-1.,1.]:
			var foot := Vector3(.432*sign_x,0,.207*sign_z)
			k.tube(root,foot,Vector3(.376*sign_x,.416,-.12*sign_z),.037,k.GREEN,.53)
		k.block(root,Vector3(0,.424,.115*sign_x),Vector3(1.053,.061,.216),k.OAK,0,.013)
	k.shadow(root,Vector3.ZERO,1.64,.93)


func mug(parent: Node, at: Vector3, text: String) -> Node3D:
	var tin := k.pivot(parent,"Cup",at,-.58)
	k.tube(tin,Vector3.ZERO,Vector3.UP*.135,.057,k.IVORY,.38,1.14)
	k.tube(tin,Vector3.UP*.134,Vector3.UP*.141,.068,k.OVERALL,.46)
	k.words(tin,Vector3(0,.072,.063),text,.063,k.GREEN)
	k.tube(tin,Vector3(.099,.04,0),Vector3(.099,.109,0),.009,k.IVORY,.39)
	for y in [.041,.106]:
		k.tube(tin,Vector3(.041,y,0),Vector3(.099,y,0),.009,k.IVORY,.39)
	return tin
