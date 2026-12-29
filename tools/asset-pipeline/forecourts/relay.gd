extends "res://archive/forecourts/site.gd"

# A storm spotter's turnout on the high side of SH-130. The mast has been
# patched with painted road steel. The awning faces passing traffic.
const Y := 7.025
const IRON := "374644"
const ZINC := "bea984"
const RED := "a03622"
const MILK := "f3e2be"
const TOWER := Vector3(7.42,0,2.11)


func schedule() -> void:
	position = Vector3(-56,Y-get_parent().position.y,-23.5)
	stream.steps.append(pad)
	stream.steps.append(mast)
	stream.steps.append(fire_ring)
	stream.steps.append(loop)


func pad() -> void:
	slab(Vector3(0,-.36,0),Vector3(21.12,.72,9.42),"867664")
	item("rv",-5.31,0,.09)
	# Salvaged sheet metal shields the logbook from the prevailing wind.
	slab(Vector3(4.63,1.08,-2.48),Vector3(.091,2.16,3.21),"876041")
	for z in [-3.66,-2.46,-1.26]:
		trim(Vector3(4.54,1.1,z),Vector3(.103,2.1,.081),IRON,"enamel")
	trim(Vector3(4.55,2.14,-2.46),Vector3(.17,.12,3.35),IRON,"enamel")
	for x in [1.01,4.63]:
		for z in [-4.14,-.83]:
			slab(Vector3(x,1.43,z),Vector3(.112,2.86,.112),IRON,true,"enamel")
			trim(Vector3(x,.47,z),Vector3(.166,.94,.166),RED,"enamel")
	slab(Vector3(2.82,2.91,-2.45),Vector3(4.25,.15,4.12),"a37645")
	for x in [1.44,2.82,4.2]:
		trim(Vector3(x,3.02,-2.45),Vector3(.067,.079,4.16),ZINC,"enamel")
	trim(Vector3(2.82,2.67,-4.43),Vector3(4.13,.621,.17),RED)
	lettering("S T O R M   W A T C H",Vector3(2.82,2.68,-4.526),.228,MILK,180)
	fixture(Vector3(2.82,2.78,-2.74),"ffda9b")
	item("table",2.92,0,-1.37,180)
	item("radio",3.47,.772,-1.36,91,false)
	item("type",2.69,.772,-1.34,0,false)
	item("coffee",2.24,.771,-1.27,71,false)
	item("seat",2.86,0,-2.55,172)
	item("file",1.65,0,-1.4,177)
	item("locker",5.29,0,.68,180)
	item("moto",7.92,0,-2.64,-36)
	item("fuel",8.74,0,-1.77,6)
	item("case",9.62,0,3.28,4)


func brace(a: Vector3, b: Vector3, width: float, color: String) -> void:
	var delta := b-a
	var axes := Basis.looking_at(delta,Vector3.UP)
	slab((a+b)*.5,Vector3(width,width,delta.length()),color,false,"enamel",axes)


func mast() -> void:
	# Keep the lattice feet on a solid equipment cabinet, with the open
	# bracing above head height. Each colour batches with the frame.
	slab(TOWER+Vector3.UP*.985,Vector3(2.46,1.97,2.46),IRON,true,"enamel")
	for i in 8:
		trim(TOWER+Vector3(0,.42+.163*i,-1.26),Vector3(1.6,.073,.12),ZINC,"enamel")
	lettering("KTX   /   130",TOWER+Vector3(0,1.79,-1.26),.22,MILK,180)
	var feet := [Vector3(-1,0,-.92), Vector3(1,0,-.92), Vector3(0,0,1)]
	for row in 7:
		var color := RED if row%2==0 else MILK
		var h := TOWER+Vector3.UP*(1.97+row*1.83)
		for j in 3:
			var a: Vector3 = feet[j]
			var b: Vector3 = feet[(j+1)%3]
			var foot := h+a*(1.-row*.098)
			var crown := h+Vector3.UP*1.83+a*(.902-row*.098)
			var side := h+b*(1.-row*.098)
			brace(foot,crown,.134,color)
			brace(foot,side,.09,IRON)
			brace(side,crown,.074,color)
	trim(TOWER+Vector3.UP*14.77,Vector3(1.42,.122,1.37),IRON,"enamel")
	trim(TOWER+Vector3.UP*16.82,Vector3(.12,4.18,.12),ZINC,"drum")
	for i in 4:
		trim(TOWER+Vector3(0,15.35+i*.85,0),Vector3(3.88-.75*i,.08,.1),IRON,"enamel")
	trim(TOWER+Vector3.UP*19.02,Vector3(.27,.33,.27),"ff521d","beacon")


func fire_ring() -> void:
	# A leeward place to sleep between broadcasts. Follow the low cut rather
	# than extending the raised slab across the hill.
	slab(Vector3(4.7,-.56,7.93),Vector3(8.04,.65,6.44),"988165")
	const GROUND := -.235
	item("firepit",4.94,GROUND,7.48,32)
	item("bedroll",1.76,GROUND,8.9,7)
	item("deckseat",6.37,GROUND,8.85,46)
	item("mug",5.84,GROUND,8.28,29,false)
	item("box",1.68,GROUND,5.54,13)
	item("empty",3.96,GROUND,9.47,16,false)
	item("case",7.67,GROUND,6.05,64)
	item("beans",7.78,GROUND,7.25,117,false)
	item("beans",7.63,GROUND,7.34,31,false)
	item("bedroll",3.28,GROUND,9.43,-9)
	item("empty",6.18,GROUND,7.98,8,false)
	item("wire",7.67,GROUND,10.93)
	item("splitrail",5.13,GROUND,10.79,6)


func loop() -> void:
	var road = preload("res://archive/forecourts/pavement.gd").new(self,"wattz")
	road.paint([[-74,-44.15],[-67,-43.57],[-63,-37],[-53,-36],[-48,-39.78],
		[-41.1,-37.45],[-45,-28.21],[-66.56,-28.21],[-74,-34]],"86775f")
	for x in [-65.,-61.,-57.,-53.,-49.]:
		road.rect(x,-31.16,.108,2.91,"d4b075")
	road.publish()
	for p in [[-67,-28],[-72,-31],[-69,-25],[-63,-18],[-58,-17],
			[-55,-12],[-49,-11.8],[-46.4,-15.1],[-44.4,-28],[-53,-38]]:
		brush("wattz",p[0],p[1],.61)
