extends RefCounted

# The square hangar apron keeps the radar feet and vehicle wheels near the
# player grade. All trim belongs to the existing streamable sector bodies.
const IRON := "363636"
const RUST := "934730"
const PAINT := "6d7055"
const HULL := "9e936b"
const TYRE := "211f21"
const SAND := "d4c59b"
var kit
var frame := preload("res://world/worksites.gd").new()


func build(owner,kind: String) -> void:
	kit = owner
	frame.kit = kit
	match kind:
		"humvee":
			truck()
		"radar":
			radar()
		"refinery_plans":
			kit.place("steel",Vector3(0.,.28,0.),Vector3(.62,.56,.53),PAINT)
			kit.place("steel",Vector3(0.,.57,0.),Vector3(.68,.061,.58),HULL)
			for i in 3:
				kit.place("drum",Vector3(0.,.656,.14-.14*i),Vector3(.102,.54,.102),SAND,
					Basis(Vector3.UP,.12*i)*Basis(Vector3.FORWARD,PI*.5))
	kit = null
	frame.kit = null


func radar() -> void:
	kit.place("stone",Vector3(0.,.23,0.),Vector3(3.33,.81,3.48),"897866")
	for i in 4:
		var arm := Basis(Vector3.UP,i*PI*.5)
		var a := arm*Vector3(1.32,.5,1.32)
		var b := arm*Vector3(.57,12.37,.57)
		frame.bar(a,b,.144,RUST)
		for j in 6:
			var p := a.lerp(b,j/6.)
			var q := a.lerp(b,(j+1.)/6.)
			var other := Basis(Vector3.UP,PI*.5)
			frame.bar(p,other*p,.11,SAND)
			frame.bar(p,other*q,.073,IRON)
			frame.bar(q,other*p,.073,IRON)
		kit.place("stone",a,Vector3(.58,.6,.6),HULL)
		kit.place("steel",arm*Vector3(0.,12.34,1.46),Vector3(3.01,.18,.08),SAND,arm)
	kit.place("patinated",Vector3(0.,6.,0.),Vector3(.37,11.47,.37),PAINT)
	kit.place("steel",Vector3(0.,11.65,0.),Vector3(3.18,.23,3.18),RUST)
	kit.place("patinated",Vector3(0.,12.55,0.),Vector3(1.05,2.,1.05),IRON)
	for i in 20:
		kit.place("steel",Vector3(.85,.86+i*.54,1.33-i*.03),Vector3(.53,.06,.086),HULL)
	var hub := Vector3(0.,13.53,0.)
	var orientation := Basis(Vector3.UP,.41)*Basis(Vector3.RIGHT,-.63)
	var focus := hub+orientation.z*3.1
	for i in 20:
		var spoke := Vector3(cos(i*TAU/20.),sin(i*TAU/20.),0.)
		var next := spoke.rotated(Vector3.BACK,TAU/20.)
		var previous := hub
		for j in range(1,5):
			var section := orientation.z*.074*j*j
			var at := hub+section+orientation*spoke*j*.965
			frame.bar(previous,at,.082,SAND)
			frame.bar(at,hub+section+orientation*next*j*.965,.061,IRON)
			previous = at
		if i%5==0:
			frame.bar(previous,focus,.071,RUST)
	kit.place("round",focus,Vector3(.72,.72,.9),RUST,orientation)
	kit.place("beacon",focus+orientation.z*.4,Vector3.ONE*.22,"ef7639")
	frame.cable(hub+Vector3.RIGHT*.41,Vector3(1.,.65,1.),4.1,.055)


func truck() -> void:
	kit.place("steel",Vector3(0.,.54,0.),Vector3(1.81,.47,4.36),IRON)
	kit.place("steel",Vector3(0.,.91,0.),Vector3(1.99,.52,4.54),PAINT)
	kit.place("steel",Vector3(0.,1.25,-.31),Vector3(1.9,.27,2.63),HULL)
	kit.place("steel",Vector3(0.,1.61,-.36),Vector3(1.8,.62,2.35),"292e31")
	kit.place("steel",Vector3(0.,1.97,-.37),Vector3(2.03,.13,2.62),PAINT)
	kit.place("steel",Vector3(0.,1.24,1.48),Vector3(1.86,.11,1.4),HULL,Basis(Vector3.RIGHT,.07))
	kit.place("steel",Vector3(0.,1.61,.95),Vector3(1.75,.66,.08),"344042",Basis(Vector3.RIGHT,-.4))
	kit.place("steel",Vector3(0.,.99,2.28),Vector3(1.12,.44,.06),TYRE)
	for i in 8:
		kit.place("steel",Vector3(i*.143-.5,.98,2.331),Vector3(.062,.452,.05),PAINT)
	for side in [-1.,1.]:
		kit.place("steel",Vector3(0.,.57,side*2.36),Vector3(2.24,.24,.19),RUST)
		kit.place("steel",Vector3(0.,.72,side*2.38),Vector3(2.24,.068,.18),HULL)
		kit.place("steel",Vector3(side*.993,.77,-.2),Vector3(.24,.09,1.76),IRON)
		kit.place("lamp",Vector3(side*.77,1.02,2.27),Vector3(.34,.18,.092),"ffc673")
		for z: float in [-1.55,-.18,.78]:
			kit.place("steel",Vector3(side*.93,1.583,z),Vector3(.096,.71,.14),PAINT)
			kit.place("steel",Vector3(side*.989,1.,z),Vector3(.083,.53,.035),IRON)
		for z: float in [-1.48,1.47]:
			wheel(side,z)
			kit.place("steel",Vector3(side*.98,1.141,z),Vector3(.35,.162,1.36),HULL)
		frame.bar(Vector3(side*.89,1.27,1.108),Vector3(side*.89,1.97,.81),.117,PAINT)
		frame.bar(Vector3(side*.88,1.89,-1.56),Vector3(side*.88,1.24,-2.21),.14,HULL)
		kit.place("steel",Vector3(side*1.04,1.6,.82),Vector3(.24,.19,.08),IRON)
	kit.place("patinated",Vector3(-.27,2.07,-.36),Vector3(1.05,.18,1.05),IRON)
	kit.place("steel",Vector3(.21,1.25,-1.87),Vector3(1.19,.57,.55),PAINT)
	frame.bar(Vector3(-.79,1.14,-2.),Vector3(-.72,3.36,-2.11),.027,IRON)


func wheel(side: float,z: float) -> void:
	var roll := Basis(Vector3.BACK,PI*.5)
	var axle := Vector3(side*.97,.52,z)
	kit.place("patinated",axle,Vector3(1.01,.36,1.01),TYRE,roll)
	kit.place("patinated",axle+Vector3.RIGHT*side*.175,Vector3(.6,.068,.6),HULL,roll)
	kit.place("patinated",axle+Vector3.RIGHT*side*.209,Vector3(.31,.09,.31),IRON,roll)
	for j in 22:
		var turn := Basis(Vector3.RIGHT,j*TAU/22)
		kit.place("steel",axle+turn.y*.49,Vector3(.38,.079,.105),"252324",turn)
