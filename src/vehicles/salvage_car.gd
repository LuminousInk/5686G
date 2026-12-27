extends RefCounted

# The blue salvage car arrives as one textured mesh. Split connected
# surfaces at the four tyre contacts on a local copy, preserving normals,
# tangents, UVs, material and winding. The game's existing wheel nodes still
# own steering, suspension and rotation.
const Stock = preload("res://world/model_stock.gd")
const SLOT := 46
# In source lengths, facing forward along the vehicle's positive Z axis.
const AXLES := [Vector3(-.1742,.0699,-.2574),Vector3(-.1692,.0699,.3233),
	Vector3(.1742,.0699,-.2574),Vector3(.1693,.0699,.3233)]
const BODY := 2.56/(.3233+.2574)
const TRACK_CENTER := (.3233-.2574)*.5
const RADIUS := .0699
var links := PackedInt32Array()
var rims: Array[MeshInstance3D] = []


func fit(root: Node3D) -> bool:
	if not Stock.available(SLOT):
		return false
	var kit := Node3D.new()
	var car := Stock.place(kit,SLOT,Vector3.ZERO,PI,1.,0.)
	var fitted := false
	if car:
		var parts := car.find_children("*","MeshInstance3D",true,false)
		if parts.size()==1:
			fitted = split(root,parts[0])
	kit.free()
	if fitted:
		root.set_meta("model_slot",SLOT)
		root.set_meta("resolved_path",Stock.records[SLOT].path)
		preload("res://vehicles/coachwork.gd").frame(root)
	return fitted


func split(root: Node3D,source: MeshInstance3D) -> bool:
	if not source.mesh or source.mesh.get_surface_count()!=1:
		return false
	var arrays := source.mesh.surface_get_arrays(0)
	var material := source.get_active_material(0)
	var native := source.transform
	var parent := source.get_parent()
	while parent:
		if parent is Node3D:
			native = parent.transform*native
		parent = parent.get_parent()
	var positions: PackedVector3Array = native*arrays[Mesh.ARRAY_VERTEX]
	var triangles: PackedInt32Array
	if arrays[Mesh.ARRAY_INDEX]:
		triangles = arrays[Mesh.ARRAY_INDEX]
	else:
		for i in positions.size():
			triangles.append(i)
	var groups := islands(positions,triangles)
	if groups.size()!=5 or groups[0].size()<3000:
		return false
	for i in 4:
		if groups[i+1].size()<900:
			return false
	# A lifted chassis clears the larger rolling radius on the playable car.
	var shell := section(arrays,groups[0],material)
	shell.name = "SalvageBody"
	var lift := Vector3(0.,-.357,-TRACK_CENTER*BODY)
	shell.transform = Transform3D(Basis.from_scale(Vector3.ONE*BODY),lift)*native
	root.add_child(shell)
	for i in 4:
		var rim := section(arrays,groups[i+1],material)
		rim.name = "RoadWheel"
		var ratio := .43/RADIUS
		rim.transform = Transform3D(Basis.from_scale(Vector3.ONE*ratio),-AXLES[i]*ratio)*native
		rims.append(rim)
	return true


func attach(wheel: VehicleWheel3D,x: float,z: float) -> void:
	var index := (2 if x>0. else 0)+(1 if z>0. else 0)
	wheel.add_child(rims[index])


func head(index: int) -> int:
	while links[index]!=index:
		links[index] = links[links[index]]
		index = links[index]
	return index


# Weld the texture seams for connectivity only. Keeping the original
# vertex indices in the result leaves all the material seams intact.
func islands(points: PackedVector3Array,faces: PackedInt32Array) -> Array:
	var weld := {}
	links.resize(points.size())
	links.fill(-1)
	for i in points.size():
		var p := points[i]
		if absf(p.x)<.135 or p.y>.146:
			continue
		var dz := p.z-(.3233 if p.z>0. else -.2574)
		if Vector2(p.y-.0699,dz).length_squared()>.073*.073:
			continue
		var key := Vector3i((p*10000.).round())
		links[i] = weld.get_or_add(key,i)
	for i in range(0,faces.size(),3):
		var a := faces[i]
		var b := faces[i+1]
		var c := faces[i+2]
		if links[a]>=0 and links[b]>=0 and links[c]>=0:
			var component := head(a)
			links[head(b)] = component
			links[head(c)] = component
	var wheels := {}
	for i in points.size():
		if links[i]<0 or points[i].y>.003:
			continue
		var p := points[i]
		wheels[head(i)] = 1+(2 if p.x>0. else 0)+(1 if p.z>0. else 0)
	var groups := []
	for _i in 5:
		groups.append(PackedInt32Array())
	for i in range(0,faces.size(),3):
		var first := faces[i]
		var section_id: int = wheels.get(head(first),0) if links[first]>=0 else 0
		groups[section_id].append(first)
		groups[section_id].append(faces[i+1])
		groups[section_id].append(faces[i+2])
	return groups


static func section(source: Array,faces: PackedInt32Array,paint: Material) -> MeshInstance3D:
	var mapping := {}
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tangents := PackedFloat32Array()
	var order := PackedInt32Array()
	var has_tangents: bool = source[Mesh.ARRAY_TANGENT]!=null
	for index: int in faces:
		if not mapping.has(index):
			mapping[index] = points.size()
			points.append(source[Mesh.ARRAY_VERTEX][index])
			normals.append(source[Mesh.ARRAY_NORMAL][index])
			uvs.append(source[Mesh.ARRAY_TEX_UV][index])
			if has_tangents:
				for j in 4:
					tangents.append(source[Mesh.ARRAY_TANGENT][4*index+j])
		order.append(mapping[index])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_INDEX] = order
	if has_tangents:
		data[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,paint)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	return part
