extends "res://world/towns/fittings.gd"

# Small clusters follow the actual slope at the side of a road, entrance or
# lot. Keep the approach, navigation posts and existing pickups in the clear.
const Salvage = preload("res://world/salvage.gd")
const Flora = preload("res://world/dry_scrub.gd")
const Batch = preload("res://world/static_batch.gd")
const Stock = preload("res://world/model_stock.gd")
var details
var center: Vector2
var clumps := {}
var weeds := Flora.new()


func point(x: float,z: float) -> Vector3:
	return details.location(x-center.x,z-center.y)


func bed(x: float,z: float,density: int,radius: float,scale_by := 1.) -> void:
	for i in density:
		var p := point(x+rng.randfn()*radius,z+rng.randfn()*radius)
		var r := scale_by*rng.randf_range(.33,1.09)
		if i%3==0:
			var a := r*rng.randf_range(.14,.46)
			k.place("scree"+str(i%4),p,Vector3(a,.54*a,a*.74),"b39977",Basis(Vector3.UP,rng.randf()*TAU))
			continue
		var id: int = [1,7,8,9,0,10,1,7][rng.randi()%8]
		if not clumps.has(id):
			clumps[id] = Batch.new()
			clumps[id].template = weeds.mesh(id)
		var axis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(r,.87*r,r))
		clumps[id].add(Transform3D(axis,p),Color("d3bc94") if i%5==0 else Color.WHITE)


func wreck(x: float,z: float,yaw: float,variant: int) -> void:
	var p := point(x,z)
	var f := Vector3(sin(yaw),0,cos(yaw))
	var ahead := point(x+f.x*1.73,z+f.z*1.73)-point(x-f.x*1.73,z-f.z*1.73)
	var lateral := point(x+f.z,z-f.x)-point(x-f.z,z+f.x)
	var surface := ahead.cross(lateral).normalized()
	Salvage.new().add(details.root,p-Vector3.UP*.035,ahead.normalized(),variant,surface)
	bed(x+f.z,z-f.x,13,1.31,.89)


func post(x: float,z: float,yaw: float) -> Vector3:
	var a := point(x,z)-Vector3.UP*.5
	var tip := a+Vector3(yaw,8.32,-.34)
	beam(a,tip,.23,SAND)
	for i in 2:
		var p := tip+Vector3.DOWN*(.57+i*.64)
		beam(p+Vector3.LEFT*1.68,p+Vector3.RIGHT*1.68,.15,"8f6046")
		for dx in [-1.4,-.7,.7,1.4]:
			k.place("patinated",p+Vector3(dx,.21,0),Vector3(.17,.32,.17),BLUE)
	return tip


func street(x: float,z: float,dx: float,dz: float,amount: int) -> void:
	var last := Vector3.INF
	for i in amount:
		var tip := post(x+i*dx,z+i*dz,rng.randf_range(-.72,.64))
		if last.is_finite():
			for u in [-1.41,.7,1.41]:
				var anchor := Vector3(u,-.41,0)
				wire(last+anchor,tip+anchor,rng.randf_range(.84,2.13),.033)
		last = tip
		bed(x+i*dx,z+i*dz,13,1.1)


func barrier(x: float,z: float,yaw: float) -> void:
	var dir := Basis(Vector3.UP,yaw)
	var p := point(x,z)
	k.place("stone",p+Vector3.UP*.12,Vector3(3.5,.42,.86),STEEL,dir)
	k.place("stone",p+Vector3.UP*.51,Vector3(3.45,.91,.44),BONE,dir)
	for i in 6:
		k.place("steel",p+dir*Vector3(-1.33+i*.52,.62,.24),Vector3(.28,.65,.088),RUST,dir*Basis(Vector3.BACK,-.37))


