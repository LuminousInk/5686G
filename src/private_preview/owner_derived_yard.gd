extends RefCounted

# Explicit owner-only source review. This does not impersonate the engine's
# editor import remapper or alter any original path/UID. Stock is unchanged.
const FLAG := "LONESTAR_OWNER_DERIVED_YARD"
const MANIFEST_PIN := "LONESTAR_OWNER_DERIVED_YARD_MANIFEST_SHA256"
const APPROVED_MANIFEST_SHA := "fc1c3fd0e4f58e110d04087ae85910f961cf14f0e06a279be973c471d838922a"
const ROOT := "res://archive/owner_derived_yard/"
const MANIFEST := ROOT+"owner-derived-yard-manifest-R001.json"
const REFUSAL := "Owner yard assets did not verify. The earlier map was not loaded."
const ORIGINALS := [
	"res://archive/freight/railcar/railcar_orange.gltf",
	"res://archive/freight/railcar/railcar_blue.gltf",
	"res://archive/freight/tanker_bone.gltf",
	"res://archive/freight/tanker_soot.gltf",
	"res://archive/freight/flatcar.gltf",
	"res://archive/freight/flatcar_load.gltf",
	"res://archive/freight/tankcar_soot.gltf",
	"res://archive/freight/container_oxide.gltf",
	"res://archive/freight/container_teal.gltf",
	"res://archive/freight/container_ochre.gltf",
	"res://archive/freight/container_bone.gltf",
	"res://archive/freight/boxcar_gate.gltf",
	"res://archive/temple/temple.gltf",
]
static var checked := false
static var passed := false
static var records := {}
static var inspected := {}
# Strong reference per actual loaded role. Avoid duplicate scene/material import
# work while this one real beta world remains resident. No eager preload.
static var shared_scenes: Dictionary[String,PackedScene] = {}


static func requested() -> bool:
	return OS.get_environment(FLAG)=="1"


static func handles(original: String) -> bool:
	return requested() and original in ORIGINALS


static func expected_scene(original: String) -> String:
	return ROOT+original.get_file().get_basename()+".scn"


static func fail(reason: String) -> bool:
	passed = false
	push_error("Owner derived yard HOLD: "+reason)
	return false


static func hex_sha(value: Variant) -> bool:
	if not value is String or value.length()!=64:
		return false
	for i in value.length():
		if "0123456789abcdef".find(value[i])<0:
			return false
	return true


static func verify_file(path: String, sha: Variant) -> bool:
	return hex_sha(sha) and FileAccess.file_exists(path) and FileAccess.get_sha256(path)==sha


static func exact_length(path: String, value: Variant) -> bool:
	if not value is int and not value is float:
		return false
	var source := FileAccess.open(path,FileAccess.READ)
	return source!=null and source.get_length()==int(value) and int(value)>0


static func archive_source_path(path: String) -> bool:
	if not path.begins_with("res://archive/") or path.begins_with(ROOT) or path.contains("\\"):
		return false
	var relative := path.trim_prefix("res://archive/")
	for component in relative.split("/",true):
		if component in ["",".",".."] or component.contains(":"):
			return false
	return true


