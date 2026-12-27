extends RefCounted

# Intake yard outside the chip plant. Feeders run behind the robots so all
# three service fronts and the path through to the loading bay remain open.
const INK := "2d3031"
const PAINT := "467673"
const IVORY := "dfcb9c"
const RED := "964332"
const GOLD := "e19732"
const Stock = preload("res://world/model_stock.gd")
var rig := preload("res://world/worksites.gd").new()
var kit


func build(site) -> void:
	kit = site.kit
	rig.kit = kit
	var prev := Vector3.ZERO
	for index in 3:
		var p: Vector3 = site.location(101.+index*6.,1.)
		dock(p,index)
		var post := p+Vector3(1.39 if index!=1 else -1.39,0.,-1.34)
		var tip := post+Vector3.UP*4.65
		mast(post,tip,index)
		Stock.solid(site.root,Vector3(.52,2.,.54),post)
		if index>0:
			for z: float in [-.26,.26]:
				var at := Vector3(0.,0.,z)
				rig.cable(prev+at,tip+at,.43*index,.031)
		else:
			rig.cable(tip,site.location(97.,-30.)+Vector3.UP*7.42,1.94,.041)
		prev = tip
	# A repair stand beside the returns desk for the powered-down chassis.
	var hook: Vector3 = site.location(112.,-25.8)
	if Stock.available(31):
		for side: int in [-1,1]:
			var foot := hook+Vector3(1.21*side,0.,-.41)
			kit.place("steel",foot+Vector3.UP*1.18,Vector3(.094,2.68,.14),RED)
			kit.place("steel",foot,Vector3(.24,.22,1.42),INK)
		kit.place("steel",hook+Vector3(0.,2.51,-.41),Vector3(2.82,.19,.21),GOLD)
		for j in 2:
			var end := hook+Vector3(j*1.1-.52,1.37,-.07)
			rig.cable(hook+Vector3(j*2.-1.,2.54,-.41),end,.42,.025)
		rig.cable(prev,hook+Vector3(1.21,2.53,-.41),.99,.026)
	kit = null
	rig.kit = null


func dock(at: Vector3,index: int) -> void:
	var width := 2.6 if index!=1 else 2.16
	kit.place("stone",at-Vector3.UP*.102,Vector3(width+.17,.21,2.41),"8d8371")
	kit.place("steel",at-Vector3.UP*.097,Vector3(width,.218,2.29),INK)
	kit.place("patinated",at-Vector3.UP*.017,Vector3(1.74,.076,1.74),"5e5248")
	for i in 2:
		var side := i*2.-1.
		var x := side*(width*.5-.09)
		kit.place("steel",at+Vector3(x,.004,0.),Vector3(.148,.047,2.39),GOLD)
		for j in 8:
			kit.place("steel",at+Vector3(x,.014,-1.+.27*j),Vector3(.16,.039,.078),INK,
				Basis(Vector3.UP,side*-.57))
		var spur := at+Vector3(side*.78,.013,-.85)
		kit.place("steel",spur,Vector3(.28,.07,.63),RED)
		for j in 5:
			kit.place("steel",spur+Vector3(0.,.033,-.24+.12*j),Vector3(.24,.04,.05),INK)
	var tail := at+Vector3(0.,.074,-1.064)
	kit.place("steel",tail,Vector3(width,.24,.18),PAINT)
	kit.place("lamp",tail+Vector3(0.,.067,.092),Vector3(width-.14,.035,.013),"ffd899")


func mast(p: Vector3,tip: Vector3,index: int) -> void:
	var tint := PAINT if index!=1 else RED
	kit.place("steel",p+Vector3.UP*2.16,Vector3(.15,4.86,.19),INK)
	kit.place("steel",p+Vector3.UP*.22,Vector3(.61,.79,.52),INK)
	kit.place("steel",p+Vector3.UP*1.04,Vector3(.52,1.19,.42),tint)
	kit.place("steel",p+Vector3(0.,1.33,.206),Vector3(.44,.36,.049),IVORY)
	for i in 5:
		kit.place("steel",p+Vector3(0.,.65+.08*i,.221),Vector3(.37,.031,.05),INK)
	kit.place("lamp",p+Vector3(.116,1.35,.241),Vector3(.069,.08,.018),"8af4db")
	for i in 2:
		var dx := (-1. if i==0 else 1.)*.28
		var offset := Vector3(dx,0.,.034)
		rig.cable(p+Vector3.UP*2.34,p+offset+Vector3.UP*1.037,1.42,.034)
		kit.place("patinated",tip+Vector3(0.,-.02,dx),Vector3(.14,.24,.14),IVORY)
	kit.place("steel",tip-Vector3.UP*.14,Vector3(.15,.12,.92),RED)
	kit.place("steel",p+Vector3.UP*2.65,Vector3(.74,.79,.19),tint)
	kit.labels.append([p+Vector3(0.,2.65,.101),.005,71,Color("ffe4ac"),"0%d"%(index+1)])
	kit.place("steel",p+Vector3(0.,3.12,.12),Vector3(.9,.094,.54),INK)
	kit.place("lamp",p+Vector3(0.,3.061,.28),Vector3(.71,.045,.129),"ffdda1")