func build(site) -> void:
	details = site
	var xz: Array = site.world.sectors.catalog[site.site].xz
	center = Vector2(xz[0],xz[1])
	k = site.kit
	rng.seed = site.site.hash()
	match site.site:
		"mart":
			wreck(-115,2655,-.52,0)
			wreck(-110.71,2652,.39,4)
			wreck(-88.45,2657,2.9,1)
			wreck(-82.7,2657,1.23,7)
			street(-78,2642,-.52,17.,4)
			for i in 4:
				var p := point(-91.6+i*.54,2644.+.32*i)
				k.place("steel",p+Vector3.UP*.41,Vector3(.048,.74,1.12),IRON)
				k.place("steel",p+Vector3.UP*.74,Vector3(.058,.09,1.12),STEEL)
			for i in 5:
				bed(-118.+i*8.,2642.,16,1.05,.71)
			barrier(-92.7,2666,-.51)
			barrier(-117.,2663,.07)
			bed(-110.,2671,24,1.1)
			bed(-92.,2667,13,.8)
			Stock.place(site.root,71,point(-111.,2643.6),.27,1.38)
		"cavern":
			wreck(-316.,2160.9,1.32,2)
			wreck(-294.5,2165.,-.39,4)
			street(-320.,2156.,.8,15.,3)
			for i in 3:
				var light := OmniLight3D.new()
				light.position = point(-304.,2146.-7.*i)+Vector3(1.46,3.79,0)
				light.light_color = Color("ffa95d")
				light.light_energy = 2.1
				light.omni_range = 6.41
				site.root.add_child(light)
			for i in 6:
				var side := 1 if i%2 else -1
				var x := -304.+side*(4.62+i*.31)
				var z := 2153.+i*3.86
				bed(x,z,24,1.45,1.29)
				var p := point(x,z)
				k.place("scree2",p,Vector3(1.4,.91,1.4),"cab593")
			for side: int in [-1,1]:
				var last := Vector3.INF
				for j in 7:
					var p := point(-304+side*(3.76+.15*j),2152.+j*2.32)
					beam(p-Vector3.UP*.22,p+Vector3.UP*1.12,.141,SAND)
					if last.is_finite() and j!=5:
						wire(last+Vector3.UP,p+Vector3.UP,.22,.046)
					last = p
		"belton":
			street(-437.,103.,1.4,14.6,3)
			wreck(-381.7,119.,.52,8)
			for j in 22:
				var side := 1 if j%2 else -1
				var z := 99.+1.57*j
				var x := -403.+side*(9.1+1.73*sin(j*1.58))
				bed(x,z,12,.94,1.17)
				var a := rng.randf_range(.27,1.26)
				k.place("scree"+str(j%4),point(x+side*a,z),Vector3(a,.64*a,a*1.35),"a89775")
			for j in 6:
				var p := point(-411.3+.26*j,103.+j*1.76)
				k.place("timber",p+Vector3.UP*.72,Vector3(.16,2.6,.19),"806748",Basis(Vector3.BACK,.15*sin(j)))
				k.place("steel",p+Vector3.UP*1.5,Vector3(.28,.17,.27),RUST)
			for x in [-408.65,-397.35]:
				var a := point(x,99.)
				beam(a+Vector3.UP*.5,a+Vector3.UP*4.17,.31,BLUE,"patinated")
				beam(a+Vector3.UP*4.,a+Vector3(0,4.,-5.),.31,BLUE,"patinated")
				beam(a+Vector3.UP*.37,a+Vector3(0,-.73,6.3),.41,STEEL,"patinated")
		"carswell":
			wreck(-2886.,-5792.,.42,3)
			wreck(-2855.,-5794.,2.04,6)
			street(-2887.,-5795.,19.,-1.,4)
			for j in 14:
				var p := point(-2910.+j*8.3,-5801.)
				bed(-2910.+j*8.3,-5801.,14,1.31,1.4)
				if j%4:
					k.place("steel",p,Vector3(.22,3.1,.21),SAND,Basis(Vector3.BACK,sin(j)*.23))
		"fort_hood":
			street(-9.,-2312.,21.,-.4,5)
			for x in [-4.,2.,32.,66.,72.]:
				barrier(x,-2271.+sin(x)*2.,sin(x)*.38)
				bed(x,-2270.,18,1.16)
			wreck(-5.,-2294.,1.54,1)
	for id in clumps:
		clumps[id].publish(site.root,"Brittlebush",Flora.material(),138.)
	details = null
