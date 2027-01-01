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
# Only the two fitted architectural exports. The ruined shell has the
# reviewed muted single-colour finish. The cabin retains original maps.
const PATHS := {
	Blocks.EMPTY:"res://archive/suburbs/ruined_shell.glb",
	Blocks.CABIN:"res://archive/suburbs/standing_cabin.glb"
}
const DIGESTS := {
	Blocks.EMPTY:"190e921cf499f797738c45b14cebbd3a5805095ef4d328ee642723eef0f3c753",
	Blocks.CABIN:"2a37ee6a5e303ec46c674dca2bd6a13edaf2154d269b6627a19a3a70dfd0e714"
}
# Native bounds, triangle count, original fitted mesh nodes and materials.
# Empty Ruined House is a low shell. The cabin is Old House/Model (56),
# structural children 15–26, with the adjacent RV and furniture excluded.
const FITS := {
	Blocks.EMPTY:[Vector3(7.282,2.338,10.),9168,764,1],
	Blocks.CABIN:[Vector3(7.311,4.5,9.039),7632,12,12]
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
	if record.get("condition")!=condition or not record.get("source_nodes") is Array:
		return false
	if record.get("source_sha256")!=DIGESTS[tag] or record.get("resolved_path")!=PATHS[tag]:
		return false
	if not record.get("parts") is Array or record.parts.is_empty() or record.source_nodes.size()!=FITS[tag][2]:
		return false
	var seen := {}
	for path in record.source_nodes:
		if not path is String or path.is_empty() or seen.has(path):
			return false
		seen[path] = true
	return true


# Centimetre-scale source components can have a perfectly valid determinant
# below 1e-5. Check linear independence separately from the mesh dimensions.
static func usable(pose: Transform3D) -> bool:
	if not pose.is_finite():
		return false
	var b := pose.basis
	var unit := Basis(b.x.normalized(),b.y.normalized(),b.z.normalized())
	return unit.is_finite() and not is_zero_approx(unit.determinant())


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


# A one-material ruin has hundreds of source parts. Collapse its render
# data once per stock, preserving the fitted triangle order used by Jolt.
# Decline mirrored, skewed or incompatible inputs rather than change normals.
static func join_shell(parts: Array,faces: PackedVector3Array) -> ArrayMesh:
	var first: ArrayMesh = parts[0][0]
	var format := first.surface_get_format(0)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pair in parts:
		var mesh: ArrayMesh = pair[0]
		var pose: Transform3D = pair[1]
		if mesh.get_surface_count()!=1 or mesh.surface_get_format(0)!=format:
			return null
		if not mesh.surface_get_material(0)==first.surface_get_material(0) or pose.basis.determinant()<=0.:
			return null
		var b := pose.basis
		if not b.orthonormalized().scaled(Vector3.ONE*b.x.length()).is_equal_approx(b):
			return null
		tool.append_from(mesh,0,pose)
	var joined := tool.commit()
	if not joined or joined.get_surface_count()!=1:
		return null
	var baked := joined.get_faces()
	if baked.size()!=faces.size():
		return null
	for i in faces.size():
		if baked[i].distance_squared_to(faces[i])>1.e-8:
			return null
	joined.surface_set_material(0,first.surface_get_material(0))
	return joined


static func prepare(tag: String,record: Variant) -> Dictionary:
	if not selected(tag,record):
		return {}
	var faces := PackedVector3Array()
	var batches := {}
	var materials := {}
	for pair in record.parts:
		if not pair is Array or pair.size()!=2 or not pair[0] is ArrayMesh or not pair[1] is Transform3D:
			return {}
		var mesh: ArrayMesh = pair[0]
		var pose: Transform3D = pair[1]
		if not usable(pose) or mesh.get_surface_count()==0:
			return {}
		for surface in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES or not mesh.surface_get_material(surface):
				return {}
			materials[mesh.surface_get_material(surface)] = true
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
	if faces.size()!=3*FITS[tag][1] or materials.size()!=FITS[tag][3] or not box.size.is_finite():
		return {}
	if (box.size-expected).length()>.05:
		return {}
	var cover := upper_cover(faces,box)
	if cover<0.:
		return {}
	if tag==Blocks.EMPTY and record.parts.size()>1:
		var shell := join_shell(record.parts,faces)
		if not shell:
			return {}
		batches.clear()
		batches[shell] = [Transform3D.IDENTITY]
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return {"parts":batches,"shape":shape,"bounds":box,"nodes":record.source_nodes.duplicate(),
		"condition":record.condition,"path":record.resolved_path,"sha256":record.source_sha256.to_lower(),"cover":cover}


static func qualify(references: Dictionary,ready: Callable,read: Callable) -> Dictionary:
	if not matches_catalog(references) or not ready.is_valid() or not read.is_valid() or ready.call()!=true:
		return {}
	var stock := {}
	for tag: String in REFERENCES:
		var home := prepare(tag,read.call(tag))
		if home.is_empty():
			return {}
		stock[tag] = home
	if stock[Blocks.EMPTY].cover>=stock[Blocks.CABIN].cover:
		return {}
	return stock
