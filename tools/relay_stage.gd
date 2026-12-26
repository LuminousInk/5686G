extends RefCounted

# Separate QA swatches keep V0 intake independent of world dressing and splat rules.
const BASE := "res://archive/v0/"


func surface(id: String, span: float, period: float) -> StandardMaterial3D:
	var maps := {}
	for suffix in ["Diffuse.webp","nor_gl.png","arm.png","Displacement.jpg"]:
		var path: String = BASE+id+"_"+suffix
		var texture := load(path) as Texture2D
		if not texture or texture.get_size()!=Vector2(2048,2048):
			return null
		var image := texture.get_image()
		if not image or not image.is_compressed() or not image.has_mipmaps():
			push_error("Expected VRAM-compressed mip chain for "+path)
			return null
		print(path," GPU format ",image.get_format())
		maps[suffix] = texture
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = maps["Diffuse.webp"]
	mat.normal_enabled = true
	mat.normal_texture = maps["nor_gl.png"]
	mat.ao_enabled = true
	mat.ao_texture = maps["arm.png"]
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.roughness_texture = maps["arm.png"]
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.metallic_texture = maps["arm.png"]
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.metallic = 1.0
	mat.heightmap_enabled = true
	mat.heightmap_texture = maps["Displacement.jpg"]
	mat.heightmap_scale = .5
	mat.uv1_scale = Vector3(span/period,span/period,1)
	return mat


func setup(root: Node, camera: Camera3D) -> bool:
	var stage := Node3D.new()
	root.add_child(stage)
	stage.position = camera.position+Vector3.UP*45
	for spec in [["dry_ground_01",4.0,-2.0],["road_damaged_clean",2.2,2.0],["corrugated_iron",1.1,0.0]]:
		var panel := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(4,4)
		panel.mesh = plane
		panel.material_override = surface(spec[0],4,spec[1])
		if not panel.material_override:
			return false
		stage.add_child(panel)
		panel.position.x = spec[2]
		if spec[2]==0.0:
			panel.rotation.x = PI/2
			panel.position = Vector3(0,2,-1.3)
	var scene := load(BASE+"painted_wooden_bench.glb") as PackedScene
	if not scene:
		return false
	var bench := scene.instantiate() as Node3D
	stage.add_child(bench)
	var count := 0
	for part in bench.find_children("*","MeshInstance3D",true,false):
		count += part.mesh.get_faces().size()/3
	if count != 630:
		push_error("Unexpected native bench triangles: "+str(count))
		return false
	camera.fov = 48
	camera.position = stage.position+Vector3(.42,1.23,2.15)
	camera.look_at(stage.position+Vector3.UP*.42)
	print("V0 native relay ready: 630 bench triangles, 12 PBR maps")
	return true
