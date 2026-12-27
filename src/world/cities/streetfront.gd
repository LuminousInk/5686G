extends RefCounted

# Detail the fallback tile rather than create scores of new draw calls.
# All doors face the street. The upper mass shades an open pedestrian arcade.
const RUST := Color(.36,.14,.075,.64)
const COPPER := Color(.082,.21,.19,.64)
const SOFFIT := Color(.37,.32,.23,.64)
const IRON := Color(.093,.087,.074,.64)
const SHADE := Color(.041,.036,.034,.64)
const UTILITY := "LS-CD0FBC175E"


# Called only on the main thread. A worker receives a deep copy of this
# plain specification, never the resolver or a cached PackedScene.
static func bind(resolver: RefCounted) -> Dictionary:
	if not resolver.references.has(UTILITY):
		return {}
	var ref: Dictionary = resolver.references[UTILITY]
	var dims: Array = ref.size
	var size := Vector3(dims[0],dims[1],dims[2])
	var brick: Dictionary = resolver.spec("landmark.city_shell",size,Color("985d40"),"Brick utility house")
	brick.ls_tag = UTILITY
	brick.provider_id = ref.provider_id
	brick.source_url = ref.source_url
	brick.mesh_path = "res://assets/archive/"+UTILITY+".glb"
	brick.resolved = resolver.lookup(brick)
	return brick


static func utility(kit: RefCounted, batch: RefCounted, p: Vector3, face: int, address: String) -> void:
	var item: Dictionary = kit.utility.duplicate()
	var dims: Array = item.fallback_greybox.size
	var size := Vector3(dims[0],dims[1],dims[2])
	item.instance_id = address
	item.id = address
	var front: Basis = kit.bearing*Basis(Vector3.UP,PI if face<0 else 0.)
	batch.parcels[address] = Transform3D(front*Basis.from_scale(size),p)
	item.pose = Transform3D(front,p)
	batch.sources[address] = item
	if not item.resolved.is_empty():
		item.collision = "none"
		batch.utility_model = true
		kit.solid(batch,p+Vector3.UP*size.y*.5,size)
		return
	# The reference envelope starts at grade. A separate buried plinth meets
	# irregular ground. Roll-up door, brick buttresses and rooftop exhaust.
	var shell := p+Vector3.UP*size.y*.5
	kit.box(batch,shell,size,Color("98462e"))
	kit.box(batch,p-Vector3.UP*3,size*Vector3(1,0,1)+Vector3.UP*6,IRON)
	kit.solid(batch,shell-Vector3.UP*3,size+Vector3.UP*6)
	var gate := p+Vector3(0,1.55,face*(size.z*.5+.06))
	kit.box(batch,gate,Vector3(4.4,3.1,.18),SHADE)
	for side in [-1,1]:
		kit.box(batch,gate+Vector3(side*3,.24,0),Vector3(.61,4.4,.48),SOFFIT)
	for i in 4:
		kit.box(batch,gate+Vector3(0,1.36-.42*i,face*.12),Vector3(4.18,.39,.11),COPPER)
	kit.box(batch,p+Vector3.UP*size.y,Vector3(size.x+.35,.32,size.z+.35),IRON)
	kit.box(batch,p+Vector3(-2,4.75,-2),Vector3(1.4,2,1.4),RUST)
	kit.box(batch,p+Vector3(-2,5.75,-2),Vector3(1.8,.19,1.8),SOFFIT)


static func arcade(kit: RefCounted, batch: RefCounted, p: Vector3, size: Vector3, face: int, district: String) -> void:
	var wall := Color("ba9167") if district=="market" else Color("a06141")
	var trim := COPPER if district=="market" else RUST
	var depth := 3.2
	var clear := 4.2
	# The arcade recess is taken out of the building's original footprint.
	var low := p+Vector3(0,(clear-7.)*.5,-face*depth*.5)
	var store := Vector3(size.x,clear+7.,size.z-depth)
	kit.box(batch,low,store,wall.darkened(.27))
	kit.solid(batch,low,store)
	var high := p+Vector3.UP*(size.y+clear)*.5
	var upper := Vector3(size.x,size.y-clear,size.z)
	kit.box(batch,high,upper,wall)
	kit.solid(batch,high,upper)
	var edge := p+Vector3(0,0,face*(size.z*.5-.35))
	for i in [-1,0,1]:
		var post := edge+Vector3(i*(size.x*.5-.4),-1.45,0)
		var pier := Vector3(.65,11.3,.66)
		kit.box(batch,post,pier,SOFFIT)
		kit.solid(batch,post,pier)
		kit.box(batch,post+Vector3.UP*5.26,Vector3(1.14,.54,.79),trim)
	kit.box(batch,edge+Vector3.UP*clear,Vector3(size.x+.3,.54,1.35),trim)
	for side in [-1,1]:
		var door := edge+Vector3(side*size.x*.25,1.52,-face*(depth-.43))
		kit.box(batch,door,Vector3(size.x*.38,3.14,.22),SHADE)
		kit.box(batch,door+Vector3(0,1.39,face*.19),Vector3(size.x*.39,.33,.48),trim)
	var top := p+Vector3.UP*size.y
	kit.box(batch,top,Vector3(size.x+.47,.55,size.z+.47),SOFFIT)
	kit.box(batch,top+Vector3(0,.76,face*(size.z*.5-.44)),Vector3(size.x*.71,1.14,.8),trim)
