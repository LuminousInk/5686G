extends RefCounted
## One small, reproducible RGBA field and two meshes per review. Share this
## object between independent wearers. No files, time uniforms or global RNG.

const FIELD := 32
var eddies: ImageTexture3D
var volume: BoxMesh
var fleck: SphereMesh


func prepare() -> bool:
	if eddies:
		return true
	var images: Array[Image] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 89137
	for z in FIELD:
		var pixels := PackedByteArray()
		pixels.resize(FIELD * FIELD * 4)
		for i in FIELD * FIELD:
			pixels.encode_u32(i * 4, rng.randi())
		images.append(Image.create_from_data(FIELD, FIELD, false, Image.FORMAT_RGBA8, pixels))
	var texture := ImageTexture3D.new()
	var result := texture.create(Image.FORMAT_RGBA8, FIELD, FIELD, FIELD, false, images)
	if result != OK:
		return false
	eddies = texture
	volume = BoxMesh.new()
	volume.size = Vector3.ONE
	var metal := StandardMaterial3D.new()
	metal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	metal.albedo_color = Color(0.98, 0.41, 0.02)
	metal.emission_enabled = true
	metal.emission = Color(1.0, 0.31, 0.008)
	metal.emission_energy_multiplier = 3.0
	fleck = SphereMesh.new()
	fleck.radial_segments = 5
	fleck.rings = 1
	fleck.material = metal
	return true
