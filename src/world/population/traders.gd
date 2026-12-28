extends "res://world/towns/fittings.gd"

# Builders work in metres from Exchange Avenue. No stall, barrel or railing
# touches the three quest counters or the unloading strip down the middle.
const JET := "312b26"
const CHAIN := "52463d"
const SMOKE := "403936"
const COPPER := "a2643b"
const MINT := "7ec8a7"
const TEAL := "345850"
const BLUE_STEEL := "34485b"
const CLAY := "923d2c"
const STRIPE := "b3895e"
var yard


func fill(site) -> void:
	yard = site
	start(site.art,Vector3.ONE)
	rng.seed = 5011
	for end: int in [-1,1]:
		var high := Vector3(15.61*end,10.68,20.74)
		beam(Vector3(15.61*end,1.53,20.74),high,.227,JET)
		beam(high,Vector3(end*17.84,8.17,20.45),.17,CHAIN)
		wire(high,Vector3(15.61*end,10.64,-8.37),3.81,.066)
		beam(Vector3(end*15.61,1.58,-8.37),Vector3(end*15.61,10.71,-8.37),.214,CHAIN)
	wire(Vector3(-15.61,10.67,20.74),Vector3(15.61,10.67,20.74),3.42,.057,true)
	wire(Vector3(-15.61,10.61,-8.37),Vector3(15.61,10.61,-8.37),3.15,.068)
	yard.plank_sign(Vector3(0,6.31,-8.37),"NEUTRAL GROUND",8.41,JET,0.,1.03)
	for x in [-3.73,3.73]:
		beam(Vector3(x,7.89,-8.37),Vector3(x,6.49,-8.37),.053,JET)
	furnish(-1,6.,TEAL)
	furnish(1,6.,BLUE_STEEL)
	furnish(-1,-30.,CLAY)
	mireles()
	harkins()
	navarro()
	yard = null
	k = null


func furnish(side: int,z: float,color: String) -> void:
	var front := PI*.5 if side<0 else -PI*.5
	for j: float in [-1.,1.]:
		var p := Vector3(12.41*side,0.,z+13.61*j)
		beam(p,p+Vector3.UP*8.38,.285,JET,"timber")
		for dy in [.61,1.22,3.54,5.18,7.45]:
			k.place("steel",p+Vector3.UP*dy,Vector3(.354,.137,.362),COPPER)
		yard.rail(Vector2(p.x,p.z),Vector2(p.x-side*2.98,p.z),false,1.17)
		var h := p+Vector3.UP*7.75
		for i in 3:
			var q := h+Vector3(side*(i-1)*.38,0,-j*1.42)
			beam(q,q+Vector3(-side*.81,-3.17,0.),.088,JET)
		yard.rubble(side*9.16,z+j*13.93,1.36,6)
		yard.dust.gather(yard,10.*side,z+10.*j,3.27,42)
		yard.stack(11.26*side,z+j*9.87,.09*j,3)
		var canopy := Vector3(11.61*side,5.81,z+j*8.83)
		yard.lamp(canopy+Vector3(-.071*side,-.688,0))
		beam(canopy+Vector3.UP*.88,canopy-Vector3.UP*.71,.056,CHAIN)
		yard.piece("barrels",yard.at(13.97*side,z+11.54*j),2.2,.42)
		for i in 9:
			if i==3 or (i+int(z))%4==0: continue
			var h2 := rng.randf_range(.41,1.28)
			var pos := canopy+Vector3(-side*.12,-1.09-h2*.5,j*(i-4)*.564)
			if i in [0,8]:
				beam(pos+Vector3.UP*h2*.5,Vector3(pos.x,7.13,pos.z),.074,JET)
			k.place("flaking",pos,Vector3(.069,h2,.541),color if i%3 else STRIPE,Basis(Vector3.RIGHT,.05*j))
		var hem := canopy+Vector3(-side*.12,-1.09,0)
		beam(hem-Vector3.BACK*2.62,hem+Vector3.BACK*2.62,.087,JET)
		var x := side*11.306
		var b := Basis(Vector3.RIGHT,side*-.16)
		for i in 5:
			var p2 := Vector3(x,.89+i*.373,z+j*6.32)
			k.place("steel",p2,Vector3(.118,.332,2.27),JET if i%2 else CHAIN,b)
		yard.plank_sign(Vector3(x-side*.167,1.79,z+j*6.32),"BILL OF SALE" if j>0. else "CREDIT",2.14,color,front,.59)
		beam(Vector3(x,.01,z+j*6.32),Vector3(x,2.91,z+j*6.32),.138,CHAIN)
	for j in 7:
		var p := Vector3(17.8*side,8.24,z+(j-3)*4.2)
		for i in 8:
			var angle := -.14 if j==4 or j==5 else .04
			var b := Basis(Vector3.RIGHT,angle)
			var q := p+Vector3(0,.016*i,(i-3.5)*.505)
			k.place("steel",q,Vector3(11.45,.115,.506),CHAIN if i%3 else color,b)
		if j in [1,5]:
			beam(p,p+Vector3(side*1.91,3.5,0.),.177,JET)
			beam(p+Vector3(side*1.91,3.5,0.),p+Vector3(5.99*side,0,0),.141,JET)
	yard.piece("pallets",yard.at(15.26*side,z+2.41),1.77,-.13)
	yard.piece("cans",yard.at(15.12*side,z-3.28),1.85,-.22)
	yard.rail(Vector2(side*21.7,z+.3),Vector2(side*21.7,z+11.96),true)


