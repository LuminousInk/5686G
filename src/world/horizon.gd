extends MeshInstance3D

# A distant non-playable skyline. The two ridges sit behind the streamed terrain.
const SEGMENTS := 1700
const PROFILE := [0.0,.22,.39,.48,.6,.71,.79,.84,.9,.96,1.0]


func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for belt in 2:
		var noise := FastNoiseLite.new()
		noise.seed = 776+belt
		noise.frequency = .0031
		noise.fractal_octaves = 5
		var previous := PackedVector3Array()
		for i in SEGMENTS+1:
			var angle := (i%SEGMENTS)*TAU/SEGMENTS
			var radial := Vector3(cos(angle),0,sin(angle))
			var at := radial*(1100+400*belt)
			var n := noise.get_noise_2d(at.x,at.z)
			var notch := noise.get_noise_2d(at.x*5.,at.z*5.)
			var crest := smoothstep(-.37,.42,n)
			var elevation := (272+crest*167+36*n+34*notch) if belt==0 else (89+crest*84+25*n+13*notch)
			var row := PackedVector3Array()
			for f: float in PROFILE:
				var erosion := noise.get_noise_2d(at.x*3+f*36,at.z*3-f*54)
				var apron := smoothstep(0,.71,f)*(.92+.21*erosion)
				var radius := (2850.0 if belt==0 else 1770.0)+apron*460+erosion*69
				var height := elevation*f+erosion*34+noise.get_noise_2d(at.x*14+f*96,at.z*14)*19
				if f==0:
					height = -310
				row.append(radial*radius+Vector3.UP*height)
			if i>0:
				for j in range(1,row.size()):
					for v in [previous[j-1],row[j-1],row[j],previous[j-1],row[j],previous[j]]:
						st.set_uv(Vector2(float(belt),v.y/elevation))
						st.add_vertex(v)
			previous = row
	mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/horizon.gdshader")
	mat.set_shader_parameter("rock",preload("res://world/materials/rock023_alb_ht.webp"))
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384
