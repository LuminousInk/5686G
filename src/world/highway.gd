extends RoadLane

# Road Generator lane spline, streamed as continuous custom pavement ribbons.
var samples := PackedVector3Array()
var mask := ProtonScatterPathShape.new()
var half: float
var asphalt := StandardMaterial3D.new()


func build(points: Array, width: float, relief = null) -> void:
	half = width/2
	curve = Curve3D.new()
	curve.bake_interval = 4
	for pair in points:
		samples.append(Vector3(pair[0],0,pair[1]))
	for i in samples.size():
		var p := samples[i]
		var prev := samples[maxi(0,i-1)]
		var after := samples[mini(i+1,samples.size()-1)]
		var tangent := prev.direction_to(after)
		if i==1 and p.z==prev.z:
			tangent = Vector3.RIGHT
		if (i>0 and prev.x==p.x) or (i+1<samples.size() and p.x==after.x):
			tangent = Vector3.FORWARD if after.z<prev.z else Vector3.BACK
		curve.add_point(p,-tangent*p.distance_to(prev)/3,tangent*p.distance_to(after)/3)
	mask.closed = false
	mask.thickness = width+10
	mask.curve = curve
	asphalt.vertex_color_use_as_albedo = true
	asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	asphalt.roughness = .93
	samples = curve.get_baked_points()
	if relief:
		for i in samples.size():
			var point := samples[i]
			point.y = relief.grade(point.x,point.z)
			samples[i] = point


# Sample by longitudinal station. Nearest to x=0 drifts on oblique road segments.
func at_north(metres: float) -> Vector3:
	var low := 0
	var high := samples.size()-1
	while high-low>1:
		var mid := (low+high)/2
		if -samples[mid].z<metres:
			low = mid
		else:
			high = mid
	var a := samples[low]
	var b := samples[high]
	return a.lerp(b,clampf(inverse_lerp(a.z,b.z,-metres),0,1)) if a.z!=b.z else a


func ribbon(st: SurfaceTool, a: Vector3, b: Vector3, right: Vector3, next: Vector3, x: float, y: float, paint: Color, lift: float) -> void:
	for v in [a+right*x,b+next*x,a+right*y,a+right*y,b+next*x,b+next*y]:
		st.set_color(paint)
		st.set_normal(Vector3.UP)
		st.add_vertex(v+Vector3.UP*lift)


func section(parent: Node3D, cell: int, span: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var right := samples[0].direction_to(samples[1]).cross(Vector3.UP)
	var level := .032 if half>6 else .024
	for i in range(samples.size()-1):
		var a := samples[i]
		var b := samples[i+1]
		var next := a.direction_to(samples[mini(i+2,samples.size()-1)]).cross(Vector3.UP)
		if floori(-a.z/span)==cell:
			var h := half
			ribbon(st,a,b,right,next,-h,h,Color("514d49"),level)
			for v in [a-right*h,b-next*h,a+right*h,a+right*h,b-next*h,b+next*h]:
				faces.append(v+Vector3.UP*level)
			for side in [-1,1]:
				var edge: float = (h-.8)*side
				ribbon(st,a,b,right,next,edge-.09,edge+.09,Color("ded4af"),level+.009)
				var stripe: float = .18*side
				ribbon(st,a,b,right,next,stripe-.07,stripe+.07,Color("d9a53c"),level+.009)
				if h>6 and i%3==0:
					ribbon(st,a,b,right,next,side*3.7-.09,side*3.7+.09,Color("ede0bf"),level+.009)
		right = next
	if faces.is_empty():
		return
	var surface := StaticBody3D.new()
	surface.name = name+"Pavement"
	parent.add_child(surface)
	var strip := MeshInstance3D.new()
	strip.mesh = st.commit()
	strip.material_override = asphalt
	surface.add_child(strip)
	var collider := CollisionShape3D.new()
	var collision := ConcavePolygonShape3D.new()
	collision.backface_collision = true
	collision.set_faces(faces)
	collider.shape = collision
	surface.add_child(collider)
