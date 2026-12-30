extends RefCounted

# The gravel, corner stakes, number board and, before clearing, the heap that lies on a plot.
const JUNK := ["wall_c","corrugated_wall","half_wall","crate_box","post","fence","wall_b"]


static func lay(body: StaticBody3D, plot: Dictionary, site: Dictionary, index: int, camp := false) -> void:
	var size := PlotBuild.size_of(plot)
	var bare := {"main":"#3a2c1e","trim":"#e0a13c"}
	var boxes: Array[Node3D] = []
	for x in [-.5,.5]:
		for z in [-.5,.5]:
			boxes.append(PlotBuild.part(body,[1,"box",x*(size.x-.12),0,z*(size.z-.12),.12,.62,.12,0,"wood"],bare))
			boxes.append(PlotBuild.part(body,[1,"box",x*(size.x-.12),.62,z*(size.z-.12),.13,.12,.13,0,"trim"],bare))
	# The board stands at the front left, on the walk side.
	var spot := Vector3(-size.x*.5+.75,0,size.z*.5+.25)
	if plot.size=="wall":
		spot = Vector3(-2.6,0,1.5)
	boxes.append(PlotBuild.part(body,[1,"box",spot.x,0,spot.z,.1,1.35,.1,0,"wood"],bare))
	boxes.append(PlotBuild.part(body,[1,"box",spot.x,1.0,spot.z+.06,.86,.56,.05,0,"main"],bare))
	var words := Label3D.new()
	words.text = {"wall":"WALL","power":"POWER"}.get(plot.size,"PLOT %d" % PlotDesk.number(index))
	words.font = HudArt.font()
	words.font_size = 48
	words.pixel_size = .0042
	words.modulate = Color("e0a13c")
	words.outline_size = 0
	words.position = spot+Vector3(0,1.28,.095)
	body.add_child(words)
	var panel := CollisionShape3D.new()
	panel.shape = BoxShape3D.new()
	panel.shape.size = Vector3(.9,1.6,.2)
	panel.position = spot+Vector3.UP*.8
	body.add_child(panel)
	if plot.size=="wall":
		batch_boxes(body,boxes)
		if not site.building:
			PlotWall.found(body,plot)
		return
	if site.clear:
		deck(body,size)
	elif not camp:
		heap(body,size,index,boxes)
	batch_boxes(body,boxes)


# Laid when the site is cleared. Until then the ground is the yard's own and hand-built pieces may stand on it.
static func deck(body: StaticBody3D, size: Vector3) -> void:
	var bed := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(size.x,.36,size.z)
	bed.mesh = slab
	# High enough to deck over an old siding, low enough to walk onto.
	bed.position.y = -.02
	bed.material_override = gravel()
	bed.layers |= Visuals.BOUNCED
	body.add_child(bed)
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	floor_shape.shape.size = slab.size
	floor_shape.position.y = -.02
	body.add_child(floor_shape)


static func gravel() -> StandardMaterial3D:
	if not PlotBuild.paints.has("gravel"):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://rendering/materials/soil_color.png")
		mat.albedo_color = Color("d9c3a4")
		mat.normal_enabled = true
		mat.normal_texture = load("res://rendering/materials/soil_normal.png")
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE*.34
		mat.roughness = .96
		PlotBuild.paints.gravel = mat
	return PlotBuild.paints.gravel


static func heap(body: Node3D, size: Vector3, index: int, boxes: Array[Node3D]) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 700+index
	var big := size.x>6
	for i in 15 if big else 6:
		var at := Vector3(dice.randf_range(-.36,.36)*size.x,.12+dice.randf()*.18,dice.randf_range(-.34,.3)*size.z)
		var piece := Visuals.mount(body,{"mesh_path":"res://archive/build/%s.gltf" % JUNK[dice.randi()%JUNK.size()]})
		if not piece:
			piece = PlotBuild.part(body,[1,"box",0,0,0,dice.randf_range(.6,1.8),.3,dice.randf_range(.5,1.2),0,"dark"],{"main":"#3a2c1e","trim":"#e0a13c"})
			boxes.append(piece)
		piece.position = at
		# Panels have fallen: nearly flat, propped on whatever lies under them. The stand-in box is made lying down
		# and carries its size in its scale, so it is neither tipped over nor stretched back to a cube.
		var size_now := piece.scale
		piece.rotation = Vector3((0.0 if piece in boxes else -PI/2)+dice.randf_range(-.32,.32),dice.randf()*TAU,dice.randf_range(-.2,.2))
		piece.scale = size_now*dice.randf_range(.65,.95)
	if big:
		var can := Visuals.mount(body,{"mesh_path":YardSet.FREIGHT % ("container_"+["oxide","teal","ochre","bone"][index%4])})
		if can:
			can.position = Vector3(1.2,-.5,-1.6)
			can.rotation = Vector3(.16,.5+index,-.12)

# Only known static, ground-dressing fallback boxes. Preserve author art and every
# collision/label/raising node. Each batch belongs to the same plot lifecycle.
static func batch_boxes(body: Node3D, boxes: Array[Node3D]) -> void:
	var buckets := {}
	for part in boxes:
		var mesh_node := part as MeshInstance3D
		if not mesh_node or not mesh_node.mesh is BoxMesh or mesh_node.mesh.size!=Vector3.ONE:
			continue
		var paint: Material = mesh_node.material_override
		if not buckets.has(paint):
			buckets[paint] = []
		buckets[paint].append(mesh_node)
	for paint: Material in buckets:
		var nodes: Array = buckets[paint]
		if nodes.size()<2:
			continue
		var first: MeshInstance3D = nodes[0]
		var batch := MultiMesh.new()
		batch.mesh = first.mesh
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.instance_count = nodes.size()
		for i in nodes.size():
			batch.set_instance_transform(i,nodes[i].transform)
		var view := MultiMeshInstance3D.new()
		view.name = "GroundBoxes"
		view.multimesh = batch
		view.material_override = paint
		view.layers = first.layers
		view.cast_shadow = first.cast_shadow
		view.gi_mode = first.gi_mode
		body.add_child(view)
		for node: MeshInstance3D in nodes:
			node.free()