static func ready() -> bool:
	if not requested():
		return false
	if checked:
		return passed
	checked = true
	if not OS.has_feature("editor"):
		return fail("owner source review requires official editor executable, not exported game")
	var version := Engine.get_version_info()
	if version.major!=4 or version.minor!=6 or version.patch!=3 or version.get("status")!="stable" or not str(version.get("hash","")).begins_with("7d41c59c4"):
		return fail("exact Godot 4.6.3 required")
	var pin := OS.get_environment(MANIFEST_PIN)
	if pin!=APPROVED_MANIFEST_SHA or not verify_file(MANIFEST,pin):
		return fail("exact externally approved derived manifest SHA required")
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not manifest is Dictionary or manifest.get("format")!="lone-star-owner-yard-derived-v1" or manifest.get("source_commit")!="ed060624572aa10652a52bdb2c2e41f94758b035" or manifest.get("engine")!="4.6.3.stable.official.7d41c59c4" or not manifest.get("entries") is Dictionary or manifest.entries.size()!=ORIGINALS.size():
		return fail("manifest schema and exact 13-role roster")
	var approved: Dictionary = manifest.entries
	for original: String in ORIGINALS:
		if not approved.has(original) or not approved[original] is Dictionary:
			return fail("missing exact role "+original)
		var row: Dictionary = approved[original]
		var derived := expected_scene(original)
		if row.get("derived_path")!=derived or not verify_file(original,row.get("source_gltf_sha256")) or not exact_length(original,row.get("source_gltf_bytes")) or not verify_file(derived,row.get("derived_sha256")) or not exact_length(derived,row.get("derived_bytes")):
			return fail("source or derived byte identity "+original)
		var deps = row.get("source_dependencies")
		if not deps is Array:
			return fail("missing source dependency list "+original)
		var seen := {}
		for dep in deps:
			if not dep is Dictionary or not dep.get("path") is String:
				return fail("invalid external source dependency row "+original)
			var path: String = dep.path
			if seen.has(path) or not archive_source_path(path) or not verify_file(path,dep.get("sha256")) or not exact_length(path,dep.get("bytes")):
				return fail("external source dependency mismatch "+path)
			seen[path]=true
		var before = row.get("signature_before")
		var after = row.get("signature_after")
		if not hex_sha(before) or before!=after or not hex_sha(row.get("native_log_sha256")) or row.get("external_dependencies")!=[] or int(row.get("mesh_count",0))<1 or int(row.get("triangles",0))<1 or int(row.get("textured_surfaces",0))<1:
			return fail("genuine source-derived native reload receipt "+original)
		if not ResourceLoader.exists(derived,"PackedScene") or not ResourceLoader.get_dependencies(derived).is_empty():
			return fail("self-contained packed scene missing or external resource reference "+derived)
	records = approved
	passed = true
	return true


# The beta host owns the yard until its whole scene leaves the tree. Keep
# shared meshes alive during travel, clear them on actual title reload/quit.
static func release_world() -> void:
	shared_scenes.clear()
	inspected.clear()
	records.clear()
	passed = false
	checked = false


static func make(original: String) -> Node3D:
	if not handles(original) or not ready():
		return null
	var row: Dictionary = records[original]
	var scene_path: String = row.derived_path
	var scene: PackedScene = shared_scenes.get(original)
	if scene==null:
		scene = ResourceLoader.load(scene_path,"PackedScene") as PackedScene
	if scene==null or scene.resource_path!=scene_path:
		fail("actual loaded PackedScene source "+original)
		return null
	var instance := scene.instantiate()
	if not instance is Node3D:
		if instance:instance.free()
		fail("actual derived scene not Node3D "+original)
		return null
	var model := instance as Node3D
	if model.scene_file_path!=scene_path:
		model.free()
		fail("actual instantiated scene ancestry "+original)
		return null
	if not inspected.has(original):
		var meshes := 0
		var triangles := 0
		var textured_surfaces := 0
		var geometry := model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D:
			geometry.push_front(model)
		for part in geometry:
			if part.mesh:
				meshes+=1
				triangles+=int(part.mesh.get_faces().size()/3)
				for i in part.mesh.get_surface_count():
					var material := part.get_active_material(i) as BaseMaterial3D
					if material==null:
						continue
					for field in ["albedo_texture","normal_texture","metallic_texture","roughness_texture","ao_texture","emission_texture"]:
						var tex := material.get(field) as Texture2D
						# Same populated material slot criterion as native converter.
						# Exact pixel/array SHA already proved by the manifest; do not
						# read every GPU image into memory again during gameplay.
						if tex and tex.get_width()>0 and tex.get_height()>0:
							textured_surfaces+=1
							break
		if meshes!=int(row.mesh_count) or triangles!=int(row.triangles) or textured_surfaces!=int(row.textured_surfaces):
			model.free()
			fail("actual derived scene mesh/triangle/textured surface identity "+original)
			return null
		inspected[original]=true
		shared_scenes[original]=scene
	# Provenance metadata, never a fabricated scene_file_path. The actual
	# packed scene remains visibly a derived source scene under OWNER root.
	model.set_meta("owner_original_source_path",original)
	model.set_meta("owner_original_source_sha256",row.source_gltf_sha256)
	model.set_meta("owner_derived_scene_path",scene_path)
	model.set_meta("owner_derived_scene_sha256",row.derived_sha256)
	return model
