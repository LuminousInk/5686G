extends RefCounted

# Local service roads only. Follow the terrain through both wheel paths.
# Reuse the same lane shader and winding as the intercity road network.
const Lane := preload("res://world/highway.gd")
const WIDTHS := [-4.3,-3.64,-3.53,-1.9,-.07,.07,1.9,3.53,3.64,4.3]
var path := PackedVector2Array()


func line(a: Vector2, b: Vector2) -> void:
	var count := ceili(a.distance_to(b)/1.5)
	for i in count:
		path.append(a.lerp(b,float(i)/count))


func turn(center: Vector2, radius: float, start: float, end: float) -> void:
	var count := ceili(radius*absf(end-start)/1.42)
	for i in count:
		path.append(center+Vector2.from_angle(lerpf(start,end,float(i)/count))*radius)


func row(site, index: int) -> PackedVector3Array:
	var edge := mini(index,path.size()-1-index)
	var a := path[maxi(0,index-1)]
	var b := path[mini(path.size()-1,index+1)]
	var right := -a.direction_to(b).orthogonal()
	var out := PackedVector3Array()
	for x: float in WIDTHS:
		var at := path[index]+right*x
		var y: float = site.ground(at.x,at.y)
		var feather := .105*smoothstep(3.64,4.3,absf(x))
		out.append(Vector3(at.x,y+lerpf(-.079,.091,smoothstep(0,4,edge))-feather,at.y))
	return out


func pave(site) -> void:
	var lane := Lane.new()
	lane.name = "Street"
	lane.half = 4.3
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(lane.road_finish())
	var faces := PackedVector3Array()
	var a := row(site,0)
	var distance := 0.
	for i in range(1,path.size()):
		var b := row(site,i)
		var next := distance+path[i].distance_to(path[i-1])
		for j in range(1,WIDTHS.size()):
			var color := Color("514d49")
			if i>6 and i<path.size()-6:
				if j in [2,8]:
					color = Color("ded4af")
				if j==5 and i%6<3:
					color = Color("d9a53c")
			var uv := Vector4(WIDTHS[j-1],WIDTHS[j],distance,next)
			lane.quad(surface,a[j-1],b[j-1],a[j],b[j],color,faces,true,uv)
		distance = next
		a = b
	var skin := MeshInstance3D.new()
	skin.mesh = surface.commit()
	skin.visibility_range_end = 425.
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	site.add_child(skin)
	lane.free()
	var road := ConcavePolygonShape3D.new()
	road.backface_collision = true
	road.set_faces(faces)
	site.add_hit(road,Transform3D.IDENTITY,"street")
