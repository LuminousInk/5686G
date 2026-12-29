class_name TownStreets
extends RefCounted

# Draped carriageways, kerbs and pavements for a planned town.
const KERB := .14
const ROAD := Color("514d49")
const LINE := Color("d9a53c")
var relief
var origin: Vector3
var plan: Dictionary
var faces := PackedVector3Array()


func _init(owner_relief, depot: Vector3, town: Dictionary) -> void:
	relief = owner_relief
	origin = depot
	plan = town


# Matches the access road: pavement rises off the open ground beyond the yard's level pad.
func height(x: float, z: float) -> float:
	return relief.grade(x+origin.x,z+origin.z)+.18*smoothstep(90,116,maxf(absf(x),absf(z)))+.03


# A street's box in the yard's own metres, grown sideways.
func band(street: Dictionary, half: float) -> Rect2:
	var a := Vector2(street.from[0],street.from[1])
	var b := Vector2(street.to[0],street.to[1])
	var side := Vector2(half,0) if a.x==b.x else Vector2(0,half)
	return Rect2(a.min(b)-side,(a.max(b)-a.min(b))+side*2)


func corner(street: Dictionary, along: float, side: float, lift: float) -> Vector3:
	var x: float = street.from[0]+side if street.from[0]==street.to[0] else along
	var z: float = along if street.from[0]==street.to[0] else street.from[1]+side
	return Vector3(x,height(x,z)+lift,z)


func quad(st: SurfaceTool, points: Array, tint: Color, lane := Vector4.ZERO) -> void:
	var up: Vector3 = (points[2]-points[0]).cross(points[1]-points[0]).normalized()
	var order := [0,1,2,2,1,3]
	if up.y<-.01:
		order = [0,2,1,1,2,3]
		up = -up
	for i in order:
		if lane!=Vector4.ZERO:
			st.set_uv(Vector2(lane.x if i%2==0 else lane.y,lane.z if i<2 else lane.w))
		st.set_color(tint)
		st.set_normal(up)
		st.add_vertex(points[i])
		faces.append(points[i])


func strip(st: SurfaceTool, street: Dictionary, a: float, b: float, left: float, right: float, lift: float, tint: Color) -> void:
	quad(st,[corner(street,a,left,lift),corner(street,a,right,lift),corner(street,b,left,lift),corner(street,b,right,lift)],
		tint,Vector4(left,right,a,b) if lift==0 else Vector4.ZERO)


func cuts(street: Dictionary) -> Array:
	var axis := 1 if street.from[0]==street.to[0] else 0
	var low: float = minf(street.from[axis],street.to[axis])
	var high: float = maxf(street.from[axis],street.to[axis])
	var marks := [low,high]
	var at := low+4
	while at<high:
		marks.append(at)
		at += 4
	for other in plan.streets:
		for half in [other.half,other.half+other.walk]:
			var box := band(other,half)
			for edge in [box.position[axis],box.end[axis]]:
				if edge>low and edge<high:
					marks.append(edge)
	marks.sort()
	return marks


func open_ground(index: int, point: Vector3) -> bool:
	var flat := Vector2(point.x,point.z)
	for i in plan.streets.size():
		if i==index:
			continue
		var other: Dictionary = plan.streets[i]
		if band(other,other.half).has_point(flat) or (i>index and band(other,other.half+other.walk).has_point(flat)):
			return false
	return true


func build(parent: Node3D) -> void:
	var road := SurfaceTool.new()
	var walk := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	walk.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in plan.streets.size():
		var street: Dictionary = plan.streets[i]
		var marks := cuts(street)
		for k in range(marks.size()-1):
			var a: float = marks[k]
			var b: float = marks[k+1]
			if b-a<.02:
				continue
			if not street.get("walk_only",false):
				strip(road,street,a,b,-street.half,-.09,0,ROAD)
				strip(road,street,a,b,-.09,.09,0,LINE)
				strip(road,street,a,b,.09,street.half,0,ROAD)
			for side in [-1.0,1.0]:
				var inner: float = side*street.half
				var outer: float = side*(street.half+street.walk)
				if not open_ground(i,corner(street,(a+b)*.5,(inner+outer)*.5,0)):
					continue
				strip(walk,street,a,b,inner,outer,KERB,Color.WHITE)
				# Kerb faces on both edges, and at the ends where a street cuts across.
				for edge in [inner,outer]:
					quad(walk,[corner(street,a,edge,-.4),corner(street,b,edge,-.4),corner(street,a,edge,KERB),corner(street,b,edge,KERB)],Color("d8d2c8"))
				for end in [a,b]:
					quad(walk,[corner(street,end,inner,-.4),corner(street,end,outer,-.4),corner(street,end,inner,KERB),corner(street,end,outer,KERB)],Color("d8d2c8"))
	var tar := ShaderMaterial.new()
	tar.shader = preload("res://world/pavement.gdshader")
	tar.set_shader_parameter("wear",preload("res://world/materials/wash.png"))
	tar.set_shader_parameter("normal_tex",preload("res://rendering/materials/soil_normal.png"))
	preload("res://world/south/roads.gd").bind_deck(tar,"Temple",4.7)
	if tar.get_shader_parameter("road_deck"):
		tar.set_shader_parameter("flint",preload("res://rendering/materials/concrete_color.png"))
		tar.set_shader_parameter("chippings",preload("res://rendering/materials/concrete_normal.png"))
		tar.set_shader_parameter("earth",preload("res://rendering/materials/soil_color.png"))
	var slab := StandardMaterial3D.new()
	slab.albedo_texture = preload("res://rendering/materials/concrete_color.png")
	slab.albedo_color = Color("c9bda9")
	slab.normal_enabled = true
	slab.normal_texture = preload("res://rendering/materials/concrete_normal.png")
	slab.vertex_color_use_as_albedo = true
	slab.uv1_triplanar = true
	slab.uv1_world_triplanar = true
	slab.uv1_scale = Vector3.ONE*.3
	slab.roughness = .95
	slab.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := StaticBody3D.new()
	body.name = "Streets"
	parent.add_child(body)
	for pair in [[road,tar],[walk,slab]]:
		var part := MeshInstance3D.new()
		part.mesh = pair[0].commit()
		part.material_override = pair[1]
		part.layers |= Visuals.BOUNCED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(part)
	var hit := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	hit.shape = shape
	body.add_child(hit)
