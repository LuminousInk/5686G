extends RefCounted

# Working-copy correction for two exporter errors in the downloaded set.
# Operate on the already verified GLB in memory. Never write into an archive.
var data: PackedByteArray
var doc: Dictionary
var start: int
var matrices: Dictionary = {}


func layout(index: int,width: int) -> Vector2i:
	var attr: Dictionary = doc.accessors[index]
	var view: Dictionary = doc.bufferViews[int(attr.bufferView)]
	var offset: int = start+view.get("byteOffset",0)+attr.get("byteOffset",0)
	return Vector2i(offset,view.get("byteStride",width))


func vector(p: int) -> Vector3:
	return Vector3(data.decode_float(p),data.decode_float(p+4),data.decode_float(p+8))


func matrix(index: int) -> Transform3D:
	var view := layout(int(doc.skins[0].inverseBindMatrices),64)
	var a := view.x+view.y*index
	return Transform3D(Basis(vector(a),vector(a+16),vector(a+32)),vector(a+48))


func v(a: Array,i := 0) -> Vector3:
	return Vector3(a[i],a[i+1],a[i+2])


func hierarchy(id: int,parent: Transform3D) -> void:
	var node: Dictionary = doc.nodes[id]
	var pose := Transform3D.IDENTITY
	if node.has("matrix"):
		var m: Array = node.matrix
		pose = Transform3D(Basis(v(m),v(m,4),v(m,8)),v(m,12))
	else:
		var q: Array = node.get("rotation",[0.,0.,0.,1.])
		var spin := Basis(Quaternion(q[0],q[1],q[2],q[3]).normalized())
		pose = Transform3D(spin*Basis.from_scale(v(node.get("scale",[1,1,1]))),
			v(node.get("translation",[0,0,0])))
	matrices[id] = parent*pose
	for child: Variant in node.get("children",[]):
		hierarchy(int(child),matrices[id])


func write(p: int,value: Vector3) -> void:
	data.encode_float(p,value.x)
	data.encode_float(p+4,value.y)
	data.encode_float(p+8,value.z)


func transform_part(attributes: Dictionary,poses: Dictionary,lock_joint := -1) -> void:
	var attr: Dictionary = doc.accessors[int(attributes.POSITION)]
	var pos := layout(int(attributes.POSITION),12)
	var kind: int = doc.accessors[int(attributes.JOINTS_0)].componentType
	var joint := layout(int(attributes.JOINTS_0),4 if kind==5121 else 8)
	var normal := layout(int(attributes.NORMAL),12)
	var tangent := Vector2i.ZERO
	if attributes.has("TANGENT"):
		tangent = layout(int(attributes.TANGENT),16)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i: int in int(attr.count):
		var j := joint.x+joint.y*i
		if lock_joint>=0:
			for k: int in 4:
				if kind==5121:
					data[j+k] = lock_joint
				else:
					data.encode_u16(j+2*k,lock_joint)
		var key: int = data[j] if kind==5121 else data.decode_u16(j)
		var pose: Transform3D = poses[key]
		var p := pos.x+pos.y*i
		var n := normal.x+normal.y*i
		var pt := pose*vector(p)
		lo = lo.min(pt)
		hi = hi.max(pt)
		write(p,pt)
		write(n,(pose.basis.inverse().transposed()*vector(n)).normalized())
		if tangent.y:
			var t := tangent.x+tangent.y*i
			write(t,(pose.basis*vector(t)).normalized())
	attr["min"] = [lo.x,lo.y,lo.z]
	attr["max"] = [hi.x,hi.y,hi.z]


func windmill() -> void:
	# The mast and spinning wheel are correct. Rebind only the gear housing,
	# boom and tail to the yaw pivot at the top of the mast.
	var joints: Array = doc.skins[0].joints
	var pivot := -1
	for i: int in joints.size():
		var bone: Dictionary = doc.nodes[int(joints[i])]
		if String(bone.get("name","")).begins_with("VerticalRotation_"):
			pivot = i
	if pivot<0:
		return
	var unbind := matrix(pivot).affine_inverse()
	for mesh: Dictionary in doc.meshes:
		var name: String = mesh.get("name","")
		if name.get_slice("_",0) not in ["Gearbox","Wing","WingPylon"]:
			continue
		var depth := .18 if name.begins_with("Gearbox_") else .021
		var scale := Basis.from_scale(Vector3(.021,.021,depth))
		var head := Vector3(0.,2.21226,0.)-scale*Vector3(.48,660.41,0.)
		var poses := {}
		poses[pivot] = unbind*Transform3D(scale,head)
		for prim: Dictionary in mesh.primitives:
			transform_part(prim.attributes,poses,pivot)


func eyes() -> void:
	for id: Variant in doc.scenes[int(doc.get("scene",0))].nodes:
		hierarchy(int(id),Transform3D.IDENTITY)
	for mesh: Dictionary in doc.meshes:
		if mesh.get("name")!="0eyes_Head_0":
			continue
		var attr: Dictionary = mesh.primitives[0].attributes
		var n: int = doc.accessors[int(attr.POSITION)].count
		var verts := layout(int(attr.POSITION),12)
		var small: bool = doc.accessors[int(attr.JOINTS_0)].componentType==5121
		var joint := layout(int(attr.JOINTS_0),4 if small else 8)
		var boxes := {}
		for i: int in n:
			var j := joint.x+joint.y*i
			var key: int = data[j] if small else data.decode_u16(j)
			var point := vector(verts.x+verts.y*i)
			var box: AABB = boxes.get(key,AABB(point,Vector3.ZERO))
			boxes[key] = box.expand(point)
		var poses := {}
		for key: int in boxes:
			var bound: AABB = boxes[key]
			var factor := .052/bound.get_longest_axis_size()
			var bone: Transform3D = matrices[int(doc.skins[0].joints[key])]
			var center := bone.origin-bound.get_center()*factor
			var diff := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),center)
			poses[key] = (bone*matrix(key)).affine_inverse()*diff
		transform_part(attr,poses)


func apply(slot: int,source: PackedByteArray,header: Dictionary) -> PackedByteArray:
	data = source
	doc = header
	start = 28+data.decode_u32(12)
	if slot==57:
		windmill()
	else:
		eyes()
	var payload := JSON.stringify(doc,"",false,true).to_utf8_buffer()
	while payload.size()%4:
		payload.append(32)
	var output := data.slice(0,20)
	output.encode_u32(12,payload.size())
	output.append_array(payload)
	output.append_array(data.slice(start-8))
	output.encode_u32(8,output.size())
	return output
