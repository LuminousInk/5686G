extends RefCounted

const City = preload("res://world/south/austin_stock.gd")
const Depot = preload("res://world/south/antone/v2/depot.gd")
const Footways = preload("res://world/south/antone/v2/pavements.gd")
const Freeways = preload("res://world/south/antone/freeways.gd")
const BLOCKS := [
	preload("res://world/south/antone/v2/flores.gd").ROWS,
	preload("res://world/south/antone/v2/lavaca.gd").ROWS,
	preload("res://world/south/antone/v2/water_street.gd").ROWS,
	preload("res://world/south/antone/backsteps.gd").ROWS,
	preload("res://world/south/antone/leona.gd").ROWS,
	preload("res://world/south/antone/v2/ward.gd").ROWS,
	preload("res://world/south/antone/v2/shops.gd").ROWS,
	preload("res://world/south/antone/riverfront.gd").ROWS,
	preload("res://world/south/antone/v2/stations.gd").ROWS,
	preload("res://world/south/antone/breaks.gd").ROWS,
	preload("res://world/south/antone/v2/skyline.gd").ROWS,
	preload("res://world/south/antone/blocks.gd").ROWS,
	preload("res://world/south/antone/v2/stockyards.gd").ROWS,
	preload("res://world/south/antone/v2/rose.gd").ROWS
]

const Surfaces = preload("res://world/south/antone/surfaces.gd")
var strips: Surfaces
var failed := false
var area: Marker3D
var depot: Depot
var relief
var lattice := {}
var batches := {}
var counters := preload("res://world/south/antone/v2/counters.gd").new()


# This part runs with the district reader. Use an independent terrain
# lattice and only detached data. Node creation waits for the main thread.
func layout(profile,sources: Depot) -> void:
	relief = profile
	depot = sources
	Freeways.new().install(self)
	preload("res://world/south/antone/v2/streets.gd").build(self)
	Footways.build(self)
	preload("res://world/south/antone/v2/rose.gd").plant(self)
	for districts in BLOCKS:
		for block: String in districts:
			for row in districts[block]:
				street(block,row)


func schedule(root: Node3D,steps: Array) -> void:
	area = Marker3D.new()
	area.name = "SanAntonio"
	area.set_meta("stream_builder",self)
	root.add_child(area)
	area.global_position = Vector3.ZERO
	steps.append(depot.upload)
	if DisplayServer.get_name()!="headless":
		preload("res://world/south/antone/v2/weather.gd").fallout(area,relief)
	# Fetch a source page once per publishing step. Nearby instances share
	# its shape and material but each tile keeps its own culling bounds.
	var runs := {}
	for batch: String in batches:
		var key: String = batches[batch].model
		if not runs.has(key):
			runs[key] = []
		runs[key].append(batch)
	for key: String in runs:
		if depot.models.has(key):
			for page in depot.models[key].pages:
				steps.append(stream_page.bind(runs[key],page.key))
		else:
			steps.append(stream_page.bind(runs[key],key))
	counters.schedule(self,steps)
	preload("res://world/south/antone/v2/neighbours.gd").schedule(self,steps)
	steps.append(area.remove_meta.bind("stream_builder"))


func grade(x: float,z: float) -> float:
	return relief.grade(x+relief.depot.x,z+relief.depot.z,lattice)


func street(block: String,row: Array) -> void:
	var key: String = row[0]
	var x: float = row[1]
	var z: float = row[2]
	var yaw: float = row[3]
	var scale: float = row[4] if row.size()>4 else 1.
	var shift: float = row[5] if row.size()>5 else -.025
	var basis := Basis(Vector3.UP,deg_to_rad(yaw)).scaled(Vector3.ONE*scale)
	var at := Vector3(x,grade(x,z)+shift,z)
	if not depot.models.has(key):
		place(block,key,City.pose(key,at,scale,yaw))
		return
	if row.size()>6:
		basis = basis*Basis(Vector3.BACK,deg_to_rad(float(row[6])))
	if row.size()>7:
		basis = basis*Basis(Vector3.RIGHT,deg_to_rad(float(row[7])))
	place(block,key,Transform3D(basis,at))


