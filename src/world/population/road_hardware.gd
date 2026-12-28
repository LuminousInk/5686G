extends "res://world/towns/fittings.gd"

# Heads, tyres, reused tank steel and the crossed-piston emblem are common
# to the highway checkpoint and the competition pits. All positions use
# the travel plaza's own local metres, including the hillside to the south.
const Standard = preload("res://world/cities/standards.gd")
const BADGE := preload("res://world/cities/asphalt_wheel.svg")
const TAR := "292323"
const ROUGE := "9e3421"
const CREAM := "dbb581"
const WELD := "625144"
const TYRE := "272527"
const COPPER := "a15f34"
const WATER := "3a6a68"
const SCRAP := ["82452e","643b2a","805940","594c41","7d5845","544839"]
var yard


func pennant(p: Vector3,yaw: float,width: float,height: float,n: int) -> void:
	var b := Basis(Vector3.UP,yaw)
	beam(p-b.x*width*.558,p+b.x*width*.558,.093,IRON)
	beam(p-b.x*width*.464-Vector3.UP*.891,p+Vector3.UP*.024,.074,WELD)
	Standard.hang(yard.body,p,yaw,width,height,n,BADGE,"CrossedPistons")


func stack(x: float,z: float,rows: int) -> void:
	var p: Vector3 = yard.at(x,z)
	var angle := rng.randf_range(-.087,.066)
	for j in rows:
		var b := Basis(Vector3.RIGHT,angle*j*.58)
		var width := rng.randf_range(1.06,1.29)
		var r := p+Vector3(angle*j,.169+j*.348,j*.018)
		k.place("patinated",r,Vector3(width,.348,width),TYRE,b)
		for i in 3:
			k.place("patinated",r+b.y*(i-1)*.079,Vector3(width+.048,.054,width+.048),TAR,b)
		k.place("patinated",r+.18*b.y,Vector3(.633,.038,.633),WELD,b)
		k.place("patinated",r+.202*b.y,Vector3(.48,.033,.48),"171919",b)
	yard.shape(p+Vector3.UP*(.17*rows),Vector3(1.03,.345*rows,1.03))


func engine(p: Vector3,b: Basis,scale_by: float) -> void:
	var s0 := scale_by
	var shaft := p-b.y*.31*s0
	k.place("steel",p,Vector3(1.31,.849,1.7)*s0,IRON,b)
	k.place("steel",p+b.y*.47*s0,Vector3(1.53,.168,1.8)*s0,ROUGE,b)
	for i in 9:
		var a := shaft+(i*.066)*b.y*s0+b.z*.89*s0
		k.place("steel",a,Vector3(1.299,.037,.161)*s0,STEEL,b)
	for side: int in [-1,1]:
		for i in 4:
			var a := p+b*Vector3(side*.61,.28,.578-.431*i)*s0
			var elbow := a+b*Vector3(side*(.362+i*.08),.179,0)*s0
			var end := elbow+b*Vector3(side*(.12+.038*i),.477+i*.15,-.14)*s0
			beam(a,elbow,.219*s0,STEEL,"patinated")
			beam(elbow,end,.213*s0,STEEL,"patinated")
			var tip := end+(end-elbow)*.14
			beam(end,tip,.24*s0,IRON,"patinated")
			beam(tip,tip+(end-elbow)*.021,.181*s0,TAR,"patinated")
		k.place("steel",p+b*Vector3(.27*side,.72,0)*s0,Vector3(.451,.434,.74)*s0,COPPER,b)
		k.place("patinated",p+b*Vector3(.245*side,.718,.368)*s0,
			Vector3(.344,.161,.344)*s0,TYRE,b*Basis(Vector3.RIGHT,PI*.5))


