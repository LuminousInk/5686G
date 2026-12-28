extends "res://world/towns/fittings.gd"

# Hillsboro's twenty-ton roadside mascot. The southbound side still has
# the enamel face. The pack cut a steel drive wheel into the other side.
const COAL := "241e1a"
const BROWN := "773a21"
const FUR := "ad6337"
const CHROME := "aaa38e"
const IVORY := "f6d99a"
const FLAME := "df4c1c"
const RIM := "d58b2e"
const OXIDE := "742d20"


func build(kit,size: Vector3) -> void:
	start(kit,size)
	for side: int in [-1,1]:
		var x := side*1.58
		box(x,.54,0,1.73,1.48,1.72,IRON,"flaking")
		beam(Vector3(x,0,0),Vector3(x,14.1,0),.386,OXIDE,"patinated")
		for i in 8:
			var p := Vector3(x,1.04+i*1.12,0)
			k.place("patinated",p,Vector3(.531,.128,.531),COAL)
			if i%2==1:
				beam(p,p+Vector3(-2*x,1.08,0),.123,IRON)
		beam(Vector3(x,8.05,0),Vector3(x*2.4,11.46,0),.18,STEEL)
		beam(Vector3(x,7.89,-.15),Vector3(x*2.21,9.4,-.15),.13,STEEL)
		for j in 5:
			var p := Vector3(x,.22,j*.28-.57)
			k.place("patinated",p+Vector3(side*.58,1.05,0),Vector3(.143,.282,.143),COAL)
			k.place("patinated",p+Vector3(-side*.58,1.05,0),Vector3(.146,.287,.146),IRON)
		wire(Vector3(x,7.7,.17),Vector3(x*2.35,7.64,.18),.86,.065)
	ladder(1.88,-.315,1.16,9.08)
	var center := Vector3(0,13.94,0)
	disk(center,8.63,.728,OXIDE)
	disk(center+Vector3.BACK*.39,8.22,.18,RIM)
	disk(center+Vector3.BACK*.51,7.39,.177,COAL)
	disk(center-Vector3.BACK*.38,8.08,.18,COAL)
	for j in 48:
		var a := Basis(Vector3.BACK,TAU*j/48.)
		var q := center+a.y*4.14
		k.place("steel",q,Vector3(.339,.449,.94),COAL if j%7==0 else OXIDE,a)
		if j in [1,11,16,26,27,29,38]:
			continue
		var p := center+a.y*3.905+Vector3.BACK*.559
		k.place("round",p,Vector3(.319,.319,.234),IRON)
		k.place("beacon" if j%5 else "round",p+Vector3.BACK*.105,Vector3.ONE*.197,IVORY)
		k.place("round",center+a.y*3.739-Vector3.BACK*.46,Vector3.ONE*.207,CHROME)
	mascot(center)
	wheel(center)
	for side: int in [-1,1]:
		var q := Vector3(0,8.52,.5*side)
		k.place("steel",q,Vector3(8.95,1.94,.265),OXIDE)
		for dy in [-.88,.88]:
			k.place("lamp",q+Vector3(0,dy,.185*side),Vector3(8.59,.066,.08),RIM)
		label(q+Vector3(0,.04,.173*side),1.38,"NUK-EE’S",IVORY,0. if side>0 else PI)
	box(0,6.72,0,6.19,1.16,.351,COAL,"steel")
	label(Vector3(0,6.76,.226),.63,"ATOMIC     •     FUEL",IVORY)
	label(Vector3(0,6.76,-.226),.71,"LAST   FUEL",RIM,PI)


func disk(at: Vector3,diameter: float,depth: float,tint: String) -> void:
	k.place("patinated",at,Vector3(diameter,depth,diameter),tint,Basis(Vector3.RIGHT,PI*.5))


func mascot(o: Vector3) -> void:
	# An asymmetric head, one green lamp and a patched brass incisor.
	k.place("round",o+Vector3(0,.17,.67),Vector3(5.17,5.19,1.304),BROWN)
	k.place("round",o+Vector3(0,-1.62,1.129),Vector3(3.37,1.81,.907),COAL)
	for side: int in [-1,1]:
		var ear := o+Vector3(side*2.24,1.97,.862)
		disk(ear,1.382,.451,BROWN)
		disk(ear+Vector3.BACK*.219,.786,.164,COAL)
		var eye := o+Vector3(side*.997,.426,1.36)
		disk(eye,1.59,.448,IRON)
		disk(eye+Vector3.BACK*.243,1.384,.184,RIM)
		disk(eye+Vector3.BACK*.36,1.146,.172,COAL)
		for i in 8:
			var pt := eye+Basis(Vector3.BACK,TAU*i/8.).y*.637
			k.place("round",pt+Vector3.BACK*.374,Vector3.ONE*.092,CHROME)
		if side<0:
			k.place("beacon",eye+Vector3.BACK*.446,Vector3(.398,.638,.146),"96db57")
		else:
			for i in 4:
				var pt := eye+Vector3(0,.133*i-.21,.488)
				beam(pt+Vector3(-.47,-.152,0),pt+Vector3(.47,.152,0),.089,STEEL)
		var cheek := o+Vector3(side*1.106,-.921,1.344)
		k.place("round",cheek,Vector3(2.411,1.482,.697),FUR)
		for j in 3:
			var a := cheek+Vector3(.63*side,.12*j-.113,.283)
			beam(a,a+Vector3(1.281*side,.42*j-.34,.046),.063,CHROME)
		k.place("flaking",o+Vector3(.422*side,-1.845,1.59),Vector3(.779,1.093,.321),
			IVORY if side<0 else "cb922d",Basis(Vector3.BACK,.071*side))
	k.place("round",o+Vector3(0,-.55,1.827),Vector3(1.451,.84,.69),COAL)
	k.place("round",o+Vector3(-.12,2.169,1.24),Vector3(4.083,1.732,1.21),OXIDE)
	k.place("round",o+Vector3(.13,1.571,1.63),Vector3(4.73,.52,1.037),FLAME,Basis(Vector3.BACK,-.11))
	k.place("star",o+Vector3(-.43,2.106,1.92),Vector3.ONE*.824,IVORY)


func wheel(o: Vector3) -> void:
	var hub := o-Vector3.BACK*.524
	disk(hub,5.914,.213,OXIDE)
	disk(hub-Vector3.BACK*.114,5.214,.191,COAL)
	for i in 12:
		var a := Basis(Vector3.BACK,TAU*i/12.)
		var p := hub-Vector3.BACK*.196
		beam(p+a.y*.89,p+a.y*2.691,.21,GOLD)
		k.place("steel",hub+a.y*2.96-Vector3.BACK*.041,Vector3(.726,.84,.24),IRON,a)
	disk(hub-Vector3.BACK*.266,3.39,.229,RIM)
	disk(hub-Vector3.BACK*.439,2.993,.154,COAL)
	label(hub-Vector3.BACK*.57,1.743,"V8",IVORY,PI)
