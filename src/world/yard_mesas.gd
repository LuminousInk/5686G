class_name YardMesas
extends RefCounted

# The edge of the Hill Country, worn into one piece of land: long rounded ridges that run into each other, draws washed
# down between them, and here and there a broken shelf of limestone showing through the grass.
# Raids come over the rise at 101 metres straight out of each gate, so those three lanes stay open.
# X, Z, half length, half width, heading, height.
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const HILLS := [
	[-52,-128,52,30,10,17],[-18,-112,24,17,-22,8],[14,-138,46,28,-8,14],[58,-120,34,24,20,19],[88,-138,34,26,-30,15],
	[-128,-66,42,34,28,18],[-112,-34,20,15,-10,8],[-158,-18,30,24,8,13],[-168,34,26,26,0,12],[-136,58,36,28,20,16],[-118,96,30,24,-36,11],[-104,134,42,30,-24,14],
	[122,-62,28,30,6,15],[108,-34,14,13,30,6],[80,126,38,22,-12,12],[52,134,24,20,18,8],[136,-176,52,30,24,20],[282,-40,34,70,8,22],
	[-30,-57,17,8,6,3.0],[-8,-60,14,9,-12,3.8],[20,-59,18,8,8,3.2],[44,-55,12,8,-20,2.4],[84,62,22,16,20,3.2]]
# Heights the hard beds come out at, and how thick each shelf is.
const SHELVES := [[4.6,1.0],[9.4,1.5],[13.6,2.1]]
const STEP := 2.5
const LOW := Vector2(-222,-232)
const COLS := 226
const ROWS := 166
static var field := PackedFloat32Array()
static var meshes: Array[ArrayMesh] = []


static func ready() -> bool:
	return Landscape.has_texture("res://archive/canyon/cliff_color.webp") and Landscape.has_texture("res://archive/canyon/cliff_normal.webp")


static func noise(seed: int, frequency: float, octaves := 1) -> FastNoiseLite:
	var made := FastNoiseLite.new()
	made.seed = seed
	made.frequency = frequency
	made.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves>1 else FastNoiseLite.FRACTAL_NONE
	made.fractal_octaves = octaves
	return made


static func survey() -> void:
	if not field.is_empty():
		return
	field.resize(COLS*ROWS)
	var bend := noise(3,.017,2)
	var wash := noise(11,.030,2)
	var rough := noise(19,.085,3)
	var shows := noise(27,.022,2)
	for row in ROWS:
		for col in COLS:
			var at := LOW+Vector2(col,row)*STEP
			var warped := at+Vector2(bend.get_noise_2dv(at),bend.get_noise_2dv(at+Vector2(311,97)))*17.0
			var left := 1.0
			var high := 0.0
			for hill in HILLS:
				var small: bool = hill[5]<5
				var here := ((at if small else warped)-Vector2(hill[0],hill[1])).rotated(deg_to_rad(hill[4]))
				var u := Vector2(here.x/hill[2],here.y/hill[3]).length()/1.42
				if u<1:
					# Round on top, longest in the lower slope.
					var part: float = hill[5]*pow(1-u*u,2.4 if small else 1.7)
					high = maxf(high,part)+minf(high,part)*.45
					left *= u
			if high<=0:
				continue
			# Draws: deepest halfway down, gone at the crest and the foot.
			var share := clampf(high/16.0,0,1)
			var cut := 1-smoothstep(.0,.36,absf(wash.get_noise_2dv(at)))
			high *= 1-.30*cut*smoothstep(.04,.3,share)*(1-.6*smoothstep(.7,1.0,share))
			high += rough.get_noise_2dv(at)*minf(high*.16,1.3)
			# The beds dip a little, and only show where the soil has gone.
			for shelf in SHELVES:
				var level: float = shelf[0]+at.x*.012-at.y*.008+bend.get_noise_2dv(at*1.7)*1.6
				var t: float = (high-level)/shelf[1]
				if absf(t)<1:
					var bare := smoothstep(.02,.30,shows.get_noise_2dv(at+Vector2(shelf[0]*37,0)))
					high = level+shelf[1]*lerpf(t,smoothstep(-.34,.34,t)*2-1,bare*.92)
			# Nothing rises in the lanes the raids use.
			var lane := smoothstep(5,15,absf(at.y)) if at.x>-116 and at.x<116 else 1.0
			if at.y>0 and at.y<112:
				lane = minf(lane,smoothstep(6,16,absf(at.x)))
			field[row*COLS+col] = maxf(high*lane,0)


# How far the hills stand above the surveyed ground at one spot.
static func rise(at: Vector2) -> float:
	survey()
	var u := (at-LOW)/STEP
	var x := floori(u.x)
	var y := floori(u.y)
	if x<0 or y<0 or x>=COLS-1 or y>=ROWS-1:
		return 0.0
	var i := y*COLS+x
	return lerpf(lerpf(field[i],field[i+1],u.x-x),lerpf(field[i+COLS],field[i+COLS+1],u.x-x),u.y-y)


