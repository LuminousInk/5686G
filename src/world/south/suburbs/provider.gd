extends RefCounted

# Install once after corridor setup with the integration owner's reviewed
# ready() and read(ls_tag) callbacks. Missing source leaves the region alone.
# read returns ls_tag, provider_id, condition, source_sha256, source_nodes,
# resolved_path and fitted [ArrayMesh, Transform3D] parts. Materials stay
# on the original surfaces. Only the two selected structures are requested.
const Blocks = preload("res://world/south/suburbs/blocks.gd")
const Houses = preload("res://world/south/suburbs/houses.gd")
const ROOT := "SouthResidential"
const BOUND := &"south_residential_bound"


static func install(world,ready := Callable(),read := Callable()) -> bool:
	var stream = world.sectors
	if stream.has_meta(BOUND):
		return stream.get_meta(BOUND)==true
	var stock := Houses.qualify(world.resolver.references,ready,read)
	if stock.is_empty():
		return false
	var plans := {}
	for id: String in Blocks.LOTS:
		var plots := Blocks.survey(world.relief,id)
		if not stream.catalog.has(id) or plots.size()!=Blocks.LOTS[id].size():
			return false
		plans[id] = plots
	# Subscribe only after the full palette and all terrain fits passed.
	# A warm install may encounter sectors already loaded during startup.
	stream.sector_started.connect(visit.bind(stream,plans,stock))
	stream.set_meta(BOUND,true)
	for id: String in plans:
		if stream.loaded.has(id):
			visit(id,[],stream,plans,stock)
	return true


static func visit(id: String,_entries: Array,stream,plans: Dictionary,stock: Dictionary) -> void:
	if not plans.has(id) or not stream.loaded.has(id):
		return
	var sector: Node3D = stream.loaded[id]
	if sector.has_node(ROOT):
		return
	# The sector owns every node, including collision. Its removal handles
	# ordinary departures, fast travel, cancellation and save replacement.
	var group := Marker3D.new()
	group.name = ROOT
	var poses := {}
	for plot: Dictionary in plans[id]:
		if not poses.has(plot.tag):
			poses[plot.tag] = []
		poses[plot.tag].append(sector.global_transform.affine_inverse()*plot.pose)
	for tag: String in poses:
		group.add_child(build(tag,stock[tag],poses[tag]))
	sector.add_child(group)


static func build(tag: String,home: Dictionary,poses: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = tag
	body.set_meta("ls_tag",tag)
	body.set_meta("provider_id",Houses.REFERENCES[tag])
	body.set_meta("resolved_path",home.path)
	body.set_meta("source_sha256",home.sha256)
	body.set_meta("source_nodes",home.nodes)
	body.set_meta("condition",home.condition)
	body.set_meta("upper_cover",home.cover)
	body.set_meta("placements",poses)
	# A single triangle shape is shared across this variant's addresses.
	# It has the same baked part transforms as the visible geometry.
	for pose: Transform3D in poses:
		var hit := CollisionShape3D.new()
		hit.shape = home.shape
		hit.transform = pose
		body.add_child(hit)
	# Batch repeated architecture parts as well as repeated houses.
	for mesh: ArrayMesh in home.parts:
		var parts: Array = home.parts[mesh]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = mesh
		instances.instance_count = poses.size()*parts.size()
		var i := 0
		for pose: Transform3D in poses:
			for local: Transform3D in parts:
				instances.set_instance_transform(i,pose*local)
				i += 1
		var view := MultiMeshInstance3D.new()
		view.multimesh = instances
		view.visibility_range_end = 280.
		view.visibility_range_end_margin = 28.
		body.add_child(view)
	return body
