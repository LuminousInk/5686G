extends RefCounted

# The Capitol sector owns the entire district. Everything is released with it.
const Stock = preload("res://world/south/austin_stock.gd")
const Crossing = preload("res://world/south/crossing_stock.gd")
const Grade = preload("res://world/south/congress_grade.gd")
const StateHouse := "res://texas_ruins/texas-state-capitol-1k/model.glb"
const WATER = preload("res://world/landmarks.gd")
const PLAN = preload("res://world/south/congress_blocks.gd")
var district: Marker3D
var profile
var batches := {}


static func seat(item: Dictionary, body: StaticBody3D, visual: Node3D, steps: Variant) -> bool:
	# One measured building spans the ten legacy addresses. Keep the original
	# addresses for discovery and saves, with one visible and physical shell.
	var kind: String = item.asset_tag.get_slice(".",1)
	if not kind in ["capitol_dome","capitol_wing","capitol_column"] or not Stock.ready():
		return false
	var mesh := Stock.acquire("legislature")
	if not mesh:
		return false
	body.set_meta("assembly_owner","capitol_dome_00")
	body.set_meta("source_uid",Stock.uid("legislature"))
	body.set_meta("resolved_path",StateHouse)
	body.set_meta("placeholder_pending",false)
	if kind!="capitol_dome":
		var anchor := Marker3D.new()
		anchor.name = "CapitolAddress"
		visual.add_child(anchor)
		return true
	var home := MeshInstance3D.new()
	home.mesh = mesh
	home.name = "TexasStateCapitol"
	home.transform = Stock.pose("legislature",Vector3(0,-.05,1.25),.372,0.)
	home.visibility_range_end = 1200.
	home.layers |= Visuals.BOUNCED
	visual.add_child(home)
	var hit := CollisionShape3D.new()
	hit.shape = Stock.shape("legislature")
	hit.transform = home.transform
	body.add_child(hit)
	# Preserve the existing plaza lights, trees and benches.
	var park := preload("res://world/civic.gd").new()
	preload("res://world/cities/frontage.gd").new().detail(park,kind)
	park.publish(visual,kind,Vector3.ONE,steps)
	return true


func schedule(root: Node3D, relief, steps: Array) -> void:
	profile = relief
	district = Marker3D.new()
	district.name = "Congress"
	district.set_meta("stream_builder",self)
	root.add_child(district)
	district.global_position = Vector3.ZERO
	for block: String in PLAN.LOTS:
		steps.append(stage.bind(block))
	if profile.crossing:
		steps.append(waterfront)
		steps.append(checkpoint)
	steps.append(preload("res://world/south/congress_traffic.gd").install.bind(district,grade))
	steps.append(finish)
	steps.append(district.remove_meta.bind("stream_builder"))


func grade(x: float,z: float) -> float:
	return profile.grade(x+profile.depot.x,z+profile.depot.z)


func stage(block: String) -> void:
	for row: Array in PLAN.LOTS[block]:
		var key: String = row[0]
		var x: float = row[1]
		var z: float = row[2]
		var yaw: float = row[3]
		var scale: float = row[4]
		var h := grade(x,z)
		# Seat the low edge. The broad foundations are on the level street
		# benches. Loose material and wrecks follow the local grade instead.
		var dims := Stock.size(key)*scale
		var sloped := row.size()>5
		if not sloped:
			for i: float in [-.47,.47]:
				for j: float in [-.47,.47]:
					var delta := Vector2(dims.x*i,dims.z*j).rotated(-deg_to_rad(yaw))
					h = minf(h,grade(x+delta.x,z+delta.y))
		var pose := Stock.pose(key,Vector3(x,h-.035,z),scale,yaw)
		if sloped:
			var up := Vector3(grade(x-1,z)-grade(x+1,z),2.,grade(x,z-1)-grade(x,z+1)).normalized()
			pose.basis = Basis(Quaternion(Vector3.UP,up))*pose.basis
		if not batches.has(key):
			batches[key] = []
		batches[key].append([pose,block])


func finish() -> void:
	for key: String in batches:
		var mesh := Stock.acquire(key)
		if not mesh:
			push_error("Missing source "+key)
			continue
		var body := StaticBody3D.new()
		body.name = key
		body.set_meta("source_uid",Stock.uid(key))
		body.set_meta("placements",batches[key])
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = batches[key].size()
		var shape := Stock.shape(key)
		for i in multi.instance_count:
			var pose: Transform3D = batches[key][i][0]
			multi.set_instance_transform(i,pose)
			var hit := CollisionShape3D.new()
			hit.shape = shape
			hit.transform = pose
			body.add_child(hit)
		var view := MultiMeshInstance3D.new()
		view.multimesh = multi
		view.layers |= Visuals.BOUNCED
		view.visibility_range_end = 790. if Stock.size(key).y>5. else 286.
		view.visibility_range_end_margin = 27.
		body.add_child(view)
		district.add_child(body)


func waterfront() -> void:
	WATER.pools(district,Grade.RIVER,[Vector2(-38,49)],channel)
	var pieces := ["end_north","span","span","end_south"]
	for index in pieces.size():
		var at := Vector3(Grade.RIVER.x,Grade.LANDING+.015,Grade.RIVER.z+(index-1.5)*Crossing.STEP)
		Crossing.place(district,pieces[index],at)


static func channel(x: float, center: Vector3) -> float:
	return center.z-2.8*sin((x-center.x)*.063)


func checkpoint() -> void:
	for row: Array in PLAN.CONTROL:
		var at := Vector3(row[1],grade(row[1],row[2])-.025,row[2])
		Crossing.place(district,row[0],at,row[3])
