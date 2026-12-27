extends RefCounted

# The old civic districts are protected from procedural city lots. Build
# the occupied edges of those clearings around the surviving tracks.
const IRON := "473c38"
const OXIDE := "94462c"
const SAND := "bfa68d"
const GREEN := "34645b"
const RED := "843827"
const INK := "222426"
const STRAW := "cc963c"
const GREY := "747779"
var site
var art
var rig = preload("res://world/worksites.gd").new()
var sign = preload("res://world/mineworks.gd").new()
var rng := RandomNumberGenerator.new()


func build(owner) -> void:
	site = owner
	art = site.kit
	rig.kit = art
	rig.layout = site
	sign.rig = rig
	rng.seed = 411078
	if site.site=="capitol":
		rangers()
	else:
		preload("res://world/cities/furnace.gd").new().build(self)


func ground(x: float,z: float) -> Vector3:
	return site.location(x-63.,z-76.) if site.site=="capitol" else site.location(x,z)


func rangers() -> void:
	# Leave the bounty board, Pike's patrol car and the gate through the
	# sandbags clear. The wire crosses six metres above the approach.
	var left := scaffold(ground(-11.,43.),9.16,GREEN,true)
	var right := scaffold(ground(28.,45.),6.42,IRON,false)
	var flank := scaffold(ground(-46.,-7.),10.21,OXIDE,true)
	rig.cable(left,right,2.43,.079)
	rig.cable(left,flank,3.71,.091)
	rig.cable(left-Vector3.UP*.46,right-Vector3.UP*1.12,2.96,.056)
	for i in 5:
		var p := ground(-17.+i*3.,45.)
		if i!=2:
			rig.base(p+Vector3(0.,.79,0.),Vector3(2.85,1.94,1.),SAND)
			art.place("steel",p+Vector3(0.,1.36,.52),Vector3(2.85,.33,.11),OXIDE)
	# A cannibalised row of market sheds backs onto the high northern rim.
	var relay := ground(0.,-82.)
	var tank := tankhouse(ground(-26.,-72.),16.,4.76,GREEN)
	var farm := tankhouse(ground(33.,-98.),9.23,3.72,RED)
	warehouse(ground(-7.,-76.),13.3,10.,8.3,RED,3)
	warehouse(ground(14.,-91.),17.,12.6,6.,GREEN,2)
	warehouse(ground(32.,-72.),19.,13.2,9.6,OXIDE,1)
	warehouse(ground(-40.,-67.),11.,10.4,6.7,GREY,0)
	warehouse(ground(-57.,4.),15.6,12.,7.85,RED,2)
	var mast := relay+Vector3.UP*22.
	rig.bar(relay-Vector3.UP*2.,mast,.31,IRON)
	for j in 4:
		var pt := mast-Vector3.UP*(j*1.1)
		rig.bar(pt-Vector3.RIGHT*1.38,pt+Vector3.RIGHT*1.38,.17,SAND)
	rig.cable(tank,mast,3.17,.081)
	rig.cable(mast,farm,4.53,.076)
	rig.cable(tank,flank,4.21,.076)
	rig.cable(farm,ground(46.,-52.)+Vector3.UP*11.,3.71,.076)
	var antenna := ground(46.,-52.)
	rig.bar(antenna,antenna+Vector3.UP*12.,.26,GREY)
	sign.streamer(antenna+Vector3.UP*11.7,.83)
	var yard := ground(48.,5.)
	for j in 5:
		var box := yard+Vector3(-3.6+j*1.43,.77,cos(j*2.7)*1.05)
		rig.base(box,Vector3(1.33,1.93,1.36),GREEN if j%2 else IRON,"steel")
		for h in [-.45,.47]:
			art.place("steel",box+Vector3.UP*h,Vector3(1.43,.12,1.46),SAND)


func scaffold(p: Vector3,height: float,color: String,flag: bool) -> Vector3:
	var top := p+Vector3.UP*height
	for i in 4:
		var turn := Basis(Vector3.UP,i*PI*.5)
		var corner := p+turn*Vector3(1.8,0.,1.8)
		var next := p+turn*Vector3(-1.8,0.,1.8)
		rig.bar(corner-Vector3.UP*2.4,corner+Vector3.UP*(height+.71),.31,IRON)
		rig.base(corner-Vector3.UP*.35,Vector3(.74,2.85,.74),SAND)
		for k in 2:
			var low := Vector3.UP*height*.5*k
			var high := low+Vector3.UP*height*.5
			rig.bar(corner+low,next+high,.138,RED)
			rig.bar(corner+high,next+low,.13,IRON)
			rig.bar(corner+low,next+low,.18,IRON)
		var shift := top+turn*Vector3(0.,1.81,2.11)
		art.place("steel",shift+Vector3.UP*1.01,Vector3(4.52,.52,.257),SAND,turn)
		art.place("steel",shift,Vector3(4.36,1.51,.18),INK,turn)
		for j in 5:
			var b := shift+turn*Vector3(j-2.,-.02,.19)
			rig.bar(b-Vector3.UP*1.62,b+Vector3.UP*1.13,.152,IRON)
	rig.base(top,Vector3(5.03,.36,5.1),IRON,"steel")
	art.place("steel",top+Vector3.UP*.7,Vector3(4.47,1.29,4.55),color)
	roof(top+Vector3.UP*3.16,5.83,5.75,color,0)
	var foot := top+Vector3(2.14,0.,-2.12)
	rig.bar(foot,foot+Vector3.UP*7.8,.17,IRON)
	if flag:
		sign.streamer(foot+Vector3.UP*7.62,1.05)
	else:
		art.place("beacon",foot+Vector3.UP*7.8,Vector3(.27,.36,.27),"ff6c36")
	var lamp := top+Vector3(0.,3.95,1.58)
	rig.bar(lamp,lamp+Vector3.BACK*1.31,.99,IRON,"patinated")
	rig.bar(lamp+Vector3.BACK*1.32,lamp+Vector3.BACK*1.39,.83,SAND,"lamp")
	return foot+Vector3.UP*6.27


