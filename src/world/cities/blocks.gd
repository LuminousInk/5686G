extends RefCounted

# A single instance belongs to one district worker. No nodes, scene-tree
# lookups, physical shapes or rendering resources are created in this job.
const Plan = preload("res://world/cities/plan.gd")
const Front = preload("res://world/cities/streetfront.gd")
const MAX_LOTS := 8
const MAX_SHAPES := 24
const TILES_PER_JOB := 16


class Packet:
	var label: String
	var origin: Vector3
	var destroyed: bool
	var hot := 0
	var parcels: Dictionary[String, Transform3D] = {}
	var poses: Array[Transform3D] = []
	var sizes := PackedVector3Array()
	var buffer := PackedFloat32Array()
	var bounds := AABB()
	var sources: Dictionary[String, Dictionary] = {}
	var utility_model := false
	var model_yaw := 0.0
	var model_size := Vector3.ONE

	# MultiMesh TRANSFORM_3D with COLOR, three affine rows followed by RGBA.
	func add(pose: Transform3D, tint: Color) -> void:
		var b := pose.basis
		var p := pose.origin
		var box := pose*AABB(Vector3.ONE*-.5, Vector3.ONE)
		bounds = box if buffer.is_empty() else bounds.merge(box)
		buffer.append_array(PackedFloat32Array([
			b.x.x,b.y.x,b.z.x,p.x,b.x.y,b.y.y,b.z.y,p.y,
			b.x.z,b.y.z,b.z.z,p.z,tint.r,tint.g,tint.b,tint.a]))


var id: String
var focus: Vector2
var layout: Plan
var fallback: Array[bool] = []
var utility: Dictionary = {}
var total := 0
var queue: Array = []
var tiles: Dictionary = {}
var ready: Array[Packet] = []
var bearing := Basis.IDENTITY
var pivot := Vector3.ZERO
var irradiated := false
var palette: Array[Color] = [Color("906852"),Color("b39278"),Color("735644"),Color("817364"),Color("c7ab86")]


func survey() -> void:
	var data := {}
	layout.generate(id,data,focus)
	queue = data.queue
	tiles = data.tiles
	total = data.total
	prepare()


func prepare() -> void:
	# The queue's tail is nearest the arrival point. Send a small page at
	# a time so near streets appear before the outer district is complete.
	for i in mini(TILES_PER_JOB,queue.size()):
		var entry: Array = queue.pop_back()
		bake(entry[1],tiles[entry[1]],entry[2])
	ready.reverse()
	if queue.is_empty():
		tiles.clear()


func bake(key: Vector2i, lots: Array, destroyed: bool) -> void:
	var proxy: bool = fallback[int(destroyed)]
	var chunk := 0
	var packet: Packet
	for lot: Array in lots:
		if lot[4]!=destroyed:
			continue
		var district: String = lot[8]
		var works: bool = proxy and not destroyed and district=="freight" and not utility.is_empty() and lot[3]%3!=0
		var arcade: bool = proxy and not destroyed and district in ["market","exchange"] and lot[2].y>=7. and lot[3]%4!=0
		var model: bool = not proxy or (works and not utility.resolved.is_empty())
		var shapes := 5 if arcade else (3 if destroyed else 1)
		# Isolate optional scene instances. Arcades use five colliders and
		# cannot exceed the same attachment ceiling as the standard shells.
		if packet==null or model or packet.utility_model or packet.parcels.size()>=MAX_LOTS or packet.sizes.size()+shapes>MAX_SHAPES:
			packet = Packet.new()
			packet.label = "%s_%d_%d_%d"%[id,key.x,key.y,int(destroyed)]
			if chunk:
				packet.label += "_%d"%chunk
			chunk += 1
			packet.destroyed = destroyed
			packet.origin = lots.front()[1]
			ready.append(packet)
		var address := "%s_%d_%d"%[id,lot[0].x,lot[0].y]
		bearing = Basis(Vector3.UP,-lot[5])
		pivot = lot[1]-packet.origin
		irradiated = lot[7]
		packet.parcels[address] = Transform3D(bearing*Basis.from_scale(lot[2]),pivot)
		packet.hot += int(irradiated)
		if not proxy:
			packet.model_yaw = -lot[5]
			packet.model_size = lot[2]
			continue
		if works:
			Front.utility(self,packet,pivot,lot[9],address)
		elif arcade:
			Front.arcade(self,packet,pivot,lot[2],lot[9],district)
		else:
			shell(packet,packet,pivot,lot[2],lot[3],destroyed)
		if not destroyed and Plan.CROWNS.has(lot[0]):
			spire(packet,pivot,lot[2],lot[0].x)


func solid(packet: Packet, at: Vector3, size: Vector3) -> void:
	packet.poses.append(Transform3D(bearing,pivot+bearing*(at-pivot)))
	packet.sizes.append(size)


func box(batch: Packet, p: Vector3, size: Vector3, color: Color, angle := 0.) -> void:
	if irradiated and color.a>.2:
		color.a = .83 if color.a>.95 else .35
	var rotation := bearing*Basis(Vector3.BACK,angle)
	batch.add(Transform3D(rotation*Basis.from_scale(size),pivot+bearing*(p-pivot)),color)


func shell(body: Packet, batch: Packet, p: Vector3, size: Vector3, seed_value: int, ruin: bool) -> void:
	var wall: Color = palette[seed_value%palette.size()]
	var roof := Color(.21,.17,.13,.65)
	preload("res://beta/facades.gd").detail(self,batch,p,size,seed_value,ruin,wall,roof)
	var height := size.y
	if not ruin:
		var mass := size+Vector3.UP*7
		var centre := p+Vector3.UP*(height-7)*.5
		box(batch,centre,mass,wall)
		solid(body,centre,mass)
		box(batch,p+Vector3.UP*height,Vector3(size.x+.35,.6,size.z+.35),roof)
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


func skyline(batch: Packet, p: Vector3, size: Vector3, seed_value: int, roof: Color, stone: Color) -> void:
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


func spire(batch: Packet, p: Vector3, size: Vector3, lon: int) -> void:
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
