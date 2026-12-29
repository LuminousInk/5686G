extends RefCounted
## Attach a separate skin to a disposable lab rig. Garment vertices are in
## model metres at the calibrated reference. Mesh and actor remain distinct.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Source = preload("res://tests/mutant_lab/wearable_source.gd")
const Maps = preload("res://tests/mutant_lab/wearable_maps.gd")
const Yard = preload("res://tests/mutant_lab/rail_yard.gd")
const TOLERANCE := 0.0002

var item: MeshInstance3D
var image_bytes := 0
var mobile: Maps


func _matches(a: Transform3D, b: Transform3D) -> bool:
	if not a.is_finite() or not b.is_finite():
		return false
	if a.origin.distance_to(b.origin) > TOLERANCE:
		return false
	for i in 3:
		if a.basis[i].distance_to(b.basis[i]) > TOLERANCE:
			return false
	return true


func _rebind(frame: Transform3D, cast: Cast, joint_data: Skin, carrier: Skeleton3D,
		bindings: Dictionary) -> Skin:
	var original := cast.meshes[0].skin
	var result := Skin.new()
	if joint_data.get_bind_count() != bindings.size() or bindings.is_empty():
		return null
	var assigned := {}
	for i in joint_data.get_bind_count():
		var label := joint_data.get_bind_bone(i)
		if label < 0 or label >= carrier.get_bone_count():
			return null
		var role := carrier.get_bone_name(label)
		var slot = bindings.get(role)
		if not Take._integer(slot, original.get_bind_count()):
			return null
		var bone := original.get_bind_bone(int(slot))
		if bone < 0 or assigned.has(bone):
			return null
		assigned[bone] = true
		var target := frame * cast.skeleton.get_bone_global_pose(bone)
		if target.basis.determinant() <= 0 or not target.is_finite():
			return null
		var neutral := carrier.get_bone_global_rest(label)
		if not _matches(neutral * joint_data.get_bind_pose(i), Transform3D.IDENTITY):
			return null
		# The actor may have a unit conversion above the skeleton. Keep it in
		# the new inverse bind while comparing orientation in orthonormal axes.
		if not _matches(neutral, target.orthonormalized()):
			return null
		result.add_bind(bone, target.affine_inverse())
	return result


func _attributes(mesh: Mesh, binds: int) -> bool:
	if not mesh or mesh.get_surface_count() != 1 or not mesh.surface_get_material(0):
		return false
	var a := mesh.surface_get_arrays(0)
	for index in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV,
			Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
		if a[index] == null or a[index].is_empty():
			return false
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	if a[Mesh.ARRAY_WEIGHTS].size() != 4 * n or a[Mesh.ARRAY_BONES].size() != 4 * n:
		return false
	for i in n:
		var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		var normal: Vector3 = a[Mesh.ARRAY_NORMAL][i]
		var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
		if not p.is_finite() or not uv.is_finite() or not normal.is_normalized():
			return false
		var total := 0.0
		for j in 4:
			var bone: int = a[Mesh.ARRAY_BONES][4 * i + j]
			var amount: float = a[Mesh.ARRAY_WEIGHTS][4 * i + j]
			if bone < 0 or bone >= binds or not is_finite(amount) or amount < 0.0:
				return false
			total += amount
		if absf(1.0 - total) > 0.0001:
			return false
	return true


func _import(scene: Node, root: Node3D, cast: Cast, bindings: Dictionary) -> bool:
	var garments := scene.find_children("*", "MeshInstance3D", true, false)
	var carriers := scene.find_children("*", "Skeleton3D", true, false)
	if garments.size() != 1 or carriers.size() != 1:
		return false
	var garment := garments[0] as MeshInstance3D
	var carrier := carriers[0] as Skeleton3D
	if not garment.skin or garment.get_node_or_null(garment.skeleton) != carrier:
		return false
	if not _matches(garment.transform, Transform3D.IDENTITY) or not _matches(carrier.transform, Transform3D.IDENTITY):
		return false
	var frame := root.global_transform.affine_inverse() * cast.skeleton.global_transform
	var bound := _rebind(frame, cast, garment.skin, carrier, bindings)
	if not bound or not _attributes(garment.mesh, bindings.size()):
		return false
	if mobile:
		var material := mobile.build(garment.mesh.surface_get_material(0) as StandardMaterial3D)
		if not material:
			return false
		# This mesh belongs to a fresh GLTFDocument. Swap only its material
		# before mounting, so the original maps can retire with the import.
		garment.mesh.surface_set_material(0, material)
	item = MeshInstance3D.new()
	item.name = "Wearable"
	item.layers = Yard.SUBJECT_LAYER
	item.mesh = garment.mesh
	item.skin = bound
	item.skeleton = NodePath("..")
	cast.skeleton.add_child(item)
	return true


func mount(root: Node3D, cast: Cast, settings: Dictionary) -> bool:
	if is_instance_valid(item) or not root or not root.is_inside_tree() or not root.is_ancestor_of(cast.skeleton):
		return false
	if settings.get("source") != OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower():
		return false
	if not settings.get("file") is String or not Take._digest(settings.get("sha256")):
		return false
	if not settings.get("bindings") is Dictionary:
		return false
	var profile := OS.get_environment("MUTANT_LAB_PROFILE")
	if profile not in ["", "full", "mobile"]:
		return false
	mobile = Maps.new() if profile == "mobile" else null
	var bytes := Source.load_bytes(settings.file, settings.sha256)
	if bytes.is_empty():
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, "", state) != OK:
		return false
	var scene := doc.generate_scene(state, Cast.RATE, false, false)
	if not scene:
		return false
	image_bytes = 0
	for texture in state.get_images():
		if not texture or maxi(texture.get_width(), texture.get_height()) > Cast.MAX_EDGE:
			scene.free()
			return false
		image_bytes += texture.get_image().get_data_size()
	var ok := _import(scene, root, cast, settings.bindings)
	scene.free()
	return ok


func detach() -> void:
	if is_instance_valid(item):
		item.free()
	item = null
	mobile = null