func roof(p: Vector3,w: float,d: float,tone: String,damage: int) -> void:
	var n := ceili(w/1.31)
	var span := w/n
	for i in n:
		var missing := i<n-1 and i>0 and (i+damage*3)%11<damage
		if missing:
			continue
		var offset := (i+.5)*span-w*.5
		var tilt := rng.randf_range(-.12,.09) if i%4==0 else -.075
		var b := Basis(Vector3.RIGHT,tilt)
		var at := p+Vector3(offset,0.,rng.randf_range(-.16,.16))
		art.place("steel",at,Vector3(span+.05,.14,d),tone if i%5 else GREY,b)
		for j in 5:
			var seam := b*Vector3((j-2)*span*.2,.076,0.)
			art.place("steel",at+seam,Vector3(.066,.094,d),IRON,b)
	for i in 3:
		var y := p+Vector3(0.,-.35,(i-1)*.36*d)
		rig.bar(y-Vector3.RIGHT*w*.47,y+Vector3.RIGHT*w*.47,.23,IRON)


func warehouse(p: Vector3,w: float,d: float,h: float,tone: String,damage: int) -> void:
	# The missing roof panels reveal a blackened floor through the rafters.
	rig.base(p+Vector3.UP*(h*.43-2.),Vector3(w,h*.86+4.,d),tone,"brick")
	art.place("steel",p+Vector3.UP*h*.86,Vector3(w+.21,.24,d+.17),INK)
	roof(p+Vector3.UP*h,w+1.6,d+1.75,tone,damage)
	for s: float in [-1.,1.]:
		var face := p+Vector3.BACK*s*(d*.5+.08)
		var bays := maxi(3,roundi(w/2.21))
		for j in bays:
			var pt := face+Vector3(w*((j+.5)/bays-.5),h*.64,0.)
			var t := w/bays
			art.place("steel",pt,Vector3(t*.74,1.71,.15),INK)
			art.place("steel",pt+Vector3.BACK*.07*s,Vector3(.074,1.78,.14),GREY)
			art.place("stone",pt-Vector3.UP*.91,Vector3(t*.84,.19,.39),SAND)
			var pole := pt+Vector3(-t*.47,0.,.096*s)
			rig.bar(pole-Vector3.UP*(h*.64+1.44),pole+Vector3.UP*(h*.36),.26,IRON)
		var shutter := face+Vector3(w*.11,1.46,.13*s)
		art.place("steel",shutter,Vector3(4.22,3.04,.19),IRON)
		for j in 9:
			art.place("steel",shutter+Vector3(0.,j*.32-1.38,.09*s),Vector3(4.19,.112,.14),GREY)
		art.place("steel",shutter+Vector3(0.,1.86,.61*s),Vector3(5.29,.191,1.79),tone)
	var vent := p+Vector3(w*.32,h-1.,-d*.23)
	rig.bar(vent,vent+Vector3.UP*3.91,.69,IRON,"patinated")
	rig.bar(vent+Vector3.UP*3.91,vent+Vector3.UP*4.22,.94,SAND,"patinated")


func tankhouse(p: Vector3,h: float,r: float,tone: String) -> Vector3:
	var q := p+Vector3.UP*h
	for i in 6:
		var b := Basis(Vector3.UP,i*TAU/6.)
		var a := b.x*r*.81
		var c := a.rotated(Vector3.UP,TAU/6.)
		rig.bar(p+a-Vector3.UP*3.4,q+a,.43,IRON)
		rig.bar(p+a,q+c,.16,RED)
		rig.bar(p+c,q+a,.16,IRON)
		rig.base(p+a,Vector3(.94,4.56,.94),SAND)
	var full := q+Vector3.UP*r*1.67
	rig.bar(q-Vector3.UP*.39,full,2.*r,tone,"patinated")
	for i in 5:
		var band := q+Vector3.UP*i*r*.406
		rig.bar(band,band+Vector3.UP*.28,r*2.+.22,SAND if i==3 else IRON,"patinated")
	art.place("calotte",full,Vector3(r*2.16,r*.52,r*2.16),SAND)
	rig.bar(p-Vector3.UP*2.,q,.97,OXIDE,"patinated")
	var mast := full+Vector3.UP*4.79
	rig.bar(full,mast,.179,IRON)
	sign.streamer(mast,1.29)
	return mast
