extends "res://world/towns/fittings.gd"

const TYPES := ["mart_shell","super_duper_mart","aisle","shopping_cart"]
const SEA := "589c92"
const SAFFRON := "dc8233"


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	match kind:
		"mart_shell": market()
		"super_duper_mart": service_wall()
		"aisle": grocery()
		"shopping_cart": trolley()


func service_wall() -> void:
	# Side walls reach the roof even on the railway embankment.
	if not number:
		k.lift = 2.6
		k.boxes.append([Vector3(0,11.5,0),Vector3(2.,5.1,34.)])
	box(0,3.,0,2.,16.,34.,RUST,"brick")
	box(0,10.31,0,2.22,2.42,34.3,BONE)
	box(0,11.71,0,2.41,.47,34.5,SEA,"steel")
	var outer := 1. if number else -1.
	for j in 10:
		var z := -15.39+j*3.4
		box(outer,4.,z,.49,14.5,.39,SAND)
		box(outer,8.18,z+1.44,.13,1.36,2.38,GLASS)
		for u in 4:
			box(outer*1.1,8.18,z+.44+u*.68,.14,1.44,.077,IRON,"steel")
		if j==2 or j==7:
			beam(Vector3(outer*1.47,-3,z),Vector3(outer*1.47,11.8,z),.25,STEEL,"patinated")
			for y in 6:
				box(outer*1.46,1.+y*2.,z,.33,.14,.33,BLACK,"drum")


func market() -> void:
	# An independent skin surrounds the room. No trim crosses its 6.4 m
	# opening, the threshold at 3.2 m or the external concrete access ramp.
	box(0,4.2,0,51.96,14.6,2.,RUST,"brick")
	box(0,11.81,16.9,51.84,.26,34.,IRON,"steel")
	for i in 17:
		box(-23.9+3.*i,12.01,17.,.13,.21,32.5,STEEL,"steel")
	for x in [-25.7,25.7]:
		box(x,12.23,16.9,.3,.94,34.5,BONE)
	box(0,12.22,.07,51.78,1.28,.64,BONE)
	for x in [-16.,-11.8,5.,16.]:
		cooler(Vector3(x,11.95,11.+x*.24),1.4)
		box(x,12.31,16.1,.97,.68,12.1,STEEL,"steel")
	for j in 9:
		var x := rng.randf_range(6.,23.)
		var z := rng.randf_range(18.,28.)
		box(x,12.51,z,rng.randf_range(1.8,4.),.17,2.8,RUST,"steel",Basis.from_euler(Vector3(.25,.43*j,-.24)))
	box(0,10.09,33.35,52.,5.49,1.03,BONE)
	for side: int in [-1,1]:
		box(side*14.53,1.53,33.4,22.6,11.82,.88,"9c5035","brick")
		box(side*14.51,3.66,33.96,22.51,.72,.37,SEA)
		for j in 6:
			var x := side*(5.31+3.52*j)
			box(x,5.55,33.91,3.38,2.91,.26,"253737" if j%3 else "384b49")
			box(x,6.48,34.071,3.37,.093,.16,STEEL,"steel")
			for dx in [-1.66,0.,1.66]:
				box(x+dx,5.55,34.091,.093,3.,.13,STEEL,"steel")
			box(x,3.98,34.,3.61,.19,.41,BONE)
			if (j+side*2)%4==0 or j==3 and side==-1:
				for b in 3:
					box(x,4.67+b*.57,34.21+.04*b,3.87,.36,.12,SAND,"steel",Basis(Vector3.BACK,rng.randf_range(-.28,.3)))
			if j==1 or j==4:
				box(x,5.56,34.187,1.38,1.52,.06,RED if j==1 else SEA)
				label(Vector3(x,5.56,34.24),.61,"99¢" if j==1 else "5 lb")
		for x in [4.14,12.52,21.69]:
			k.boxes.append([Vector3(x*side,2.87,37.68),Vector3(.42,8.95,.42)])
			box(x*side,2.87,37.68,.23,8.95,.23,IRON,"steel")
			box(x*side,1.26,37.68,.54,3.5,.54,SAND)
			beam(Vector3(x*side,5.16,37.7),Vector3(x*side,7.1,35.57),.16,BONE)
	header()
	sales_floor()
	ladder(24.25,34.59,.55,12.9)
	blade()
	beam(Vector3(-10.,11.9,33.96),Vector3(-10.,15.17,33.96),.16,IRON)
	box(-10.,15.17,33.96,.19,.28,.19,RED,"beacon")
	for j in range(1,6):
		wire(Vector3(-23+j*.17,13.,33.5),Vector3(-10.,14.9,34.),1.45+j*.24,.038)


