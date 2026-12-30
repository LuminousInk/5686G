class_name YardWilds
extends RefCounted

# What two hundred years left lying about: fallen rock under the mesas, creosote and dead wood on the flats,
# and heaps of what people threw over the fence. Drawn in cells, so only what is near and in view costs anything.
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const OwnerYard = preload("res://private_preview/owner_derived_yard.gd")
const CELL := 24.0
const HEAPS := [[-52,-22],[-60,2],[-56,33],[-46,43],[-24,38],[-20,46],[15,40],[27,38],[38,37],[47,42],[60,14],[62,-6],[52,-24],[41,-34],[31,-38],
	[-44,-38],[-30,-44],[12,-42],[-9,-43],[-36,29],[33,24.3],[43,24],[22,23.5],[-30,20.8],[31,8.6],[-28,-15.5],[45,13.4],[-43.5,-1],[24,-24],[-62,-32]]
# Model, how many of it in the draw, scale, whether it lies any way up, reach.
const JUNK := [["yard/tyre",5,1.0,false,46],["sets/rusted_wheel_rim",3,1.0,true,30],["loose/can_rusted",4,1.0,true,16],["loose/oil_tin",3,1.0,true,20],
	["loose/bleach_bottle",2,1.0,true,16],["sets/trashbag",3,1.0,false,34],["sets/wooden_crate",2,1.0,true,42],["sets/metal_jerrycan",2,1.0,true,26],
	["sheet",7,1.0,false,80],["yard/barrel",2,1.0,true,55]]
var root: Node3D
var solids: StaticBody3D
var levels := {}
var dice := RandomNumberGenerator.new()
var blocked: Callable
var land: Callable


static func ready() -> bool:
	for id in ["namaqualand_boulder_03","namaqualand_boulder_05","shrub_02","dry_branches_medium_01"]:
		if not Landscape.has_scene("res://archive/canyon/%s.gltf" % id):
			return false
	return true


func build(parent: Node3D, game, taken: Callable) -> void:
	root = parent
	# Raiders run in from a hundred metres out along the line of each gate.
	blocked = func(at: Vector2) -> bool: return absf(at.y)<4.5 or at.y>0 and absf(at.x)<5.5 or taken.call(at)
	dice.seed = 1836
	var relief = game.corridor.relief
	land = func(x: float, z: float) -> float: return relief.ground(x+relief.depot.x,z+relief.depot.z)
	solids = StaticBody3D.new()
	solids.name = "Wilds"
	root.add_child(solids)
	# The graded berms are a two metre lattice, so its corners are the height of the land.
	for p in game.get_parent().get_node("Bluffs/Mesh").mesh.get_faces():
		levels[Vector2i(roundi(p.x/2),roundi(p.z/2))] = p.y
	rocks()
	growth(game)
	litter(game)


func height(at: Vector2) -> float:
	var u := at/2.0
	var low := Vector2i(u.floor())
	var f := u-Vector2(low)
	var get := func(x: int, y: int) -> float: return levels.get(low+Vector2i(x,y),0.0 if maxf(absf(at.x),absf(at.y))<86 else -.12)
	var graded := lerpf(lerpf(get.call(0,0),get.call(1,0),f.x),lerpf(get.call(0,1),get.call(1,1),f.x),f.y)
	return maxf(graded,land.call(at.x,at.y)+YardMesas.rise(at)) if maxf(absf(at.x),absf(at.y))>40 else graded


# Every mesh in a model with where it sits, so many copies can share one draw.
static func parts(path: String, only := "") -> Array:
	var found := []
	var stock:Node3D
	if OwnerYard.handles(path):
		stock = OwnerYard.make(path)
	elif Landscape.has_scene(path):
		var packed:=Landscape.load_scene(path)
		if packed:
			stock = packed.instantiate() as Node3D
	if stock==null:
		return found
	for mesh: MeshInstance3D in stock.find_children("*","MeshInstance3D",true,false):
		if only!="" and mesh.name!=only:
			continue
		var pose := Transform3D()
		var up: Node = mesh
		while up is Node3D:
			pose = up.transform*pose
			up = up.get_parent()
		if only!="":
			pose.origin = Vector3.ZERO
		found.append([mesh.mesh,pose,mesh.get_active_material(0)])
	stock.free()
	return found


