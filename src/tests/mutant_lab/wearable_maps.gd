extends RefCounted
## Build one private garment material. The ordinary import and all fitted
## geometry, actor textures and equipment are outside this texture budget.

const Source = preload("res://tests/mutant_lab/wearable_source.gd")
const BUDGET := 32 * 1024 * 1024
const PACKED := [BaseMaterial3D.TEXTURE_METALLIC, BaseMaterial3D.TEXTURE_ROUGHNESS,
		BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION]

var maps := 0
var smaller := 0
var retained := 0


static func limit(slot: int) -> int:
	if slot == BaseMaterial3D.TEXTURE_ALBEDO:
		return Source.MAX_EDGE
	if slot in PACKED:
		return 1024
	if slot in [BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_EMISSION]:
		return 512
	return 0


static func _copy(texture: Texture2D, slot: int) -> Image:
	var input := texture.get_image()
	var edge := limit(slot)
	if not edge or not input or input.is_empty() or input.get_format() not in [Image.FORMAT_RGB8, Image.FORMAT_RGBA8]:
		return null
	var size := input.get_size()
	if size != Vector2i(texture.get_width(), texture.get_height()) or maxi(size.x, size.y) > Source.MAX_EDGE:
		return null
	var image := input.duplicate() as Image
	if image.has_mipmaps():
		image.clear_mipmaps()
	if size == Vector2i.ONE:
		return image
	if image.generate_mipmaps(slot == BaseMaterial3D.TEXTURE_NORMAL) != OK:
		return null
	# Retain a suffix of the native chain. This keeps the same UV origin,
	# channel order and minification samples for every remaining level.
	var skip := 0
	while maxi(size.x, size.y) > edge:
		size = Vector2i(maxi(1, size.x >> 1), maxi(1, size.y >> 1))
		skip += 1
	if skip == 0:
		return image
	if skip > image.get_mipmap_count():
		return null
	var pixels := image.get_data().slice(image.get_mipmap_offset(skip))
	return Image.create_from_data(size.x, size.y, true, image.get_format(), pixels)


func build(original: StandardMaterial3D, budget := BUDGET) -> StandardMaterial3D:
	maps = 0
	smaller = 0
	retained = 0
	if not original or original.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or budget <= 0 or budget > BUDGET:
		return null
	var result := original.duplicate(false) as StandardMaterial3D
	var copies := {}
	var roles := {}
	var bytes := 0
	var changes := 0
	for slot in BaseMaterial3D.TEXTURE_MAX:
		var texture := original.get_texture(slot)
		if not texture:
			continue
		# An ORM image can drive up to three slots. A normal cannot share
		# data with another role since its mip vectors need renormalization.
		var role := BaseMaterial3D.TEXTURE_METALLIC if slot in PACKED else slot
		if roles.has(texture) and roles[texture] != role:
			return null
		if not copies.has(texture):
			var image := _copy(texture, slot)
			if not image:
				return null
			bytes += image.get_data_size()
			if bytes > budget:
				return null
			changes += int(image.get_width() != texture.get_width() or image.get_height() != texture.get_height())
			copies[texture] = ImageTexture.create_from_image(image)
			if not copies[texture]:
				return null
			roles[texture] = role
		result.set_texture(slot, copies[texture])
	if copies.is_empty() or copies.size() > 4:
		return null
	result.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	maps = copies.size()
	smaller = changes
	retained = bytes
	return result
