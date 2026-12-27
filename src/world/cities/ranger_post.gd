extends RefCounted

# Hang the Rangers' own salvage from the existing south pediment. All
# brackets stand above the walking routes, and belong to the dome slot.
const Capitol = preload("res://world/cities/capitol.gd")
const GOLD := "f9cb83"
const IRON := "30312f"
const VERDIGRIS := "365454"
const BRASS := "bb894d"
const STAFF := "80513b"


static func facade(home: MeshInstance3D) -> void:
	var source := home.mesh.surface_get_material(0) as BaseMaterial3D
	if not source or not source.albedo_texture or not source.normal_enabled:
		return
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://world/cities/granite.gdshader")
	surface.set_shader_parameter("sandstone",source.albedo_texture)
	surface.set_shader_parameter("relief",source.normal_texture)
	surface.set_shader_parameter("packed",source.get_texture(BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION))
	surface.set_shader_parameter("stains",preload("res://world/materials/dirty_concrete_height.webp"))
	surface.set_shader_parameter("flaking",preload("res://world/materials/damaged_plaster_height.webp"))
	home.material_override = surface


static func insignia(art,root: Node3D) -> void:
	var mark := Capitol.new()
	mark.art = art
	var text := Vector3(0,6.93,16.58)
	art.place("steel",text,Vector3(10.92,1.13,.24),VERDIGRIS)
	for side: float in [-1.,1.]:
		art.place("steel",text+Vector3(0,.54*side,.14),Vector3(11.1,.066,.052),BRASS)
		art.place("steel",text+Vector3(5.37*side,0,.14),Vector3(.055,1.14,.052),BRASS)
		for x: float in [1.,3.8,5.11]:
			art.place("steel",text+Vector3(side*x,-.035,-.85),Vector3(.124,.17,1.71),STAFF)
			for y: float in [-.415,.415]:
				art.place("round",text+Vector3(side*x,y,.122),Vector3.ONE*.082,BRASS)
		art.place("steel",Vector3(side*.39,8.1,16.1),Vector3(.123,3.12,.11),IRON)
		art.place("steel",Vector3(side*.39,8.46,15.41),Vector3(.122,.163,1.47),IRON)
		art.place("steel",Vector3(side*4.36,6.48,15.91),Vector3(.1,.18,1.13),STAFF)
		art.place("steel",Vector3(side*4.36,6.37,16.37),Vector3(1.83,.133,.131),BRASS)
		bunting(root,side)
	var seal := Vector3(0,8.63,16.305)
	var mount := Basis(Vector3.RIGHT,PI*.5)
	for disk in [[1.194,-.028,IRON],[1.126,.065,BRASS],[1.062,.12,VERDIGRIS]]:
		art.place("drum",seal+Vector3.BACK*disk[1],Vector3(2.*disk[0],.105,2.*disk[0]),disk[2],mount)
	mark.star(seal+Vector3.BACK*.205,1.058)
	art.labels.append([text+Vector3.BACK*.15,.00835,83,Color(GOLD),"T E X A S     R A N G E R S"])


static func bunting(root: Node3D,side: float) -> void:
	var banner := MeshInstance3D.new()
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(1.62,4.58)
	cloth.subdivide_width = 24
	cloth.subdivide_depth = 21
	var fabric := ShaderMaterial.new()
	fabric.shader = preload("res://world/cities/pennant.gdshader")
	fabric.set_shader_parameter("weather",preload("res://world/materials/dirty_concrete_height.webp"))
	fabric.set_shader_parameter("side",side)
	banner.name = "WestStandard" if side<0. else "EastStandard"
	banner.mesh = cloth
	banner.material_override = fabric
	banner.position = Vector3(4.36*side,4.06,16.41)
	banner.visibility_range_end = 222.
	banner.visibility_range_end_margin = 18.
	banner.extra_cull_margin = .6
	root.add_child(banner)