func strew(title: String, pieces: Array, poses: Array, reach: float, tint := Color.WHITE, shade := true) -> void:
	var cells := {}
	for pose: Transform3D in poses:
		var key := Vector2i(floori(pose.origin.x/CELL),floori(pose.origin.z/CELL))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(pose)
	for piece in pieces:
		var paint: Material = piece[2]
		if tint!=Color.WHITE and paint is BaseMaterial3D:
			paint = paint.duplicate()
			paint.albedo_color = tint
			paint.metallic = 0.0
			if title in ["Creosote","DeadWood"]:
				YardPlants.leafy(paint)
		for key: Vector2i in cells:
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = piece[0]
			batch.instance_count = cells[key].size()
			var middle := Vector3((key.x+.5)*CELL,0,(key.y+.5)*CELL)
			for i in batch.instance_count:
				var pose: Transform3D = cells[key][i]
				batch.set_instance_transform(i,Transform3D(pose.basis,pose.origin-middle)*piece[1])
			var view := MultiMeshInstance3D.new()
			view.name = title
			view.multimesh = batch
			view.material_override = paint
			view.position = middle
			view.layers |= Visuals.BOUNCED
			view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			view.visibility_range_end = reach
			view.visibility_range_end_margin = 3
			if not shade:
				view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(view)


func round_block(at: Vector3, size: float) -> void:
	var hit := CollisionShape3D.new()
	hit.shape = SphereShape3D.new()
	hit.shape.radius = size
	hit.position = at
	solids.add_child(hit)


# Blocks that came off the walls. Big ones roll least far, small ones run out onto the flat.
func rocks() -> void:
	var big := []
	var slabs := []
	# Off the shelves, and lying a little way down the hill from them.
	for i in 5200:
		var at := YardMesas.LOW+Vector2(dice.randf()*YardMesas.COLS,dice.randf()*YardMesas.ROWS)*YardMesas.STEP
		var fall := YardMesas.slope(at)
		if fall.length()<.62:
			continue
		at -= fall.normalized()*dice.randf_range(1.5,11.0)
		if blocked.call(at):
			continue
		var size := .35+1.9*pow(dice.randf(),3.0)
		var turn := Basis.from_euler(Vector3(dice.randf_range(-.4,.4),dice.randf()*TAU,dice.randf_range(-.4,.4))).scaled(Vector3.ONE*size*.5)
		(big if dice.randf()<.5 else slabs).append(Transform3D(turn,Vector3(at.x,height(at)-size*.12,at.y)))
		if size>1.1:
			round_block(Vector3(at.x,height(at)+size*.25,at.y),size*.62)
	for i in 760:
		var a := dice.randf()*TAU
		var at := Vector2(cos(a),sin(a))*dice.randf_range(38,104)
		var size := .16+.62*pow(dice.randf(),4.0)
		if blocked.call(at):
			continue
		var turn := Basis.from_euler(Vector3(dice.randf()*TAU,dice.randf()*TAU,0)).scaled(Vector3.ONE*size*.5)
		(big if dice.randf()<.5 else slabs).append(Transform3D(turn,Vector3(at.x,height(at)-size*.08,at.y)))
	var red := Color(.95,1.12,1.25)
	strew("Fallen",parts("res://archive/canyon/namaqualand_boulder_03.gltf"),big,190,red)
	strew("Fallen",parts("res://archive/canyon/namaqualand_boulder_05.gltf"),slabs.map(func(pose): return pose.scaled_local(Vector3.ONE*1.7)),190,red)


