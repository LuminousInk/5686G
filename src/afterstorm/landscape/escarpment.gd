extends RefCounted

# Section at the original baked sites. A soil apron runs out from two beds
# of sandstone. The thin resistant cap overhangs the softer upper bed.
# Each row is relative height, lateral extent, indirect visibility.
const LEDGES := [[-.12,1.04,.77],[.16,.96,.86],[.34,.825,.91],[.43,.73,.53],[.585,.715,.95],
	[.61,.66,.94],[.718,.59,.63],[.745,.62,.88],[.86,.569,.76],[.913,.547,.49],
	[.935,.558,.75],[.983,.54,1.],[1.,.42,1.]]
const FOOTHILL := [[-.12,1.05,.70],[.21,.96,.88],[.51,.738,.81],[.61,.66,.66],[.732,.606,.93],
	[.82,.471,.81],[.96,.283,.96],[1.,.153,1.]]


static func build(source: Mesh) -> MeshInstance3D:
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var noise := FastNoiseLite.new()
	noise.seed = 6581
	noise.frequency = .085
	noise.fractal_octaves = 4
	var count := 0
	var faces: Array[Transform3D] = []
	var choice := RandomNumberGenerator.new()
	var sites := YardLand.lumps(source)
	for site in sites.size():
		var box: AABB = sites[site]
		choice.seed = 92543 + 113 * site
		var centre: Vector3 = box.get_center().slide(Vector3.UP)
		var half: Vector3 = box.size * .5
		var top: float = box.end.y
		var low := top <= 8.2
		var profile := FOOTHILL if low else LEDGES
		var steps := clampi(roundi(.96 * (half.x + half.z) + .60 * top),18,39)
		if top > 17.:
			steps += 5
		var first := count
		var angle := choice.randf_range(-.37,.37)
		var lean := Vector3(cos(angle),0.,sin(angle)) * choice.randf_range(-.09,.09) * half
		if low:
			lean *= 2.85
		var inward := -centre.normalized()
		if top > 11.5:
			cut(faces, centre, half, top, inward.rotated(Vector3.UP, angle), choice)
		var toward := atan2(inward.z,inward.x)
		# Concentrate sections on the side visible from the depot. The back
		# of each hill uses wider wedges, with a continuous transition.
		for i in steps:
			var arc := TAU * i / steps + angle
			var a := toward + arc - .31 * sin(arc)
			var side := Vector3(cos(a), 0., sin(a))
			var toe := centre + side * half
			var swell := noise.get_noise_2d(toe.x, toe.z)
			var slot := absf(noise.get_noise_2d(toe.x * 2.41, toe.z * 2.41))
			# Erosion cuts persist between ledges. Rim displacement declines
			# toward the summit, retaining a readable horizontal skyline.
			var channel := 1. - smoothstep(.0,.203,slot)
			var breadth := 1. + .23 * swell - .184 * channel
			var dip := .029 * swell - .023 * channel
			if low:
				var fold := cos(2. * a + centre.z * .27)
				dip += .065 * sin(a + centre.x * .26) + .055 * fold
				dip += .040 * swell - .022 * channel
				breadth += .0551 * sin(2. * a + centre.z * .27)
			for row in profile:
				var h: float = row[0]
				var width: float = row[1] * breadth
				if low:
					width *= 1. + .0722 * sin(centre.x * .79) * h - .057 * h * h
				var point := centre + side * half * width + lean * h
				point.y = (h + dip) * top
				var bed := noise.get_noise_3dv(point * 1.33)
				var scree := noise.get_noise_3dv(point * 4.9)
				point.y += top * lerpf(.102,.017,smoothstep(.31,.91,h)) * bed
				point += side * (.51 * scree + .71 * bed)
				stone.set_uv(Vector2(row[2], channel))
				stone.add_vertex(point)
				count += 1
		var rows := profile.size()
		for i in steps:
			var start := first + i * rows
			var next := first + ((i + 1) % steps) * rows
			for j in rows - 1:
				var a := start + j
				var b := next + j
				for n in [a, b, a + 1, b, b + 1, a + 1]:
					stone.add_index(n)
		# Fan around a single summit point to avoid long sliver triangles.
		stone.set_uv(Vector2(1.,0.))
		stone.add_vertex(centre + Vector3.UP * top + lean)
		for i in steps:
			for j in [count, first + (i + 1) * rows - 1, first + ((i + 1) % steps + 1) * rows - 1]:
				stone.add_index(j)
		count += 1
	stone.generate_normals()
	var result := MeshInstance3D.new()
	result.name = "Limestone"
	result.mesh = stone.commit()
	var paint := ShaderMaterial.new()
	paint.shader = preload("strata.gdshader")
	paint.set_shader_parameter("rock", preload("res://world/materials/rock023_alb_ht.webp"))
	paint.set_shader_parameter("relief", preload("res://world/materials/rock023_nrm_rgh.webp"))
	paint.set_shader_parameter("wash", preload("res://world/materials/wash.png"))
	result.material_override = paint
	result.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	result.add_child(cuts(faces))
	return result


# The scan lies along local X, with positive Z projecting toward the yard.
# Sink the shoulders into each buttress and vary its aspect with wall height.
static func cut(faces: Array[Transform3D], centre: Vector3, half: Vector3, top: float,
		inward: Vector3, choice: RandomNumberGenerator) -> void:
	var tangent := Vector3.UP.cross(inward)
	var wall := Basis(tangent, Vector3.UP, inward).rotated(Vector3.UP, choice.randf_range(-.13,.13))
	var foot := centre + inward * half * .561
	foot.y = top * .28
	var width := choice.randf_range(.232,.315)
	var height := choice.randf_range(.147,.16)
	var size := Vector3(half.x * width, top * height, half.z * .17)
	faces.append(Transform3D(wall.scaled_local(size), foot))


static func cuts(faces: Array[Transform3D]) -> MultiMeshInstance3D:
	var source := preload("maps/ledge.glb").instantiate()
	var stone := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.mesh = stone.mesh
	field.instance_count = faces.size()
	for i in faces.size():
		field.set_instance_transform(i, faces[i])
	source.free()
	var paint := ShaderMaterial.new()
	paint.shader = preload("ledge.gdshader")
	paint.set_shader_parameter("rock", preload("maps/rock_face_01_diff_1k.jpg"))
	paint.set_shader_parameter("relief", preload("maps/rock_face_01_nor_gl_1k.jpg"))
	paint.set_shader_parameter("arm", preload("maps/rock_face_01_arm_1k.jpg"))
	paint.set_shader_parameter("wash", preload("res://world/materials/wash.png"))
	var ledges := MultiMeshInstance3D.new()
	ledges.name = "RockFaces"
	ledges.multimesh = field
	ledges.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ledges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ledges.material_override = paint
	return ledges