func header() -> void:
	box(0,9.65,34.,51.84,4.01,.28,RED,"steel")
	for y in [11.84,12.4,8.02]:
		box(0,y,34.17,52.12,.22,.47,SEA if y<12 else SAFFRON)
	for j in range(-6,7):
		if j not in [4,5]:
			box(j*4.,7.31,35.81,3.98,.45,5.7,SEA,"steel")
			box(j*4.,7.26,38.69,3.95,.18,.12,"e7d493","lamp" if j%3 else "steel")
			for dx in [-1.9,1.9]:
				box(j*4.+dx,6.97,35.8,.12,.31,5.74,IRON,"steel")
		else:
			beam(Vector3(j*4.,7.,33.78),Vector3(j*4.-.4,5.76,38.),.15,IRON)
			box(j*4.,6.43,35.8,3.85,.13,4.21,RUST,"steel",Basis(Vector3.RIGHT,.31))
	box(-.4,10.23,34.32,29.8,4.61,.53,"872e23")
	for y in [8.14,12.28]:
		box(-.4,y,34.64,29.42,.082,.08,"ffbc5d","lamp")
	label(Vector3(-.4,10.33,34.69),2.59,"SUPER • DUPER MART")
	for side: int in [-1,1]:
		label(Vector3(19.74*side,9.77,34.42),.93,"FRESH" if side<0 else "DAIRY")
		for i in 5:
			xmark(Vector3((16.9+i*1.39)*side,11.,34.4),.34)
	for j in 32:
		box(-14.56+.91*j,8.61,34.67,.126,.126,.126,LAMP,"round" if j%5 else "beacon")


func xmark(p: Vector3,r: float) -> void:
	for i in 4:
		var axis := Basis(Vector3.BACK,i*PI*.25)
		k.place("lamp",p,Vector3(.052,r*(2.38 if i%2==0 else 1.4),.06),GOLD,axis)


func blade() -> void:
	# Freestanding roadside pylon, outside the car spawn and ramp.
	for x in [-17.1,-15.27]:
		box(x,7.43,43.,.63,18.54,.62,SEA,"steel")
		for i in 4:
			box(x,3.17+i*.46,43.,.74,.17,.72,BONE)
	k.boxes.append([Vector3(-16.2,4.1,43.),Vector3(2.33,13.,.71)])
	box(-16.2,13.68,43.63,8.3,4.32,.72,"7a2e20","steel",Basis(Vector3.BACK,.046))
	box(-16.2,10.1,43.67,6.3,2.06,.54,BONE)
	for i in 5:
		box(-16.3,9.36+i*.36,43.98,6.25,.044,.081,IRON)
	label(Vector3(-16.2,10.09,44.07),.72,"CLOSED","2b302c")
	label(Vector3(-16.2,13.46,44.13),1.98,"MART")
	for j in 9:
		k.place("steel",Vector3(-16.25,16.5,42.88),Vector3(.19,7.7,.24),STEEL,Basis(Vector3.BACK,j*PI/9))
	xmark(Vector3(-16.25,16.5,43.11),3.17)
	box(-16.25,16.5,43.26,1.54,1.54,.42,"ec993f","beacon")


func grocery() -> void:
	var colors := ["aa4226","a6986c","37675c","997242","b66e38"]
	box(0,1.2,0,.12,2.42,21.,IRON,"steel")
	for j in 9:
		box(0,1.19,-10.4+j*2.6,.28,2.38,.13,BONE,"steel")
	for j in 6:
		var y := .17+j*.43
		box(0,y,0,1.78,.093,21.,STEEL,"steel")
		for side: int in [-1,1]:
			box(side*.88,y,0,.06,.11,21.,RED if j==4 else SAND)
		for i in rng.randi_range(2,7):
			var z := rng.randf_range(-10.,10.)
			box(.56 if i%2 else -.52,y+.187,z,.34,.29,.35,colors[rng.randi()%5],"drum" if i%3==0 else "stone")
	box(0,2.95,9.74,1.89,.95,.14,SEA)
	label(Vector3(0,2.94,9.84),.62,str(number-2).pad_zeros(2))
	for x in [-.61,.61]:
		box(x,2.49,9.74,.085,.55,.08,STEEL,"steel")