func growth(game) -> void:
	var clump := FastNoiseLite.new()
	clump.seed = 77
	clump.frequency = .038
	var kinds := [[],[],[],[]]
	var wood := []
	var cards := []
	for i in 9500:
		var at := Vector2(dice.randf_range(-118,118),dice.randf_range(-108,112))
		var away := at.length()
		if away<20 or clump.get_noise_2dv(at)<dice.randf_range(-.22,.42) or blocked.call(at):
			continue
		if YardMoves.on_plot(game.plots.plan,at,1.8) or (away<46 and dice.randf()<.45):
			continue
		var spot := Vector3(at.x,height(at)-.03,at.y)
		if dice.randf()<.13:
			wood.append(Transform3D(Basis.from_euler(Vector3(0,dice.randf()*TAU,0)).scaled(Vector3.ONE*dice.randf_range(.9,2.1)),spot))
			continue
		var grown := dice.randf_range(.45,1.25)*(1.35 if away>60 else 1.0)
		kinds[dice.randi()%4].append(Transform3D(Basis(Vector3.UP,dice.randf()*TAU).scaled(Vector3(grown,grown*dice.randf_range(.75,1.1),grown)),spot))
		cards.append([spot,grown*1.5,dice.randi()%6,dice.randf()])
	for i in 4:
		strew("Creosote",parts("res://archive/canyon/shrub_02.gltf","shrub_02_"+"abcd"[i]),kinds[i],34,Color(1.15,1.12,.84),false)
	for i in 3:
		strew("DeadWood",parts("res://archive/canyon/dry_branches_medium_01.gltf","dry_branches_medium_01_"+"abc"[i]),wood.filter(func(pose): return absi(int(pose.origin.x*10))%3==i),48,Color(1.3,1.12,.9),false)
	distance(cards)
	# Cedar and live oak on the hills, mesquite down on the flats wherever nobody has needed firewood yet.
	var wood_lots := {}
	for i in 6400:
		var at := YardMesas.LOW+Vector2(dice.randf()*YardMesas.COLS,dice.randf()*YardMesas.ROWS)*YardMesas.STEP
		var up := YardMesas.rise(at)
		if up<1.2 or YardMesas.slope(at).length()>.7 or clump.get_noise_2dv(at*1.2)<dice.randf_range(-.45,.35)-up*.012 or blocked.call(at):
			continue
		var oak := dice.randf()<.3
		wood_lots.get_or_add(Vector2i((at/110).floor()),[]).append([Vector3(at.x,height(at)-.2,at.y),dice.randf_range(4.6,7.6) if oak else dice.randf_range(2.4,5.0),dice.randi()%6,dice.randf()])
	for i in 1500:
		var a := dice.randf()*TAU
		var at := Vector2(cos(a),sin(a))*dice.randf_range(90,185)
		if clump.get_noise_2dv(at*1.3+Vector2(200,0))<dice.randf_range(-.1,.45) or blocked.call(at) or YardMesas.rise(at)>1.2:
			continue
		var kind := 6+dice.randi()%2 if at.length()<100 or dice.randf()<.5 else dice.randi()%6
		wood_lots.get_or_add(Vector2i((at/110).floor()),[]).append([Vector3(at.x,height(at)-.1,at.y),dice.randf_range(3.6,6.6),kind,dice.randf()])
	for id in wood_lots:
		var view := YardFar.stand(wood_lots[id],dice)
		view.name = "Timber"
		root.add_child(view)
	var pears := []
	for i in 2600:
		var at := Vector2(dice.randf_range(-104,104),dice.randf_range(-92,104))
		if at.length()<30 or clump.get_noise_2dv(at*1.7-Vector2(90,0))<dice.randf_range(.02,.62) or blocked.call(at) or YardMoves.on_plot(game.plots.plan,at,2.0):
			continue
		pears.append(Transform3D(Basis(Vector3.UP,dice.randf()*TAU).scaled(Vector3.ONE*dice.randf_range(.7,1.5)),Vector3(at.x,height(at)-.03,at.y)))
	strew("PricklyPear",YardPear.clump(dice),pears,85)


func distance(rows: Array) -> void:
	var cells := {}
	for row in rows:
		var key := Vector2i(floori(row[0].x/CELL),floori(row[0].z/CELL))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(row)
	for key: Vector2i in cells:
		var middle := Vector3((key.x+.5)*CELL,0,(key.y+.5)*CELL)
		var view := YardFar.stand(cells[key].map(func(row): return [row[0]-middle,row[1],row[2],row[3]]),dice)
		view.name = "CreosoteCards"
		view.position = middle
		view.visibility_range_begin = 34
		view.visibility_range_begin_margin = 3
		root.add_child(view)


