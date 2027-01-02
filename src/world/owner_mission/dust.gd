extends RefCounted

# Short fans of wash gravel and windblown grass gather along fences,
# loading bays and stones. A second stream avoids changing the shop layout.
const Batch = preload("res://world/owner_mission/batch.gd")
const Stone = preload("res://world/owner_mission/rocks.gd")
var gravel := Batch.new()
var tufts := Batch.new()
var marks: SurfaceTool
var rng := RandomNumberGenerator.new()
static var tracks: ShaderMaterial
static var straw: ShaderMaterial


func gather(s,x: float,z: float,r: float,count: int) -> void:
	if gravel.poses.is_empty():
		rng.seed = s.body.name.hash()+83279
		gravel.template = Stone.build(rng.randi_range(0,5),true)
	for i in count:
		var theta := rng.randf()*TAU
		var delta := Vector2.from_angle(theta)*rng.randf_range(.36,r)
		var p: Vector3 = s.at(x+delta.x,z+delta.y)
		var w := rng.randf_range(.021,.114)
		if i%9==0:
			w *= 1.81
		var scale := Vector3(w,w*rng.randf_range(.22,.72),w*rng.randf_range(.39,1.61))
		var basis := Basis(Vector3.UP,theta)*Basis(Vector3.RIGHT,rng.randf_range(-.22,.22))
		gravel.add(Transform3D(basis.scaled_local(scale),p),Color("c9bca6")*rng.randf_range(.76,1.18))
		if i%8!=3 or s.datum.z < -6050.:
			continue
		for j in rng.randi_range(4,9):
			var center := p+Vector3(rng.randfn(0,.27),-.014,rng.randfn(0,.251))
			center.y = s.at(center.x,center.z).y-.029
			var width := rng.randf_range(.101,.248)
			var wing := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*width
			var tip := Vector3(rng.randfn(.03,.103),rng.randf_range(.198,.545),rng.randfn(0,.144))
			tufts.blade(center-wing,center+wing,center+tip,Color("c49f69")*rng.randf_range(.656,1.1))


func park(s,x: float,z: float,angle: float,gauge: float,width: float,reach: float) -> void:
	var ahead := Vector2(sin(angle),cos(angle))
	var axis := Vector2(ahead.y,-ahead.x)
	var origin := Vector2(x,z)
	gather(s,x,z,2.35,21)
	if not marks:
		marks = SurfaceTool.new()
		marks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curve := rng.randf_range(-1.61,1.615)
	var cuts := ceili(reach/.365)
	for side: float in [-1.,1.]:
		var phase := rng.randf()*1.941
		for j in range(cuts+1):
			var t := float(j)/cuts
			var d := reach*t
			var point := origin+ahead*(d-2.442)+axis*(gauge*side+curve*t*t*t)
			for edge: float in [-1.,1.]:
				var p := point+axis*width*edge*.5
				marks.set_normal(Vector3.UP)
				marks.set_uv(Vector2(edge,d+phase))
				marks.set_uv2(Vector2(t,0.))
				marks.add_vertex(s.at(p.x,p.y)+Vector3.UP*.026)
	# Indices are built once, after the last pair of strips.
	segments.append(cuts)


var segments := PackedInt32Array()


func finish(parent: Node3D) -> void:
	if not gravel.poses.is_empty():
		gravel.publish(parent,"WashGravel",Stone.material(),57.)
	if not tufts.poses.is_empty():
		if not straw:
			straw = ShaderMaterial.new()
			straw.shader = preload("res://world/owner_mission/scrub.gdshader")
		tufts.publish(parent,"Prairie",straw)
	if not marks:
		return
	var vertex := 0
	for cuts: int in segments:
		for side in 2:
			for j in cuts:
				for i in [0,1,3,3,2,0]:
					marks.add_index(vertex+i)
				vertex += 2
			vertex += 2
	if not tracks:
		tracks = ShaderMaterial.new()
		tracks.shader = preload("res://world/population/ruts.gdshader")
		tracks.set_shader_parameter("grit",preload("res://world/materials/ground037_alb_ht.webp"))
		tracks.set_shader_parameter("chips",preload("res://world/materials/dry_ground_rocks_height.webp"))
	var ruts := MeshInstance3D.new()
	ruts.name = "TireTracks"
	ruts.mesh = marks.commit()
	ruts.material_override = tracks
	ruts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ruts.visibility_range_end = 59.
	parent.add_child(ruts)