func mireles() -> void:
	# Reclaimed copper stills over the Armour packing house.
	for j in 3:
		var pos := Vector3(-22.13-j*3.72,8.34,10.47+.71*j)
		var h: float = [8.34,14.27,10.81][j]
		k.place("patinated",pos+Vector3.UP*h*.5,Vector3(3.06,h,3.06),COPPER if j%2 else TEAL)
		for i in ceili(h/1.14):
			k.place("patinated",pos+Vector3.UP*(.51+i*1.14),Vector3(3.29,.129,3.29),CHAIN)
		k.place("calotte",pos+Vector3.UP*h,Vector3(3.08,.99,3.08),TEAL)
		var top := pos+Vector3.UP*(h+1.16)
		beam(top-Vector3.UP*1.13,top+Vector3.UP*1.69,.771,CHAIN,"patinated")
		var end := top+Vector3(0,1.51,-5.62)
		beam(top+Vector3.UP*1.51,end,.514,COPPER,"patinated")
		beam(end,Vector3(end.x,8.25,end.z),.551,COPPER,"patinated")
		gantry(pos+Vector3(0,4.81,-2.),pos+Vector3(0,4.81,2.),.862,5,.137,CHAIN)
	gantry(Vector3(-31.,12.61,13.61),Vector3(-15.5,12.61,13.61),1.06,11,.13,COPPER)
	for i in 3:
		var q := Vector3(-16.21,9.2+i*.47,0)
		beam(q+Vector3(0,0,-6.),q+Vector3(0,0,20.),.227,CHAIN if i%2 else TEAL,"patinated")
		beam(q+Vector3(0,0,20.),Vector3(-16.21-i*.23,4.,20.),.219,COPPER,"patinated")
	yard.plank_sign(Vector3(-20.94,10.91,16.42),"ARMOUR   /   MIRELES",10.33,TEAL,0.,1.34)
	for x in [-16.49,-24.93]:
		beam(Vector3(x,8.07,16.49),Vector3(x,11.66,16.49),.169,CHAIN)
	yard.desk(-9.52,1.13,PI*.5,"FILTERS",63,true)
	yard.hire("porter-pecos-2","Mireles • Reina Soto",-10.75,1.1,PI*.5,
		"A jug of water is worth a whole steer this far north.","canteen","aid")
	for j in 3:
		var p := Vector3(-10.35,0.,2.54+j*.651)
		k.place("patinated",p+Vector3.UP*.654,Vector3(.572,1.331,.572),TEAL)
		k.place("round",p+Vector3.UP*1.33,Vector3(.573,.339,.573),TEAL)
		beam(p+Vector3.UP*1.62,p+Vector3.UP*1.26,.129,MINT)


