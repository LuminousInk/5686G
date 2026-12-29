extends SceneTree
## Content-free edge cases for the optional wardrobe profile.

const Maps = preload("res://tests/mutant_lab/wearable_maps.gd")
const BASE = BaseMaterial3D.TEXTURE_ALBEDO
const NORMAL = BaseMaterial3D.TEXTURE_NORMAL
const LIGHT = BaseMaterial3D.TEXTURE_EMISSION
const ORM = BaseMaterial3D.TEXTURE_METALLIC
var checks := 0
var rejected := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, name: String) -> bool:
	if ok:
		checks += 1
	else:
		printerr("FAIL wardrobe maps ", name)
	return ok


func _image(size: Vector2i, format: Image.Format, colour: Color, mips := false) -> ImageTexture:
	var image := Image.create(size.x, size.y, false, format)
	image.fill(colour)
	if mips:
		image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _fixture() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var image := Image.create(2048, 17, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	image.fill_rect(Rect2i(0, 9, 2048, 8), Color.GREEN)
	mat.set_texture(BASE, ImageTexture.create_from_image(image))
	mat.set_texture(ORM, _image(Vector2i(2047, 255), Image.FORMAT_RGB8, Color("1c4566"), true))
	mat.set_texture(BaseMaterial3D.TEXTURE_ROUGHNESS, mat.get_texture(ORM))
	mat.set_texture(BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION, mat.get_texture(ORM))
	mat.set_texture(NORMAL, _image(Vector2i(32, 2048), Image.FORMAT_RGB8, Color("8080ff")))
	mat.set_texture(LIGHT, _image(Vector2i(513, 1), Image.FORMAT_RGBA8, Color.ORANGE))
	mat.normal_scale = 0.85
	mat.roughness = 0.74
	mat.metallic = 0.39
	mat.uv1_offset = Vector3(0.1, 0.2, 0.0)
	return mat


func _verify(original: StandardMaterial3D, trial: Maps) -> bool:
	var orm := original.get_texture(ORM).get_image().get_data()
	var result := trial.build(original)
	if not _check(result != null and result != original and trial.maps == 4 and trial.smaller == 3, "distinct maps"):
		return false
	if not _check(result.normal_scale == original.normal_scale and result.uv1_offset == original.uv1_offset and
			result.roughness == original.roughness and result.metallic == original.metallic, "material factors"):
		return false
	var sizes := {BASE: Vector2i(2048, 17), ORM: Vector2i(1023, 127), NORMAL: Vector2i(8, 512), LIGHT: Vector2i(256, 1)}
	var bytes := 0
	for slot in sizes:
		var copy := result.get_texture(slot)
		if not _check(copy != original.get_texture(slot) and copy.get_image().get_size() == sizes[slot] and
				copy.get_image().has_mipmaps(), "size and mips"):
			return false
		bytes += copy.get_image().get_data_size()
	var colour := result.get_texture(BASE).get_image()
	if not _check(colour.get_pixel(0, 0) == Color.RED and colour.get_pixel(2047, 16) == Color.GREEN and
			not original.get_texture(BASE).get_image().has_mipmaps(), "orientation and source"):
		return false
	if not _check(result.get_texture(ORM) == result.get_texture(BaseMaterial3D.TEXTURE_ROUGHNESS) and
			result.get_texture(ORM) == result.get_texture(BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION) and
			original.get_texture(ORM).get_image().get_data() == orm, "channel reuse and original chain"):
		return false
	if not _check(bytes == trial.retained and trial.build(original, bytes) != null, "inclusive limit"):
		return false
	for bad in [0, -1, bytes - 1, Maps.BUDGET + 1]:
		if not _reject(trial, original, bad):
			return false
	return true


func _reject(trial: Maps, mat: StandardMaterial3D, budget := Maps.BUDGET) -> bool:
	if not _check(trial.build(mat, budget) == null and not trial.maps and not trial.retained and
			not trial.smaller, "reject and clear counters"):
		return false
	rejected += 1
	return true


func _faults(original: StandardMaterial3D, trial: Maps) -> bool:
	if not _reject(trial, null) or not _reject(trial, StandardMaterial3D.new()):
		return false
	var bad := original.duplicate(false) as StandardMaterial3D
	bad.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if not _reject(trial, bad):
		return false
	for texture in [original.get_texture(ORM), original.get_texture(LIGHT),
			_image(Vector2i.ONE, Image.FORMAT_L8, Color.WHITE),
			_image(Vector2i(2, 2049), Image.FORMAT_RGB8, Color.WHITE)]:
		bad = original.duplicate(false) as StandardMaterial3D
		bad.set_texture(NORMAL, texture)
		if not _reject(trial, bad):
			return false
	bad = original.duplicate(false) as StandardMaterial3D
	bad.set_texture(BaseMaterial3D.TEXTURE_RIM, _image(Vector2i.ONE, Image.FORMAT_RGB8, Color.WHITE))
	if not _reject(trial, bad):
		return false
	var single := StandardMaterial3D.new()
	single.set_texture(BASE, _image(Vector2i.ONE, Image.FORMAT_RGB8, Color.WHITE))
	return _check(trial.build(single) != null and trial.maps == 1 and trial.retained == 3, "one pixel")


func _run() -> void:
	var mat := _fixture()
	var trial := Maps.new()
	var ok := _verify(mat, trial) and _faults(mat, trial)
	if ok:
		print("PASS wardrobe maps | checks=", checks, " rejected=", rejected)
	quit(0 if ok else 1)
