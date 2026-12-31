extends RefCounted

# Only a reviewed provider can supply these architecture selections.
# Never instantiate a raw GLB. Some of the originals also contain characters,
# a trap, furniture or vehicles that are not part of the selected building.
const Blocks = preload("res://world/south/suburbs/blocks.gd")
const REFERENCES := {
	Blocks.EMPTY:"roblox:328900553",
	Blocks.CABIN:"roblox:103871163110674"
}
const ENVELOPE := Vector3(8.,4.5,10.)
const MAX_SIZE := ENVELOPE*1.1
# Dimensions and triangle counts of the selected original structures only.
# Empty Ruined House is a low shell. The cabin is Old House/Model (56),
# structural children 15–26, with the adjacent RV and furniture excluded.
const FITS := {
	Blocks.EMPTY:[Vector3(7.28,2.34,10.),9168],
	Blocks.CABIN:[Vector3(7.311,4.5,9.038),7632]
}


static func matches_catalog(references: Dictionary) -> bool:
	for tag: String in REFERENCES:
		var row = references.get(tag)
		if not row is Dictionary or row.get("kind")!="building" or row.get("provider_id")!=REFERENCES[tag]:
			return false
		if row.get("size")!=[ENVELOPE.x,ENVELOPE.y,ENVELOPE.z]:
			return false
	return true


# The integration owner verifies the private source/fit receipt before
# providing parts. Each part is [imported mesh, fitted local transform].
# Its original architectural nodes, source hash and reviewed condition must
# travel with it. The fit is bottom-centred, +Z towards the carriageway.
static func selected(tag: String,record: Variant) -> bool:
	if not record is Dictionary or not REFERENCES.has(tag):
		return false
	if record.get("ls_tag")!=tag or record.get("provider_id")!=REFERENCES[tag]:
		return false
	var condition := "ruined" if tag==Blocks.EMPTY else "partial"
	if record.get("condition")!=condition or not record.get("source_nodes") is Array or record.source_nodes.is_empty():
		return false
	var digest = record.get("source_sha256")
	if not digest is String or digest.length()!=64 or not digest.is_valid_hex_number(false) or digest[0] in ["+","-"]:
		return false
	var path = record.get("resolved_path")
	if not path is String or path.is_empty() or not record.get("parts") is Array or record.parts.is_empty():
		return false
	return true


# Fraction of the measured footprint with a surface in the top quarter.
# This includes surviving beams as well as shingles. It is an independent
# check on two reviewed models, not a classifier for arbitrary buildings.
static func upper_cover(faces: PackedVector3Array,box: AABB) -> float:
	var triangles := TriangleMesh.new()
	if not triangles.create_from_faces(faces):
		return -1.
	var hits := 0
	for x in 32:
		for z in 40:
			var start := box.position+box.size*Vector3((x+.5)/32.,1.,(z+.5)/40.)
			if not triangles.intersect_segment(start+Vector3.UP*.05,start-Vector3.UP*box.size.y*.25).is_empty():
				hits += 1
	return hits/1280.


static func prepare(tag: String,record: Variant) -> Dictionary:
	if not selected(tag,record):
		return {}
	var faces := PackedVector3Array()
	var batches := {}
	for pair in record.parts:
		if not pair is Array or pair.size()!=2 or not pair[0] is ArrayMesh or not pair[1] is Transform3D:
			return {}
		var mesh: ArrayMesh = pair[0]
		var pose: Transform3D = pair[1]
		if not pose.is_finite() or is_zero_approx(pose.basis.determinant()) or mesh.get_surface_count()==0:
			return {}
		for surface in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES or not mesh.surface_get_material(surface):
				return {}
		var points := mesh.get_faces()
		if points.is_empty() or points.size()%3!=0:
			return {}
		faces.append_array(pose*points)
		if not batches.has(mesh):
			batches[mesh] = []
		batches[mesh].append(pose)
	# Check the fitted triangles themselves. A smaller surviving roof or
	# collapsed wall can reduce the height below the nominal intake size.
	var box := AABB(faces[0],Vector3.ZERO)
	for p: Vector3 in faces:
		if not p.is_finite():
			return {}
		box = box.expand(p)
	var centre := box.get_center()
	if absf(centre.x)>.02 or absf(centre.z)>.02 or absf(box.position.y)>.02:
		return {}
	if box.size.x>MAX_SIZE.x or box.size.z>MAX_SIZE.z or box.size.y>MAX_SIZE.y or not box.has_volume():
		return {}
	var expected: Vector3 = FITS[tag][0]
	if faces.size()!=3*FITS[tag][1] or not box.size.is_finite():
		return {}
	if (box.size-expected).length()>.05:
		return {}
	var cover := upper_cover(faces,box)
	if cover<0.:
		return {}
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return {"parts":batches,"shape":shape,"bounds":box,"nodes":record.source_nodes.duplicate(),
		"condition":record.condition,"path":record.resolved_path,"sha256":record.source_sha256.to_lower(),"cover":cover}


static func qualify(references: Dictionary,ready: Callable,read: Callable) -> Dictionary:
	if not matches_catalog(references) or not ready.is_valid() or not read.is_valid() or ready.call()!=true:
		return {}
	var stock := {}
	var hashes := {}
	for tag: String in REFERENCES:
		var home := prepare(tag,read.call(tag))
		if home.is_empty() or hashes.has(home.sha256):
			return {}
		hashes[home.sha256] = true
		stock[tag] = home
	if stock[Blocks.EMPTY].cover>=stock[Blocks.CABIN].cover:
		return {}
	return stock