func litter(game) -> void:
	var lanes := []
	for gate in game.plots.plan.yard.entries:
		lanes.append([Vector2(gate.path[0][0],gate.path[0][1])*1.6,Vector2.ZERO])
	var bag := []
	for i in JUNK.size():
		for n in JUNK[i][1]:
			bag.append(i)
	var poses := JUNK.map(func(_row): return [])
	for heap in HEAPS:
		var middle := Vector2(heap[0],heap[1])
		for n in dice.randi_range(16,28):
			var at := middle+Vector2(dice.randfn(0,2.4),dice.randfn(0,2.4))
			var kind: int = bag[dice.randi()%bag.size()]
			var row: Array = JUNK[kind]
			if blocked.call(at) or YardMoves.on_plot(game.plots.plan,at,1.0) or YardMesas.covers(at) or Rect2(-34,-40,6,34).has_point(at) or lanes.any(func(lane): return Geometry2D.get_closest_point_to_segment(at,lane[0],lane[1]).distance_to(at)<3.6):
				continue
			var turn := Basis(Vector3.UP,dice.randf()*TAU)
			var lift := .0
			if row[0]=="sheet":
				turn *= Basis.from_euler(Vector3(dice.randf_range(-.08,.08),0,dice.randf_range(-.10,.10)))
				lift = .05
			elif row[0]=="yard/tyre":
				# Tyres lie down, all but the odd one.
				if dice.randf()<.88:
					turn *= Basis(Vector3.RIGHT,PI*.5)
					lift = .11
			elif row[3] and dice.randf()<.55:
				turn *= Basis(Vector3.RIGHT,PI*.5)
				lift = {"yard/barrel":.29,"sets/wooden_crate":.24,"sets/metal_jerrycan":.09}.get(row[0],.04)
			poses[kind].append(Transform3D(turn.scaled(Vector3.ONE*row[2]*dice.randf_range(.9,1.1)),Vector3(at.x,height(at)+lift,at.y)))
			if row[0]=="yard/barrel":
				round_block(Vector3(at.x,height(at)+.3,at.y),.34)
	for i in JUNK.size():
		if poses[i]:
			var stock := sheet() if JUNK[i][0]=="sheet" else parts("res://archive/%s.gltf" % JUNK[i][0])
			strew("Junk",stock,poses[i],JUNK[i][4],Color(.78,.55,.40) if JUNK[i][0]=="yard/barrel" else Color.WHITE,JUNK[i][4]>40)


# Roofing the wind took off somebody's shed: corrugated, buckled, and mostly rust by now.
static func sheet() -> Array:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const WIDE := 36
	const LONG := 7
	for j in LONG:
		for i in WIDE:
			var u := float(i)/(WIDE-1)
			var v := float(j)/(LONG-1)
			var bend := .10*pow(v,3.0)*(1+u)+.05*sin(v*7+u*2)+.09*pow(u,4.0)
			tool.set_uv(Vector2(u*.8,v*1.7))
			tool.add_vertex(Vector3((u-.5)*.95,.018*cos(i*PI*.5)+bend,(v-.5)*2.1*(1-.06*sin(u*9))))
	for j in LONG-1:
		for i in WIDE-1:
			var a := j*WIDE+i
			for k in [a,a+1,a+WIDE,a+1,a+WIDE+1,a+WIDE]:
				tool.add_index(k)
	tool.generate_normals()
	tool.generate_tangents()
	var skin := StandardMaterial3D.new()
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.roughness = .85
	skin.albedo_color = Color(.55,.30,.17)
	var art := "res://archive/yardlook/rust_"
	if Landscape.has_texture(art+"diff_1k.jpg"):
		skin.albedo_color = Color(1.1,.92,.80)
		skin.albedo_texture = Landscape.load_texture(art+"diff_1k.jpg")
		skin.normal_enabled = true
		skin.normal_texture = Landscape.load_texture(art+"nor_gl_1k.jpg")
	return [[tool.commit(),Transform3D(),skin]]