func place(block: String,key: String,pose: Transform3D) -> void:
	var center := Vector2(pose.origin.x,pose.origin.z)
	# Group skyline silhouettes across a wider area. Ground details
	# get smaller batches so a distant ashtray never keeps a block in view.
	var cell := 128.
	if key in PAVING or key in Footways.SHOULDER:
		cell = 256.
	elif key.begins_with("tower_") or key.begins_with("municipal_") or key in ["wedge","pier","double"]:
		cell = 216.
	var tile := Vector2i((center/cell).floor())
	var batch := "%s_%d_%d"%[key,tile.x,tile.y]
	if not batches.has(batch):
		batches[batch] = {"model":key,"items":[]}
	batches[batch].items.append([pose,block])


func stream_page(tiles: Array,page: String) -> void:
	var key: String = batches[tiles[0]].model
	var private_mesh := depot.models.has(key)
	var mesh: Mesh = depot.acquire(page) if private_mesh else City.acquire(key)
	if not mesh:
		push_error("Missing San Antonio model "+key)
		failed = true
		return
	strips = Surfaces.new()
	if private_mesh:
		strips.triangles = depot.collision[page]
		depot.collision.erase(page)
	else:
		strips.triangles = mesh.get_faces()
	var first := strips.take()
	for batch in tiles:
		publish(batch,page,mesh,first)
	if strips.cursor==strips.triangles.size():
		finish_page()


func finish_page() -> void:
	if strips.advance():
		strips = null


func publish(batch: String,page: String,mesh: Mesh,shape: Shape3D) -> void:
	var key: String = batches[batch].model
	var private_mesh := depot.models.has(key)
	var group: Array = batches[batch].items
	var body := StaticBody3D.new()
	body.name = batch+page.trim_prefix(key)
	body.set_meta("module",key)
	body.set_meta("source_uid",depot.models[key].source if private_mesh else City.uid(key))
	body.set_meta("source_node",depot.models[key].node if private_mesh else -1)
	# One manifest row per source placement, independent of render pages.
	if key==page:
		body.set_meta("placements",group)
	elif private_mesh:
		body.set_meta("part_of",batch)
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = group.size()
	var far := 0.
	var largest := 0.
	for i in group.size():
		var pose: Transform3D = group[i][0]
		instances.set_instance_transform(i,pose)
		if key=="walkup" and page==key:
			preload("res://world/south/antone/v2/landing.gd").new().place(area,pose)
		var hit := CollisionShape3D.new()
		hit.shape = shape
		hit.transform = pose
		body.add_child(hit)
		var extent := mesh.get_aabb().size.length()*pose.basis.x.length()
		largest = maxf(largest,extent)
		far = maxf(far,distance_limit(key,extent))
	var view := MultiMeshInstance3D.new()
	view.multimesh = instances
	view.lod_bias = .32 if key in ["crossroads","blackout","filling_station"] else .43
	if largest<.54 or key in PAVING or key in Footways.SHOULDER:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.layers |= Visuals.BOUNCED
	view.visibility_range_end = far
	view.visibility_range_end_margin = minf(far*.1,36.)
	body.add_child(view)
	strips.attach(body,area)

# These meshes sit at grade. The roadway texture continues beyond the last
# visible curb. Never cull the bridge silhouettes at the kerb distance.
const PAVING := ["asphalt","cracked","stub","four_way","cut","alley","bay","loading","stop_left",
	"stop_right","parking","paving","apron","litter","papers","spade"]


func distance_limit(key: String,size: float) -> float:
	if key in PAVING or key in Footways.SHOULDER:
		return 570. if size>7. else 123.
	if key in ["crossroads","blackout","filling_station"]:
		return 580.
	if key in ["double","pier","shear","west_end","east_end","bend","turn","fall","fork"]:
		return 875.
	if size<12.:
		return 40.+size*24.
	return clampf(size*25.,540.,865.)
