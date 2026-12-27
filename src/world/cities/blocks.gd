extends RefCounted

const Plan = preload("res://world/cities/plan.gd")
const BATCH = preload("res://world/static_batch.gd")
var material := ShaderMaterial.new()
var mesh := BoxMesh.new()
var shapes := {}
var bearing := Basis.IDENTITY
var pivot := Vector3.ZERO
var irradiated := false
var resolver
var ruins := preload("res://world/cities/ruins.gd").new()
var bindings := []
var palette := [Color("906852"),Color("b39278"),Color("735644"),Color("817364"),Color("c7ab86")]


func setup(source,profile) -> void:
	ruins.setup(profile)
	resolver = source
	mesh.size = Vector3.ONE
	material.shader = preload("res://world/cities/masonry.gdshader")
	material.set_shader_parameter("concrete",preload("res://rendering/materials/concrete_color.png"))
	material.set_shader_parameter("bricks",preload("res://rendering/materials/brick_color.png"))
	material.set_shader_parameter("stone_n",preload("res://rendering/materials/concrete_normal.png"))
	preload("res://world/cities/finishes.gd").apply(material)
	for key in Plan.SLOTS:
		var slot: Dictionary = resolver.spec(key,Vector3.ONE,Color.WHITE,key)
		slot.mesh_path = resolver.slots[slot.archive_key].mesh_path
		slot.resolved = resolver.lookup(slot)
		bindings.append(slot)


func solid(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	if not shapes.has(size):
		var shape := BoxShape3D.new()
		shape.size = size
		shapes[size] = shape
	var owner := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner,Transform3D(bearing,pivot+bearing*(at-pivot)))
	body.shape_owner_add_shape(owner,shapes[size])


func box(batch, p: Vector3, size: Vector3, color: Color, angle := 0.) -> void:
	if irradiated and color.a>.2:
		color.a = .83 if color.a>.95 else .35
	var rotation := bearing*Basis(Vector3.BACK,angle)
	batch.add(Transform3D(rotation*Basis.from_scale(size),pivot+bearing*(p-pivot)),color)


func shell(body, batch, p: Vector3, size: Vector3, seed_value: int, ruin: bool) -> void:
	var wall: Color = palette[seed_value%palette.size()]
	var roof := Color(.21,.17,.13,.65)
	# In ordinary neighbourhoods the blast can leave part of a penthouse,
	# a service core or an open upper storey. Preserve the surveyed towers.
	var cut := 0.
	if not ruin and size.y>=24.5 and size.y<104. and (seed_value>>16)%5<3:
		cut = minf(size.y-14.,3.5*(2.+float((seed_value>>19)%3)))
		size.y -= cut
	preload("res://beta/facades.gd").detail(self,batch,p,size,seed_value,ruin,wall,roof)
	var height := size.y
	if not ruin:
		var mass := size+Vector3.UP*7
		var centre := p+Vector3.UP*(height-7)*.5
		box(batch,centre,mass,wall)
		solid(body,centre,mass)
		box(batch,p+Vector3.UP*height,Vector3(size.x+.35,.6,size.z+.35),roof)
		if cut>0.:
			remnant(body,batch,p+Vector3.UP*height,size,cut,seed_value,wall,roof)
			return
		box(batch,p+Vector3(3,height+1,-3),Vector3(5,2,4),roof)
		if size.y<104.:
			skyline(batch,p,size,seed_value,roof,wall)
		return
	# Two broken wings leave the street-facing half accessible. Extend below
	# grade to meet the sloping terrain without levelling the entire block.
	var side := 1 if seed_value&8 else -1
	var end := 1 if seed_value&16 else -1
	wall = wall.darkened(.27)
	var h := maxf(2.5,snappedf(height*(.11+.081*(seed_value%8)),3.5))
	var wing := Vector3(size.x,h+7,3)
	var back := p+Vector3(0,(h-7)*.5,end*(size.z-3)*.5)
	box(batch,back,wing,wall)
	solid(body,back,wing)
	var low := maxf(2,snappedf(h*.52,1.))
	var edge := p+Vector3(side*(size.x-3)*.5,(low-7)*.5,-end*1.5)
	var dims := Vector3(3,low+7,size.z-3)
	box(batch,edge,dims,wall.darkened(.24))
	solid(body,edge,dims)
	box(batch,back+Vector3(-side*size.x*.25,h*.5+4,0),Vector3(size.x*.5,2,2.9),wall)
	for j in 4:
		var height_left := .7+float((seed_value>>(j*3))&7)*.42
		var off := Vector3(size.x*(j-1.5)*.22,h+height_left*.48,end*(size.z-3)*.5)
		box(batch,p+off,Vector3(.3,height_left,.4),Color(.13,.09,.06,.62),.17*(j-2))
	for i in 3:
		var slab := p+Vector3(side*(i*3-1),.5+i*.38,end*(size.z*.25-2*i))
		box(batch,slab,Vector3(6,.94,4),roof,side*(.17*i-.31))
	# Projecting floor stubs give the exposed core a readable section.
	for y in range(3,int(h),7):
		box(batch,p+Vector3(0,y,-end*(2.5-size.z*.5)),Vector3(size.x-.7,.38,4.4),roof)
	for j in 3:
		var shard := p+Vector3((j-1)*size.x*.26,.42,end*(size.z*.21-2.))
		box(batch,shard,Vector3(1.35,.88,1.4),roof,.42*j)
	# Collapse debris has a single low obstacle. The open side stays clear.
	solid(body,p+Vector3(2*side,.4,end*(size.z*.25-2)),Vector3(11,1.2,7))


