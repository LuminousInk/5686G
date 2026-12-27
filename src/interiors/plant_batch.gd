extends RefCounted

var catalog := {}
var buffers := {}
var signs: Array[Transform3D] = []


func save(id: String, size := Vector3.ZERO, bottom := 0.) -> void:
	catalog[id] = {"buffers":buffers, "signs":signs, "size":size, "bottom":bottom}
	buffers = {}
	signs = []


# MultiMesh uses a 3x4 row-major transform followed by RGBA per instance.
func piece(kind: String, p: Vector3, size: Vector3, tint: Color, axes := Basis.IDENTITY) -> void:
	var m := axes*Basis.from_scale(size)
	if not buffers.has(kind):
		buffers[kind] = PackedFloat32Array()
	buffers[kind].append_array(PackedFloat32Array([
		m.x.x,m.y.x,m.z.x,p.x,m.x.y,m.y.y,m.z.y,p.y,m.x.z,m.y.z,m.z.z,p.z,
		tint.r,tint.g,tint.b,tint.a]))


func block(x: float,y: float,z: float,w: float,h: float,d: float,tint: Color) -> void:
	piece("Beam",Vector3(x,y,z),Vector3(w,h,d),tint)


func drum(x: float,y: float,z: float,r: float,h: float,tint: Color) -> void:
	piece("Pipe",Vector3(x,y,z),Vector3(r*2,h,r*2),tint)


func span(a: Vector3,b: Vector3,width: float,tint: Color,kind := "Beam") -> void:
	var axes := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	piece(kind,(a+b)*.5,Vector3(width,a.distance_to(b)+.035,width),tint,axes)