static func slope(at: Vector2) -> Vector2:
	return Vector2(rise(at+Vector2(1.5,0))-rise(at-Vector2(1.5,0)),rise(at+Vector2(0,1.5))-rise(at-Vector2(0,1.5)))/3.0


static func covers(at: Vector2) -> bool:
	return rise(at)>.5


static func build(root: Node3D, ground: Callable, hybrid) -> void:
	survey()
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://world/yard_mesa.gdshader")
	hybrid.earth(stone)
	stone.set_shader_parameter("marks",hybrid.soil().get_shader_parameter("marks"))
	stone.set_shader_parameter("cliff",Landscape.load_texture("res://archive/canyon/cliff_color.webp"))
	stone.set_shader_parameter("cliff_normal",Landscape.load_texture("res://archive/canyon/cliff_normal.webp"))
	if meshes.is_empty():
		for side in 6:
			meshes.append(cut(side%3*COLS/3,side/3*ROWS/2,(side%3+1)*COLS/3,(side/3+1)*ROWS/2,ground))
	var body := StaticBody3D.new()
	body.name = "Hills"
	root.add_child(body)
	for mesh in meshes:
		var view := MeshInstance3D.new()
		view.mesh = mesh
		view.material_override = stone
		view.layers |= Visuals.BOUNCED
		view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		body.add_child(view)
		var hit := CollisionShape3D.new()
		hit.shape = mesh.create_trimesh_shape()
		body.add_child(hit)


static func cut(x0: int, y0: int, x1: int, y1: int, ground: Callable) -> ArrayMesh:
	var spots := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	# How far up off the flat, so the grass can come in gradually.
	var tint := PackedColorArray()
	var numbers := {}
	for y in range(y0,mini(y1,ROWS-1)):
		for x in range(x0,mini(x1,COLS-1)):
			var i := y*COLS+x
			if maxf(maxf(field[i],field[i+1]),maxf(field[i+COLS],field[i+COLS+1]))<=.02:
				continue
			for k in [i,i+1,i+COLS,i+COLS+1]:
				if numbers.has(k):
					continue
				numbers[k] = spots.size()
				var at := LOW+Vector2(k%COLS,k/COLS)*STEP
				# The hem goes under the soil it stands on.
				spots.append(Vector3(at.x,ground.call(at.x,at.y)+field[k]-.35*(1-smoothstep(0,.6,field[k])),at.y))
				tint.append(Color(clampf(field[k]/3.5,0,1),0,0))
				var lean := slope(at)
				normals.append(Vector3(-lean.x,1,-lean.y).normalized())
			var a: int = numbers[i]
			var b: int = numbers[i+1]
			var c: int = numbers[i+COLS]
			var d: int = numbers[i+COLS+1]
			# Fold each square along its flatter diagonal, so shelves keep an even edge.
			if absf(spots[a].y-spots[d].y)<absf(spots[b].y-spots[c].y):
				order.append_array([a,b,d,a,d,c])
			else:
				order.append_array([a,b,c,b,d,c])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = spots
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = tint
	data[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return made


# The land from the graded yard out to the horizon, for as long as nobody has driven out and woken the real county.
static func floor(ground: Callable, soil: Material) -> MeshInstance3D:
	const SPOKES := 180
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [70.0,88.0,104.0,117.0,124.0,128.0]
	while rings[-1]<2400:
		rings.append(rings[-1]*1.06+2)
	var swell := noise(41,.0021,4)
	for r in rings.size():
		for s in SPOKES:
			var a := TAU*s/SPOKES
			# Square, like the yard it surrounds, easing to round further out.
			var way := Vector2(cos(a),sin(a))
			way *= lerpf(1/maxf(absf(way.x),absf(way.y)),1.0,smoothstep(130,420,float(rings[r])))
			var at: Vector2 = way*float(rings[r])
			# Blue hills one behind another, where the brush has run out.
			var far := smoothstep(640,1300,float(rings[r]))
			var y: float = ground.call(at.x,at.y)*(1-far)-(1.6 if r==0 else .45 if r<4 else .0)
			y += far*maxf(swell.get_noise_2dv(at)+.12,-.05)*lerpf(60,150,smoothstep(900,2200,float(rings[r])))
			tool.add_vertex(Vector3(at.x,y,at.y))
	for r in rings.size()-1:
		for s in SPOKES:
			var a := r*SPOKES+s
			var b := r*SPOKES+(s+1)%SPOKES
			for i in [a,b,a+SPOKES,b,b+SPOKES,a+SPOKES]:
				tool.add_index(i)
	tool.generate_normals()
	var view := MeshInstance3D.new()
	view.name = "Valley"
	view.mesh = tool.commit()
	view.material_override = soil
	view.layers |= Visuals.BOUNCED
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view
