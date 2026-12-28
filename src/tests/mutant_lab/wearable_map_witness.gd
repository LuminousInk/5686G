extends "res://tests/mutant_lab/clash_witness.gd"
## Independently re-import each fitted garment for a comparison with the
## assembled encounter. No files are written.

const Garment = preload("res://tests/mutant_lab/wearable.gd")
const Wearer = preload("res://tests/mutant_lab/wearer.gd")
const Cast = preload("res://tests/mutant_lab/cast.gd")
var total := 0
var maps := 0
var smaller := 0
var decoded := 0
var retained := 0
var watching: Array[WeakRef] = []


static func _fresh(kit: Dictionary) -> Mesh:
	var settings := Take.read(kit.path, kit.sha256)
	if not settings.has_all(["file", "sha256"]):
		return null
	var data := Garment.Source.load_bytes(settings.file, settings.sha256)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if data.is_empty() or doc.append_from_buffer(data, "", state) != OK:
		return null
	var scene := doc.generate_scene(state, Cast.RATE, false, false)
	if not scene:
		return null
	var nodes := scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = nodes[0].mesh if nodes.size() == 1 else null
	scene.free()
	return mesh


func _pixels(slot: int, original: Texture2D, fitted: Texture2D) -> bool:
	var reference := original.get_image()
	var copy := fitted.get_image()
	if not _check(reference.get_format() == copy.get_format(), "channel format"):
		return false
	decoded += reference.get_data_size()
	retained += copy.get_data_size()
	maps += 1
	var edge := 1024
	if slot == BaseMaterial3D.TEXTURE_ALBEDO:
		edge = 2048
	elif slot in [BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_EMISSION]:
		edge = 512
	var size := reference.get_size()
	var offset := 0
	if size != Vector2i.ONE:
		if reference.generate_mipmaps(slot == BaseMaterial3D.TEXTURE_NORMAL) != OK:
			return false
		while maxi(size.x, size.y) > edge:
			offset += 1
			size = (size / 2).maxi(1)
	if not _check(size == copy.get_size() and
			copy.get_mipmap_count() + offset == reference.get_mipmap_count(), "chain length"):
		return false
	smaller += int(offset > 0)
	var start := reference.get_mipmap_offset(offset) if offset else 0
	return _check(reference.get_data().slice(start) == copy.get_data(), "all levels and orientation")


func _maps(before: StandardMaterial3D, after: StandardMaterial3D) -> bool:
	if not _check(before and after and before != after and before.normal_scale == after.normal_scale and
			before.albedo_color == after.albedo_color and before.uv1_offset == after.uv1_offset and
			before.uv1_scale == after.uv1_scale and before.emission == after.emission and
			before.roughness_texture_channel == after.roughness_texture_channel and
			before.metallic_texture_channel == after.metallic_texture_channel and
			before.ao_texture_channel == after.ao_texture_channel and
			after.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "material contract"):
		return false
	var seen := {}
	for slot in BaseMaterial3D.TEXTURE_MAX:
		var input := before.get_texture(slot)
		var output := after.get_texture(slot)
		if not _check((input == null) == (output == null), "populated slots"):
			return false
		if not input:
			continue
		if seen.has(input):
			if not _check(output == seen[input], "channel sharing"):
				return false
			continue
		if seen.values().has(output) or not _pixels(slot, input, output):
			return false
		watching.append(weakref(output))
		seen[input] = output
	return true


func _compare(wearer: Wearer, kit: Dictionary) -> bool:
	var garment := wearer.fit.garment
	if not _check(wearer._showing_detail() and wearer.fit.settings_pin == kit.sha256 and
			wearer.actor.source_digest == OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower() and
			garment.mobile != null and wearer._shape() == wearer.shape, "same actor, garment and display"):
		return false
	var ref := _fresh(kit)
	var mesh := garment.item.mesh
	if not _check(ref and ref.get_surface_count() == 1 and mesh.get_surface_count() == 1 and
			mesh.surface_get_arrays(0) == ref.surface_get_arrays(0), "geometry, UVs and weights"):
		return false
	var old := Vector2i(decoded, retained)
	var first := Vector2i(maps, smaller)
	if not _maps(ref.surface_get_material(0) as StandardMaterial3D,
			garment.item.get_active_material(0) as StandardMaterial3D):
		return false
	total += 1
	return _check(garment.mobile.maps == maps - first.x and garment.mobile.smaller == smaller - first.y and
			garment.image_bytes == decoded - old.x and garment.mobile.retained == retained - old.y and
			garment.mobile.retained <= Garment.Maps.BUDGET, "accounted size")


func _inspect() -> bool:
	var ref: Dictionary = team.course.arsenal
	var arsenal := Take.read(ref.path, ref.sha256)
	if not arsenal.has("lineup") or arsenal.lineup.sha256 != team.arsenal.roster.settings_pin:
		return false
	var plan := Take.read(arsenal.lineup.path, arsenal.lineup.sha256)
	if not plan.has("wearers") or plan.wearers.size() != team.guns.size():
		return false
	for i in team.guns.size():
		if not _compare(team.guns[i].gear.wearer, plan.wearers[i].kit):
			return false
	return _check(smaller > 0 and retained < decoded, "reduced total")


func _run() -> void:
	var ok := _open() and _inspect()
	team.close()
	level.free()
	await process_frame
	if ok:
		ok = _check(watching.all(func(ref): return not ref.get_ref()), "release after close")
	var result := "checks=%d garments=%d maps=%d smaller=%d decoded=%d retained=%d" % [
			checks, total, maps, smaller, decoded, retained]
	if ok:
		print("PASS garment budget | ", result)
	else:
		push_error("Run with MUTANT_LAB_PROFILE=mobile and an equipped encounter. " + result)
	quit(0 if ok else 1)