func begin(id: String, key: Vector2i, lots: Array, destroyed: bool) -> Dictionary:
	var spec: Dictionary = bindings[int(destroyed)].duplicate()
	var batch := BATCH.new()
	batch.template = mesh
	var body := StaticBody3D.new()
	body.name = "%s_%d_%d_%d"%[id,key.x,key.y,int(destroyed)]
	body.position = lots.front()[1]
	spec.instance_id = str(body.name)
	resolver.tag(body,spec,spec.resolved)
	return {"body":body,"batch":batch,"spec":spec,"parcels":{},"parts":{},"cursor":0,"hot":0}


func advance(job: Dictionary, id: String, lots: Array, destroyed: bool, start: int) -> bool:
	var body: StaticBody3D = job.body
	var spec: Dictionary = job.spec
	while job.cursor<lots.size():
		if Time.get_ticks_usec()-start>560:
			return false
		var lot: Array = lots[job.cursor]
		job.cursor += 1
		if lot[4]!=destroyed:
			continue
		var local: Vector3 = body.basis.inverse()*(lot[1]-body.position)
		var address := "%s_%d_%d"%[id,lot[0].x,lot[0].y]
		bearing = Basis(Vector3.UP,-lot[5])
		pivot = local
		irradiated = lot[7]
		job.parcels[address] = Transform3D(bearing*Basis.from_scale(lot[2]),local)
		if irradiated:
			job.hot += 1
		if spec.resolved.is_empty():
			var fitted := ruins.install(self,job,id,lot)
			if not fitted:
				shell(body,job.batch,local,lot[2],lot[3],destroyed)
			ruins.front.scatter(ruins,self,job,id,lot,fitted)
			if not destroyed and Plan.CROWNS.has(lot[0]):
				spire(job.batch,local,lot[2],lot[0].x)
		else:
			var item := spec.duplicate(true)
			item.instance_id = address
			item.id = address
			item.transform = {"scale":[lot[2].x,lot[2].y,lot[2].z]}
			var model: Node3D = resolver.create(item)
			model.rotation.y = -lot[5]
			model.position = local
			body.add_child(model)
	body.set_meta("irradiated",job.hot)
	body.set_meta("parcels",job.parcels)
	ruins.Parts.publish(job)
	job.batch.publish(body,"CityBlocks",material,1220. if id=="dfw" else 780.)
	return true


func skyline(batch, p: Vector3, size: Vector3, seed_value: int, roof: Color, stone: Color) -> void:
	var trim := Color(.28,.19,.12,.65)
	var top := p+Vector3.UP*size.y
	var canopy := Color("39635f") if seed_value%3 else Color("90482c")
	canopy.a = .65
	if size.y<24.:
		# Shop awnings, fascia, vents and masonry party walls.
		for side in [-1,1]:
			var street := p+Vector3(0,3.3,(size.z*.5+.53)*side)
			box(batch,street,Vector3(size.x*.86,.44,1.6),canopy)
			box(batch,street+Vector3.UP*.63,Vector3(size.x*.64,.94,.42),trim)
			box(batch,top+Vector3((size.x*.5-.18)*side,.44,0),Vector3(.47,1.21,size.z),roof)
		if seed_value%3:
			box(batch,top+Vector3(-3,1.,3),Vector3(.76,3.,.94),trim)
		return
	for side in [-1,1]:
		box(batch,p+Vector3(side*size.x*.375,size.y*.5,0),Vector3(.49,size.y+.52,size.z+.58),roof)
	match (seed_value/24)%4:
		0:
			for i in 3:
				box(batch,top+Vector3.UP*(i*3.5+1.75),Vector3(size.x-2-i*2,3.5,size.z-2-i*2),stone)
			box(batch,top+Vector3.UP*14,Vector3(.35,10,.35),trim)
		1:
			for i in range(4,int(size.y),7):
				box(batch,p+Vector3.UP*i,Vector3(size.x+.38,.49,size.z+.38),roof)
		2:
			box(batch,top+Vector3(-3,3,0),Vector3(size.x*.45,7,size.z),stone)
			box(batch,top+Vector3(1,4,0),Vector3(size.x*.67,.64,size.z),trim,-.65)
		_:
			for i in 3:
				box(batch,top+Vector3(-size.x*.35+i*2,3,3),Vector3(.81,8.,1.04),trim)