func trolley() -> void:
	for side: int in [-1,1]:
		var x := side*.34
		for z in [-.41,.41]:
			box(x,.12,z,.17,.09,.17,BLACK,"drum",Basis(Vector3.BACK,PI*.5))
		box(x,.24,0,.054,.077,1.,STEEL,"steel")
		beam(Vector3(x,.21,.33),Vector3(x,1.12,.59),.057,STEEL)
		for j in 9:
			box(x,.75,-.47+.118*j,.029,.52,.024,STEEL,"steel")
	for y in [.5,.73,.99]:
		for side: int in [-1,1]:
			box(.34*side,y,0,.034,.031,.98,STEEL,"steel")
			box(0,y,.47*side,.69,.035,.042,STEEL,"steel")
	box(0,.52,0,.66,.053,.98,IRON,"steel")
	box(0,1.11,.59,.84,.078,.08,RED)


# A thin worn surface on the permanent lightmapped slab. Furnishings keep
# their original collision and interactable IDs above this finish.
func sales_floor() -> void:
	box(0,3.198,17.,46.71,.022,30.84,"998f77")
	for x in range(-22,23,2):
		box(x,3.212,17.,.028,.005,30.61,"554c40")
	for z in range(2,33,2):
		box(0,3.212,z,46.37,.005,.026,"65544a")
	for i in 51:
		var p := Vector3(rng.randf_range(-22.,22.),3.216,rng.randf_range(2.22,32.1))
		var r := rng.randf_range(.18,1.46)
		k.place("drum",p,Vector3(r,.009,.57*r),"83735f",Basis(Vector3.UP,i*1.65))
		if i%4:
			k.place("timber",p+Vector3.UP*.014,Vector3(.19,.016,.26),BONE if i%3 else SAND,Basis(Vector3.UP,2.*i))
	for j in 12:
		var x := -21.46+j*3.91
		var tint := "837759" if j%4==2 else "a49982"
		box(x,6.6,1.57,3.86,6.83,.11,tint)
		box(x,4.24,1.66,3.87,2.1,.12,SEA,"timber")
		box(x,5.33,1.77,3.87,.16,.12,BONE)
		box(x+1.89,7.14,1.73,.119,8.,.24,IRON,"steel")
		if j%3!=2:
			box(x,6.92,1.72,1.26,1.81,.17,RED if j%4 else SEA)
			label(Vector3(x,7.04,1.86),.37,"SALE" if j%4 else "COLD")
	shutter(Vector3(-.68,3.19,1.84),4.25,3.74,STEEL,.46)
	box(-.67,7.78,2.12,6.33,1.08,.24,SEA)
	label(Vector3(-.67,7.82,2.34),.63,"RECEIVING")
	for j in 5:
		var z := 5.+5.84*j
		gantry(Vector3(-22.,9.86,z),Vector3(22.,9.86,z),.82,21,.092,IRON)
		if j%2==1:
			wire(Vector3(-7.,9.84,z),Vector3(3.67,9.84,z),1.51,.044)
		for side: int in [-1,1]:
			var x := side*3.28
			box(x,10.11,z,.27,5.94,.27,SEA,"patinated",Basis(Vector3.RIGHT,PI*.5))
			if j==2 or j==3:
				var c := Vector3(x,7.72,z+.53)
				beam(c+Vector3.UP*2.32,c,.07,IRON)
				k.place("steel",c,Vector3(2.91,.91,.12),RED if j==2 else SEA)
				var category := ("PRODUCE" if side<0 else "BAKERY") if j==2 else ("DAIRY" if side<0 else "PHARMACY")
				label(c+Vector3.BACK*.082,.44,category)
	for j in 3:
		var x := -4.1+j*.43
		var p := Vector3(x,3.24,19.36-j*.84)
		k.place("steel",p,Vector3(.56,.08,2.86),IRON,Basis(Vector3.UP,1.42))
		k.place("drum",p+Vector3.UP*.12,Vector3(.18,.26,.18),RED)
