extends RefCounted

# Paired restaurant terraces occupy the banks of the shallow remnant canal.
const IRON := "33312d"
const STONE := "cbaf83"
const TILE := "9d4930"
var kit
var index: int
static var ripples: ShaderMaterial


func build(owner, kind: String) -> void:
	kit = owner
	index = (int(kit.slot.get_slice("_",2))-1)/4
	match kind:
		"canal_bed":
			preload("res://world/cities/river_craft.gd").new().build(kit,index)
			preload("res://world/cities/river_watch.gd").new().build(kit,index)
			if index in [0,5]:
				sluice(-1 if index==0 else 1)
			for side in [-1,1]:
				terrace(side)
			var side := 1 if index%2==0 else -1
			if index!=4:
				var pole := Vector3(side*6.83,0,-4.15)
				box(pole+Vector3.UP*1.4,Vector3(.064,2.8,.064),IRON)
				kit.place("drum",pole+Vector3.UP*1.1,Vector3(1.33,.1,1.33),TILE)
				collision(pole+Vector3.UP*.76,Vector3(1.,.78,1.))
				for i in 12:
					if (index*3+i)%8<3: continue
					var a := Basis(Vector3.UP,i*TAU/12.)
					box(pole+a*Vector3(0,2.78,.66),Vector3(.69,.054,1.33),
						"6a4834" if i%2 else "937351",a*Basis(Vector3.RIGHT,.31))
			if index in [1,4]:
				var planting := preload("res://world/cities/frontage.gd").new()
				planting.k = kit
				planting.rng.seed = index
				planting.orchard(Vector3(-side*6,0,4),6.)
		"canal_span": bridge()
		"canal_arch":
			box(Vector3(0,2,0),Vector3(2,4,3),"a18561",Basis.IDENTITY,"spall")
			for y in [.4,2.8,3.75]:
				box(Vector3.UP*y,Vector3(2.28,.37,3.4),TILE)


func box(p: Vector3, size: Vector3, color: String, basis := Basis.IDENTITY, style := "stone") -> void:
	kit.place(style,p,size,color,basis)


static func water(root: Node3D) -> void:
	if not ripples:
		ripples = ShaderMaterial.new()
		ripples.shader = preload("res://world/cities/acequia.gdshader")
		ripples.set_shader_parameter("ripples",preload("res://world/materials/rock023_nrm_rgh.webp"))
	var ribbon := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(10.2,14)
	ribbon.mesh = plane
	ribbon.material_override = ripples
	ribbon.position.y = .21
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ribbon)


func collision(p: Vector3, size: Vector3) -> void:
	kit.boxes.append([p,size])


func terrace(side: int) -> void:
	var lot := index*2+int(side>0)
	var height := 8.+(lot*7%4)*3.6
	var bank := Vector3(side*7.7,0,0)
	box(bank,Vector3(5.4,.76,14),"947451",Basis.IDENTITY,"spall")
	collision(bank,Vector3(5.4,.76,14))
	preload("res://world/cities/river_ruin.gd").new().build(kit,lot,side,height)
	preload("res://world/cities/river_market.gd").new().build(kit,index,side,height)
	if index!=3:
		rail(Vector3(side*5.12,.38,4.3),5.)
	if index!=4:
		rail(Vector3(side*5.12,.38,-4.3),5.)
	for z in [-5.6,5.6]:
		if (index==3 and z>0.) or (index==4 and z<0.):
			continue
		var foot := Vector3(side*5.32,0,z)
		box(foot+Vector3.UP*1.86,Vector3(.11,3.72,.11),IRON)
		var working := posmod(index*3+int(z)+side,6)==0
		box(foot+Vector3.UP*3.69,Vector3(.28,.55,.28),"eda958" if working else "574f41",Basis.IDENTITY,"lamp" if working else "steel")
		box(foot+Vector3.UP*4,Vector3(.46,.14,.46),IRON)


func rail(start: Vector3, length: float) -> void:
	for y in [.19,.98]:
		box(start+Vector3.UP*y,Vector3(.08,.075,length),IRON)
	for j in int(length*2)+1:
		box(start+Vector3(0,.48,j*.5-length*.5),Vector3(.055,.96,.055),IRON)


func bridge() -> void:
	if index in [1,3,4]:
		preload("res://world/cities/river_landing.gd").new().bridge(kit,index)
		return
	box(Vector3.UP*.53,Vector3(15,.94,3),STONE)
	for j in range(-14,15):
		var angle := j*PI/29.
		var pt := Vector3(5.26*sin(angle),2.2*(cos(angle)-1.),0)
		var turn := Basis(Vector3.BACK,-atan2(2.2*sin(angle),5.26*cos(angle)))
		box(pt,Vector3(.66,.43,3.25),"905335" if j%5 else "b98b5d",turn)
		if absf(pt.x)>1:
			box(Vector3(pt.x,pt.y*.5,0),Vector3(.56,-pt.y,2.96),STONE)
	for z in [-1.44,1.44]:
		box(Vector3(0,2,z),Vector3(15,.13,.16),IRON)
		for i in range(-14,15):
			box(Vector3(i*.5,1.5,z),Vector3(.08,1,.09),IRON)


func sluice(end: int) -> void:
	preload("res://world/cities/river_landing.gd").new().gate(kit,end)
	# Terminate the pool at a barred flood control intake, clear of both footpaths.
	var p := Vector3(0,0,6.88*end)
	box(p+Vector3.UP*2.3,Vector3(10.1,5.4,.42),"242321")
	collision(p+Vector3.UP*2.3,Vector3(10,5,.47))
	for i in range(-13,14):
		box(p+Vector3(i*.35,1.9,-.34*end),Vector3(.078,3.8,.12),IRON)
	for y in [.48,2.1,3.74]:
		box(p+Vector3(0,y,-.37*end),Vector3(10,.17,.21),TILE)
	for x in [-4.81,0,4.81]:
		box(p+Vector3(x,2.08,0),Vector3(.71,4.54,1.24),STONE)
		box(p+Vector3(x,4.28,-.53*end),Vector3(.4,.22,.39),"f89741",Basis.IDENTITY,"lamp")
	box(p+Vector3.UP*4.45,Vector3(10.5,1.13,1),STONE)
	for x in [-3,3]:
		box(p+Vector3(x,5.54,0),Vector3(1.95,1.46,.74),"43625a")
		for j in 5:
			box(p+Vector3(x,5.24+j*.18,-.4*end),Vector3(1.66,.092,.19),IRON)
