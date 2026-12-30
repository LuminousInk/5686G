class_name OwnerFleetAssets
extends RefCounted

# Source-only intake for explicitly enabled owner desktop art. This is not a
# second vehicle authority. No caller is added in R001; default truck unchanged.
# A separately reviewed owner-only catalog binds actual recovered bytes and
# original glTF node indices. No private asset names or hashes in public source.
const ROOT := "user://owner_fleet"
const INDEX := "user://owner_fleet/registry.json"
const FLAG := "LONESTAR_OWNER_FLEET"
const MAX_INDEX := 131072
const MAX_GLB := 24000000
const MAX_JSON := 2000000
const WHEEL_COUNTS := [2,4,6,8,10]


static func enabled() -> bool:
	return OS.get_environment(FLAG) == "1" and OS.get_name() in ["Windows","Linux","macOS"]


static func exact_keys(row: Dictionary, names: Array) -> bool:
	if row.size()!=names.size():
		return false
	for n in names:
		if not row.has(n):
			return false
	return true


static func integer(v, low: int, high: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)==floor(float(v)) and float(v)>=low and float(v)<=high


static func number(v, low: float, high: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=low and float(v)<=high


static func vector_row(row) -> bool:
	if not row is Array or row.size()!=3:
		return false
	for v in row:
		if not number(v,-10000,10000):
			return false
	return true


static func vector(row: Array) -> Vector3:
	return Vector3(float(row[0]),float(row[1]),float(row[2]))


static func matches(value: String, expression: String) -> bool:
	var rx := RegEx.new()
	return rx.compile(expression)==OK and rx.search(value)!=null


static func read_bounded(path: String, maximum: int) -> PackedByteArray:
	var f := FileAccess.open(path,FileAccess.READ)
	if f==null or f.get_length()<=0 or f.get_length()>maximum:
		return PackedByteArray()
	return f.get_buffer(f.get_length())


static func digest(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	if h.start(HashingContext.HASH_SHA256)!=OK or h.update(bytes)!=OK:
		return ""
	return h.finish().hex_encode()


static func registry() -> Dictionary:
	if not enabled():
		return {}
	var bytes := read_bounded(INDEX,MAX_INDEX)
	var data = JSON.parse_string(bytes.get_string_from_utf8())
	if not data is Dictionary or not exact_keys(data,["schema","variants"]) or not integer(data.schema,1,1) or not data.variants is Array or data.variants.size()>16:
		return {}
	var out: Dictionary = {}
	for row in data.variants:
		if not valid_row(row) or out.has(row.id):
			return {}
		out[row.id] = row.duplicate(true)
	return out


static func valid_row(row) -> bool:
	if not row is Dictionary or not exact_keys(row,["id","label","file","bytes","sha256","wheels","source_bounds","image_count"]):
		return false
	if not row.id is String or not matches(row.id,"^[a-z0-9][a-z0-9_-]{0,63}$"):
		return false
	if not row.label is String or row.label.is_empty() or row.label.length()>80:
		return false
	if not row.file is String or not matches(row.file,"^[a-z0-9][a-z0-9_-]{0,96}\\.bin$"):
		return false
	if not integer(row.bytes,20,MAX_GLB) or not row.sha256 is String or not matches(row.sha256,"^[a-f0-9]{64}$"):
		return false
	if not integer(row.image_count,1,64) or not row.wheels is Array or not (row.wheels.size() in WHEEL_COUNTS):
		return false
	if not row.source_bounds is Dictionary or not exact_keys(row.source_bounds,["min","max"]) or not vector_row(row.source_bounds.min) or not vector_row(row.source_bounds.max):
		return false
	var lo := vector(row.source_bounds.min)
	var hi := vector(row.source_bounds.max)
	if not (hi.x>lo.x and hi.y>lo.y and hi.z>lo.z):
		return false
	var seen: Dictionary = {}
	for wheel in row.wheels:
		# Exact original indices/names/centers and local source axes from owner
		# model inspection, not fabricated wheel positions or a truck template.
		if not wheel is Dictionary or not exact_keys(wheel,["node","name","center","spin_axis"]):
			return false
		if not integer(wheel.node,0,4095) or seen.has(int(wheel.node)) or not wheel.name is String or wheel.name.is_empty() or wheel.name.length()>128:
			return false
		if not vector_row(wheel.center) or not vector_row(wheel.spin_axis) or absf(vector(wheel.spin_axis).length()-1.0)>.002:
			return false
		seen[int(wheel.node)] = true
	return true


static func embedded_only(data) -> bool:
	# Strictly reject every external URI, including a nested extension;
	# the recovered original model has its own binary and image payloads.
	if data is Dictionary:
		for k in data:
			if k=="uri":
				return false
			if not embedded_only(data[k]):
				return false
	elif data is Array:
		for value in data:
			if not embedded_only(value):
				return false
	return true


static func glb_json(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()<20 or bytes.decode_u32(0)!=0x46546c67 or bytes.decode_u32(4)!=2 or bytes.decode_u32(8)!=bytes.size():
		return {}
	var length: int = bytes.decode_u32(12)
	if length<2 or length>MAX_JSON or length%4!=0 or 20+length>bytes.size() or bytes.decode_u32(16)!=0x4e4f534a:
		return {}
	var doc = JSON.parse_string(bytes.slice(20,20+length).get_string_from_utf8())
	if not doc is Dictionary or not doc.get("asset",null) is Dictionary or doc.asset.get("version","")!="2.0":
		return {}
	if not doc.get("nodes",null) is Array or doc.nodes.is_empty() or doc.nodes.size()>4096 or not embedded_only(doc):
		return {}
	# Embedded GLB must have one BIN payload, no trailing chunk.
	var start := 20+length
	if start+8>bytes.size() or bytes.decode_u32(start+4)!=0x004e4942 or start+8+bytes.decode_u32(start)!=bytes.size():
		return {}
	if not doc.get("buffers",null) is Array or doc.buffers.size()!=1 or not doc.buffers[0] is Dictionary:
		return {}
	var bin_len: int = bytes.decode_u32(start)
	if not integer(doc.buffers[0].get("byteLength",-1),maxi(0,bin_len-3),bin_len):
		return {}
	return doc


static func local_to_root(node: Node3D, root: Node3D) -> Transform3D:
	# Scene remains detached during review; never depend on global transforms
	# or reparent a live vehicle when resolving original pivot coordinates.
	var t := Transform3D.IDENTITY
	var cursor: Node = node
	while cursor!=root:
		if not cursor is Node3D:
			return Transform3D(Basis.IDENTITY,Vector3.INF)
		t = (cursor as Node3D).transform*t
		cursor = cursor.get_parent()
		if cursor==null:
			return Transform3D(Basis.IDENTITY,Vector3.INF)
	return root.transform*t


static func scene_bounds(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for child in root.find_children("*","MeshInstance3D",true,false):
		var mesh := child as MeshInstance3D
		if mesh.mesh==null:
			continue
		var t := local_to_root(mesh,root)
		if not t.origin.is_finite() or not t.basis.is_finite():
			return AABB()
		var bounds: AABB = t*mesh.get_aabb()
		result = bounds if first else result.merge(bounds)
		first = false
	if root is MeshInstance3D:
		var m := root as MeshInstance3D
		if m.mesh!=null:
			var own_box: AABB = root.transform*m.get_aabb()
			result = own_box if first else result.merge(own_box)
	return result


static func no_unsafe_nodes(node: Node) -> bool:
	# Art-only intake: no physics body, attached script, or imported active
	# scene camera/light can become a second game authority.
	if node.get_script()!=null or node is CollisionObject3D or node is CollisionShape3D or node is Camera3D or node is Light3D:
		return false
	for child in node.get_children():
		if not no_unsafe_nodes(child):
			return false
	return true


static func load_variant(id: String) -> Dictionary:
	var rows := registry()
	if not rows.has(id):
		return {}
	var row: Dictionary = rows[id]
	var bytes := read_bounded(ROOT.path_join(row.file),MAX_GLB)
	if bytes.size()!=int(row.bytes) or digest(bytes)!=row.sha256:
		return {}
	var doc := glb_json(bytes)
	if doc.is_empty():
		return {}
	for wheel in row.wheels:
		var index := int(wheel.node)
		if index>=doc.nodes.size() or not doc.nodes[index] is Dictionary or doc.nodes[index].get("name","")!=wheel.name:
			return {}
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	# Full exact self-contained original bytes; no path-based external import.
	if gltf.append_from_buffer(bytes,"",state)!=OK:
		return {}
	var generated: Node = gltf.generate_scene(state)
	if not generated is Node3D:
		if is_instance_valid(generated):
			generated.free()
		return {}
	var root := generated as Node3D
	if not no_unsafe_nodes(root) or state.get_images().size()!=int(row.image_count):
		root.free()
		return {}
	for texture in state.get_images():
		if texture==null or texture.get_width()<=0 or texture.get_height()<=0:
			root.free()
			return {}
	var box := scene_bounds(root)
	# Source root transform is included in glTF original world-space bounds.
	# The actual root transform is retained; no silent normalization here.
	if not root.transform.origin.is_finite() or not root.transform.basis.is_finite():
		root.free()
		return {}
	if box.position.distance_to(vector(row.source_bounds.min))>.025 or box.end.distance_to(vector(row.source_bounds.max))>.025:
		root.free()
		return {}
	var bindings: Array[Dictionary] = []
	var seen: Array[Node3D] = []
	for wheel in row.wheels:
		var part := state.get_scene_node(int(wheel.node)) as Node3D
		if part==null or part==root or part in seen:
			root.free()
			return {}
		var rest := local_to_root(part,root)
		if not rest.origin.is_finite() or not rest.basis.is_finite() or rest.origin.distance_to(vector(wheel.center))>.025:
			root.free()
			return {}
		seen.append(part)
		bindings.append({"node":part,"gltf_index":int(wheel.node),"rest":rest,"spin_axis":vector(wheel.spin_axis)})
	# Caller owns detached node on success. Metadata contains no physics fit
	# approximation: same authority integration must explicitly prove that.
	return {"id":id,"model":root,"bindings":bindings,"bounds":box,"image_count":state.get_images().size(),"original_sha256":row.sha256}