func harkins() -> void:
	# Scraps hang from an overhead rail. The tow point is out of the vehicle lane.
	for x: float in [14.32,29.87]:
		for z: float in [-3.16,17.92]:
			beam(Vector3(x,8.,z),Vector3(x,12.89,z),.421,JET)
			beam(Vector3(x,9.71,z),Vector3(x-2.14,12.63,z),.173,CHAIN)
			beam(Vector3(x,9.71,z),Vector3(x+2.14,12.63,z),.173,CHAIN)
		gantry(Vector3(x,11.63,-3.16),Vector3(x,11.63,17.92),1.19,14,.174,CHAIN)
	gantry(Vector3(7.17,12.91,4.),Vector3(32.4,12.91,4.),1.413,16,.211,"c08d39")
	for x in [7.21,9.02]:
		beam(Vector3(x,13.39,4.),Vector3(x,5.15,4.),.066,JET)
		k.place("patinated",Vector3(x,13.41,4.),Vector3(.812,.337,.812),CHAIN,Basis(Vector3.RIGHT,PI*.5))
	box(8.1,5.05,4.,2.44,.531,.677,"c08d39","steel",Basis(Vector3.BACK,.084))
	for i in 8:
		var p := Vector3(7.21+i*.26,5.053+i*.022,4.348)
		k.place("steel",p,Vector3(.123,.47,.07),JET,Basis(Vector3.BACK,.59))
	yard.plank_sign(Vector3(21.81,11.21,18.22),"HARKINS   •   FREIGHT",12.7,BLUE_STEEL,0.,1.91)
	yard.vehicle(46,8.89,12.16,-.52)
	yard.vehicle(45,6.21,16.18,-.76)
	yard.desk(9.23,6.28,-PI*.5,"BRASS",71,true)
	yard.hire("porter-ironmongers-1","Harkins • Eddie Voss",10.52,6.42,-PI*.5,
		"Keep the brass and we'll weigh it when you come back.","rounds","case")
	for j in 4:
		yard.stack(9.+j*.87,1.61,.013*j,1+j%3)
	# The old crane still holds an axle above the parts bins.
	var axle := Vector3(8.1,3.47,4.)
	beam(axle+Vector3.LEFT*1.39,axle+Vector3.RIGHT*1.39,.249,CHAIN,"patinated")
	k.place("round",axle,Vector3(.662,.671,.69),JET)
	for side: float in [-1.,1.]:
		var p := axle+Vector3(side*1.28,0.,0.)
		beam(p,Vector3(8.1+side*.79,5.01,4.),.054,CHAIN)
		for i in 3:
			var tint: String = [CHAIN,JET,COPPER][i]
			k.place("patinated",p+Vector3(side*.145*i,0,0),
				Vector3(.59-.132*i,.148,.59-.132*i),tint,Basis(Vector3.BACK,PI*.5))
	yard.piece("oil_drums",yard.at(9.01,-1.84),1.49,-.32)
	yard.rail(Vector2(11.29,-3.52),Vector2(14.76,-3.52),true)
	yard.piece("pallets",yard.at(7.4,3.97),1.95,.162)
	yard.piece("hauler",yard.at(21.43,26.31),7.5,-.213,true)


func navarro() -> void:
	for j in 5:
		var z := -21.-j*5.7
		yard.rail(Vector2(-9.,z),Vector2(-6.2,z),true,1.539)
		yard.plank_sign(Vector3(-7.84,1.07,z+.11),"LOT  "+str(21+j),1.81,CLAY,0.,.573)
		if j==1 or j==2:
			yard.stack(-7.98,z-2.17,-.14,4)
	for j in 2:
		var a := Vector3(-10.85,6.54,-16.5-j*14.8)
		var b := a-Vector3.BACK*13.94
		for pos: Vector3 in [a,b]:
			beam(pos,Vector3(pos.x,.0,pos.z),.225,CHAIN)
		gantry(a,b,.953,10,.15,CHAIN)
		for i in 9:
			var v := a.lerp(b,(i+.5)/9.)
			for n in rng.randi_range(6,14):
				var axis := Basis(Vector3.RIGHT,PI*.5 if n%2 else 0.)
				k.place("patinated",v-Vector3.UP*.261*n,Vector3(.137,.257,.19),CHAIN,axis)
	yard.plank_sign(Vector3(-16.83,10.17,-16.23),"NAVARRO    /    BONDS",12.16,CLAY,0.,1.82)
	for x in [-22.,-11.61]:
		beam(Vector3(x,7.61,-16.36),Vector3(x,11.11,-16.36),.136,JET)
	yard.hire("mohawk","Navarro • Raul Peña",-5.86,-24.,.52,
		"Don't lean on that rail.|Navarro pays for every name in the book. Twice if it's a deserter.")
	yard.desk(-8.12,-33.37,PI*.5,"LEDGER",61,true)
	yard.hire("porter-baggers-1","Navarro • Nico Ruiz",-9.44,-33.39,1.36,
		"The debt book never closes.","parts","case")
	yard.hire("porter-carthage-1","Roy Shay",4.4,-12.68,-1.49,
		"No one in these pens will tell you which family owns the stairs.", "wire","parts")