func spire(batch, p: Vector3, size: Vector3, lon: int) -> void:
	var rim := Color(.2,.22,.19,.62)
	var neon := Color(.14,.89,.47,.13)
	var accent := Color(.86,.61,.25,.13)
	var summit := p+Vector3.UP*size.y
	for side in [-1,1]:
		var base := p+Vector3(side*(size.x*.5+.2),size.y*.5,0.)
		box(batch,base,Vector3(.6,size.y,size.z+.35),rim)
		for end in [-1,1]:
			var line := base+Vector3(side*.25,0,end*(size.z*.5+.28))
			for j in 6:
				if (j+lon+side*end)%7==0:
					continue
				var start := line+Vector3.UP*size.y*((j+.5)/6.-.5)
				box(batch,start,Vector3(.54,size.y/6.,.56),neon if lon==-1231 else accent)
	if lon==-1231:
		for i in 4:
			var width := size.x-i*2.1
			box(batch,summit+Vector3.UP*(4.*i+2.),Vector3(width,4.,width),rim)
			box(batch,summit+Vector3.UP*(4.*i+4.),Vector3(width+.21,.45,width+.21),neon)
	else:
		for j in 8:
			var step_h := 21.-j*2.55
			box(batch,summit+Vector3((j-3.5)*1.6,step_h*.5,0),Vector3(1.65,step_h,size.z),rim)
		box(batch,summit+Vector3.UP*12.25,Vector3(.54,24.,size.z+.4),accent,.56)


func remnant(body,batch,top: Vector3,size: Vector3,h: float,key: int,wall: Color,roof: Color) -> void:
	var east := 1. if key&8 else -1.
	var rear := 1. if key&16 else -1.
	var inset := (key>>16)%5
	var iron := Color(.164,.117,.084,.63)
	var steel := Color(.42,.23,.15,.63)
	var floor_count := roundi(h/3.5)
	if inset==0:
		# Asymmetric office setbacks. The old parapets survive on one face.
		for i in floor_count:
			var dims := Vector3(size.x-2.2-1.21*i,3.5,size.z-1.5-.95*i)
			var pos := top+Vector3(.47*i*east,i*3.5+1.75,.40*i*rear)
			solid(body,pos,dims)
			box(batch,pos,dims,wall)
			box(batch,pos+Vector3.UP*1.64,dims*Vector3(1.09,.11,1.04),roof)
		var mast := top+Vector3(east*2.2,h+2.76,rear*1.5)
		box(batch,mast,Vector3(.24,6.1,.28),steel)
		box(batch,mast+Vector3.UP*1.13,Vector3(2.43,.16,.21),iron)
		return
	var width := size.x*(.51 if inset==1 else .28)
	var depth := size.z*.78
	var core := top+Vector3(east*(size.x-width)*.45,h*.5,rear*.71)
	var mass := Vector3(width,h,depth)
	solid(body,core,mass)
	box(batch,core,mass,wall.darkened(.24))
	box(batch,core+Vector3.UP*h*.5,Vector3(width+.43,.51,depth+.34),roof)
	# Projecting slabs are broken off at different depths. A few columns
	# extend past the last floor. The lower street footprint is unchanged.
	for i in floor_count:
		var span := (size.x-width)*(.88-.13*i)
		var edge := top+Vector3(east*(size.x*.5-width-span*.5-.49),3.5*(i+1),0.)
		var slab := Vector3(span,.36,depth+.12)
		if inset==1 or i<floor_count-1:
			box(batch,edge,slab,roof,.0 if i<floor_count-1 else .23*east)
		for side: float in [-1.,1.]:
			var post := edge+Vector3(-east*span*.41,-1.66,side*(depth*.5-.32))
			if i==floor_count-1:
				post.y -= .26
			box(batch,post,Vector3(.39,3.92,.41),iron)
			if side==rear and inset==1:
				box(batch,edge+Vector3(0.,-1.33,side*depth*.49),Vector3(span,1.91,.37),steel)
	if inset==2:
		var lintel := top+Vector3(-east*size.x*.22,h*.65,depth*.49)
		box(batch,lintel,Vector3(size.x*.67,.67,.52),steel,east*.76)