func tower(x: float,z: float,h: float,yaw: float,name: String,variant: int) -> void:
	var b := Basis(Vector3.UP,yaw)
	var base: Vector3 = yard.at(x,z)
	var top := base+Vector3.UP*h
	var rise := top+Vector3.UP*3.15
	for side: int in [-1,1]:
		for span: int in [-1,1]:
			var offset := b*Vector3(2.29*side,0,1.845*span)
			var q := top+offset
			var foot: Vector3 = yard.at(q.x,q.z)
			beam(foot-Vector3.UP*.38,rise+offset,.212,IRON)
			yard.part("flaking",foot+Vector3.UP*.432,Vector3(.771,1.1,.714),"86705e",b,true)
			for lift in 3:
				var p := q-Vector3.UP*h*(lift+.5)/3.
				k.place("steel",p,Vector3(.346,.351,.318),ROUGE,b)
			var a := top+b*Vector3(-2.29*side,0,1.845*span)
			beam(a+Vector3.UP*1.04,q+Vector3.UP*1.04,.095,STEEL)
			beam(a-Vector3.UP*.28,q-Vector3.UP*.28,.224,COPPER)
			if span==1:
				var corner := q-b.z*3.69
				beam(q,corner+Vector3.UP*.04,.19,WELD)
				beam(corner+Vector3.UP*1.04,q+Vector3.UP*1.04,.09,STEEL)
				for lift in 2:
					var dy := -Vector3.UP*h*(lift+.5)*.5
					beam(q+dy-Vector3.UP*h*.246,corner+dy+Vector3.UP*h*.246,.153,IRON)
					beam(q+dy+Vector3.UP*h*.246,corner+dy-Vector3.UP*h*.246,.146,STEEL)
			if side==1:
				for lift in 2:
					var drop := Vector3.UP*h*(lift+.5)*.5
					beam(a-drop-Vector3.UP*h*.246,q-drop+Vector3.UP*h*.246,.155,WELD)
					beam(a-drop+Vector3.UP*h*.246,q-drop-Vector3.UP*h*.246,.133,STEEL)
				beam(a-Vector3.UP*h*.5,q-Vector3.UP*h*.5,.163,COPPER)
	yard.part("timber",top-Vector3.UP*.143,Vector3(5.45,.269,4.54),WELD,b,true)
	for j in 12:
		var r := b*Vector3(-2.85+j*.513,.065*sin(j*2.61),.04)
		if j!=variant%9+1:
			k.place("steel",rise+r,Vector3(.517,.093,5.16),ROUGE if j%4==0 else SCRAP[j%6],b*Basis(Vector3.RIGHT,.084))
		var w := top+b*Vector3(-2.377+j*.434,.44,1.91)
		if j!=3:
			k.place("flaking",w,Vector3(.431,.81+rng.randf_range(-.246,.217),.095),
				SCRAP[j%6] if j%4 else ROUGE,b*Basis(Vector3.BACK,.063))
	for side: int in [-1,1]:
		var arm := top+b*Vector3(2.41*side,0,1.88)
		beam(arm,arm+b.x*.741*side+Vector3.UP*1.76,.067,IRON)
		var pole := arm+b.x*1.14*side+Vector3.UP*4.37
		beam(arm+b.x*.77*side,pole,.097,COPPER)
		beam(pole-Vector3.UP*1.19,rise+b*Vector3(1.62*side,0,.66),.127,IRON)
		pennant(pole,yaw,1.82,4.96,side+variant)
	for j in 4:
		var q := rise+b*Vector3((j-1.5)*.72,.38,1.99)
		k.place("patinated",q,Vector3(.606,.54,.606),TAR,b*Basis(Vector3.RIGHT,PI*.5))
		k.place("beacon" if j!=variant%4 else "round",q+b.z*.267,Vector3(.436,.436,.148),LAMP,b)
	var mast := rise+b*Vector3(-1.87,5.6,-1.07)
	beam(mast-Vector3.UP*6.48,mast,.107,IRON)
	for j in 5:
		var c := mast-Vector3.UP*(.36+j*.364)
		beam(c-b.x*(1.2-.117*j),c+b.x*(1.2-.117*j),.071,IRON)
	k.place("beacon",mast,Vector3(.244,.34,.244),RED)
	wire(mast,rise+b*Vector3(2.41,0,-1.36),1.42,.048)
	var ladder_head := top+b*Vector3(-1.16,1.13,-2.21)
	for side in [-.43,.43]:
		var q := ladder_head+b.x*float(side)
		beam(q,q-Vector3.UP*(h+2.03),.067,STEEL)
	for j in ceili((h+1.7)*2.79):
		var p := ladder_head-Vector3.UP*(.17+j*.36)
		beam(p-b.x*.43,p+b.x*.43,.055,IRON)
	yard.hire("mohawk" if variant%2 else "los-2",name,x,z,yaw,
		"I can pick out a bad bearing clear across the lot.","","",h-.013)


func light(p: Vector3,tint: String,reach: float) -> void:
	var source := OmniLight3D.new()
	source.position = p
	source.light_color = Color(tint)
	source.light_energy = 3.28
	source.omni_range = reach
	source.distance_fade_enabled = true
	source.distance_fade_begin = 38.
	source.distance_fade_length = 18.
	yard.body.add_child(source)
