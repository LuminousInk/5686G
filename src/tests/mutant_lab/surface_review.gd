extends RefCounted
## Optional comparison of Godot's converted materials and the original maps.
## Only the lab instances receive overrides. Imported resources stay intact.

const PREVIEW = preload("res://tests/mutant_lab/spec_gloss.gdshader")
const WORKFLOW := "KHR_materials_pbrSpecularGlossiness"
const EMISSION := "KHR_materials_emissive_strength"

var enabled := false
var available := false
var slots: Array[Dictionary] = []
var materials: Dictionary = {}
var maps: Dictionary = {}


func prepare(document: Dictionary, data: GLTFState, meshes: Array[MeshInstance3D]) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var inputs := data.get_images()
	var imported := data.get_materials()
	var bindings: Array[Dictionary] = []
	var previews := {}
	var textures := {}
	if imported.size() != document.get("materials", []).size():
		return
	for mesh in document.meshes:
		for part in mesh.primitives:
			if part.attributes.has("COLOR_0") or not part.attributes.has("TANGENT"):
				return
	for mesh in meshes:
		for i in mesh.mesh.get_surface_count():
			var index := imported.find(mesh.mesh.surface_get_material(i))
			if index < 0 or mesh.get_surface_override_material(i) or mesh.material_override:
				return
			if not previews.has(index):
				var m := _material(document, index, inputs, textures)
				if not m:
					return
				previews[index] = m
			bindings.append({"mesh": mesh, "surface": i, "index": index})
	if not bindings.is_empty():
		slots = bindings
		materials = previews
		maps = textures
		available = true


func select(use_maps: bool) -> bool:
	if not available:
		return false
	for slot in slots:
		var override = materials[slot.index] if enabled else null
		if slot.mesh.get_surface_override_material(slot.surface) != override:
			return false
	for slot in slots:
		slot.mesh.set_surface_override_material(slot.surface, materials[slot.index] if use_maps else null)
	enabled = use_maps
	return true


static func _vec3(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


static func _material(doc: Dictionary, index: int, inputs: Array, textures: Dictionary) -> ShaderMaterial:
	var mat: Dictionary = doc.materials[index]
	var ext: Dictionary = mat.get("extensions", {})
	# The preview shader implements exactly this subset. Decline the whole
	# comparison for unsupported data instead of silently discarding a layer.
	if not ext.has(WORKFLOW) or not mat.get("doubleSided", false) \
			or mat.get("alphaMode", "OPAQUE") != "OPAQUE" or mat.has("occlusionTexture"):
		return null
	for name in ext:
		if name not in [WORKFLOW, EMISSION]:
			return null
	var sg: Dictionary = ext[WORKFLOW]
	if not sg.has("diffuseTexture") or not mat.has("normalTexture"):
		return null
	var fields := {"diffuse_map": sg.diffuseTexture, "normal_map": mat.normalTexture}
	if sg.has("specularGlossinessTexture"):
		fields.reflection_map = sg.specularGlossinessTexture
	if mat.has("emissiveTexture"):
		fields.emission_map = mat.emissiveTexture
	var shader := ShaderMaterial.new()
	shader.shader = PREVIEW
	for field in fields:
		var image := _index(doc, fields[field], inputs.size())
		if image < 0:
			return null
		if not textures.has(image):
			var mip: Image = inputs[image].get_image()
			if not mip or mip.is_empty() or mip.is_compressed() or mip.generate_mipmaps() != OK:
				return null
			textures[image] = ImageTexture.create_from_image(mip)
		shader.set_shader_parameter(field, textures[image])
	var strength := float(ext.get(EMISSION, {}).get("emissiveStrength", 1.0))
	shader.set_shader_parameter("emission_factor", _vec3(mat.get("emissiveFactor", [0, 0, 0])) * strength)
	shader.set_shader_parameter("diffuse_factor", _vec3(sg.get("diffuseFactor", [1, 1, 1, 1])))
	shader.set_shader_parameter("specular_factor", _vec3(sg.get("specularFactor", [1, 1, 1])))
	shader.set_shader_parameter("gloss", sg.get("glossinessFactor", 1.0))
	shader.set_shader_parameter("normal_scale", mat.normalTexture.get("scale", 1.0))
	return shader


static func _index(doc: Dictionary, info: Dictionary, size: int) -> int:
	if info.has("extensions") or info.get("texCoord", 0) != 0:
		return -1
	var index := int(info.get("index", -1))
	if index < 0 or index >= doc.get("textures", []).size():
		return -1
	var texture: Dictionary = doc.textures[index]
	if texture.has("extensions"):
		return -1
	if texture.has("sampler"):
		var s: Dictionary = doc.samplers[int(texture.sampler)]
		if s.get("wrapS", 10497) != 10497 or s.get("wrapT", 10497) != 10497 \
				or s.get("magFilter", 9729) != 9729 or s.get("minFilter", 9987) != 9987:
			return -1
	var image := int(texture.get("source", -1))
	return image if image >= 0 and image < size else -1
