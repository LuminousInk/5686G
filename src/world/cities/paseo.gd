extends RefCounted

# Paired restaurant terraces occupy the banks of the shallow remnant canal.
const IRON := "33312d"
const STONE := "cbaf83"
const WINDOW := "172023"
const TILE := "9d4930"
const PAINT := ["c25834","50857a","c48c31","6a8588","984135","dfaa51"]
var kit
var index: int
static var ripples: ShaderMaterial


func build(owner, kind: String) -> void:
	kit = owner
	index = (int(kit.slot.get_slice("_",2))-1)/4
	match kind:
		"canal_bed":
			preload("res://world/cities/river_craft.gd").new().build(kit,index)
			if index in [0,5]:
				sluice(-1 if index==0 else 1)
			for side in [-1,1]:
				terrace(side)
			var side := 1 if index%2==0 else -1
			var pole := Vector3(side*6.83,0,-4.15)
			box(pole+Vector3.UP*1.4,Vector3(.064,2.8,.064),IRON)
			kit.place("drum",pole+Vector3.UP*1.1,Vector3(1.33,.1,1.33),TILE)
			collision(pole+Vector3.UP*.76,Vector3(1.,.78,1.))
			for i in 12:
				var a := Basis(Vector3.UP,i*TAU/12.)
				box(pole+a*Vector3(0,2.78,.66),Vector3(.69,.054,1.33),
					PAINT[index] if i%2 else STONE,a*Basis(Vector3.RIGHT,.31))
			if index in [1,4]:
				var planting := preload("res://world/cities/frontage.gd").new()
				planting.k = kit
				planting.rng.seed = index
				planting.orchard(Vector3(-side*6,0,4),6.)
		"canal_span": bridge()
		"canal_arch":
			box(Vector3(0,2,0),Vector3(2,4,3),STONE)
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
	var trim: String = PAINT[(lot*5+1)%6]
	var bank := Vector3(side*7.7,0,0)
	box(bank,Vector3(5.4,.76,14),STONE)
	collision(bank,Vector3(5.4,.76,14))
	var building := Vector3(side*14.4,height*.5,0)
	box(building,Vector3(8,height,13.95),STONE,Basis.IDENTITY,"brick" if lot%3==0 else "stone")
	collision(building,Vector3(8,height,14))
	preload("res://world/cities/river_market.gd").new().build(kit,index,side,height)
	for floor_no in int(height/3.6):
		var y := 2.+3.6*floor_no
		for bay in range(-5,6,2):
			var p := Vector3(10.36*side,y,bay)
			box(p,Vector3(.14,2.6,1.46),WINDOW)
			box(p+Vector3.UP*1.36,Vector3(.33,.16,1.8),STONE)
			if floor_no==0:
				box(p-Vector3(side*.08,0,0),Vector3(.12,2.6,.1),trim)
			elif (lot+bay+floor_no)%3!=0:
				box(p+Vector3(-side*.08,0,.9),Vector3(.16,2.63,.34),trim)
		if floor_no>0 and (lot+floor_no)%4!=0:
			box(Vector3(9.7*side,y-1.5,0),Vector3(1.65,.21,13.5),TILE)
			rail(Vector3(8.94*side,y-1.4,0),13)
	box(Vector3(side*14.4,height,0),Vector3(8.6,.38,13.95),TILE)
	# Individual strips break away from the canvas at the abandoned end.
	for j in 19:
		if (lot*7+j)%13==0:
			continue
		var fall := .78 if j==lot else .24
		box(Vector3(side*9.,3.3-(fall-.24),.54*(j-9)),Vector3(3,.08,.54),
			trim if j%4 else STONE,Basis(Vector3.BACK,side*fall))
	rail(Vector3(side*5.12,.38,4.3),5.)
	rail(Vector3(side*5.12,.38,-4.3),5.)
	for z in [-5.6,5.6]:
		var foot := Vector3(side*5.32,0,z)
		box(foot+Vector3.UP*1.86,Vector3(.11,3.72,.11),IRON)
		box(foot+Vector3.UP*3.69,Vector3(.28,.55,.28),"ffca69",Basis.IDENTITY,"lamp")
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
