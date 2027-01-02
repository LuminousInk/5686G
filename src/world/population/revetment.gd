extends RefCounted

# A tired canvas sack tapers twice at the seams and swells under load.
# Every run samples the actual parapet footing. Adjacent bags share one
# shadow caster and collider per straight section, including on an incline.
const Batch = preload("res://world/owner_mission/batch.gd")
const RINGS := 12
const STATIONS := [-.52,-.472,-.416,-.307,-.196,.049,.24,.361,.436,.479,.517]
const SIZES := [.072,.42,.81,.96,.987,1.,.97,.938,.802,.294,.068]
const DYED := ["938264","716b52","786443","a18961","655f47","8d7756"]
static var canvas: ShaderMaterial
static var bag: ArrayMesh
var row := Batch.new()
var rng := RandomNumberGenerator.new()


static func shape() -> ArrayMesh:
	if bag:
		return bag
	var sacks := SurfaceTool.new()
	sacks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for slice in STATIONS.size():
		var x: float = STATIONS[slice]
		var r: float = SIZES[slice]
		for segment in RINGS:
			var theta := TAU*segment/RINGS
			var y := signf(sin(theta))*pow(absf(sin(theta)),.663)
			var z := signf(cos(theta))*pow(absf(cos(theta)),.703)
			var fold := .056*sin(theta*3.+x*17.)
			var seam := segment==0 or segment==6
			var pull := (1.-r)*.31+.031*sin(theta+x*12.)
			var point := Vector3(x,y*r*.5+fold*.57-pull*.42,z*(r*.457+.043+(.038 if seam else .0)))
			var fade := .932+.076*y+fold*.56-(.21 if seam else .0)-.25*pull
			sacks.set_color(Color(fade,fade,fade))
			sacks.add_vertex(point)
	for slice in STATIONS.size()-1:
		for j in RINGS:
			var at := slice*RINGS
			var a := at+j
			var b := at+(j+1)%RINGS
			for i: int in [a,b,b+RINGS,b+RINGS,a+RINGS,a]:
				sacks.add_index(i)
	for j in range(1,RINGS-1):
		var last := (STATIONS.size()-1)*RINGS
		for i: int in [0,j+1,j,last,last+j,last+j+1]:
			sacks.add_index(i)
	sacks.generate_normals()
	bag = sacks.commit()
	return bag


func run(site,a: Vector2,b: Vector2,high: int,wide := .52) -> void:
	if not row.template:
		row.template = shape()
		rng.seed = site.body.name.hash()+767
	var columns := maxi(2,roundi(a.distance_to(b)/.847))
	var axis := a.direction_to(b)
	var forward := Vector2(-axis.y,axis.x)
	var origin: Vector3 = site.at(a.x,a.y)
	var end: Vector3 = site.at(b.x,b.y)
	var flat := Basis(Vector3.UP,atan2(-axis.y,axis.x))
	var slope := atan2(end.y-origin.y,a.distance_to(b))
	var heading := flat*Basis(Vector3.BACK,slope)
	var length := origin.distance_to(end)
	var unit := length/columns
	var rise := .231*high
	site.shape((origin+end)*.5+Vector3.UP*(rise*.48),Vector3(length-.08,rise,wide*.937),heading)
	for layer in high:
		var stagger := layer%2
		for j in columns+stagger:
			var narrow := stagger==1 and (j==columns or j==0)
			var t := clampf((j+.5-.5*stagger)/columns,.214/columns,1.-.214/columns)
			var center := a.lerp(b,t)+forward*rng.randf_range(-.044,.045)
			var p: Vector3 = site.at(center.x,center.y)
			var y := .084+layer*.229+rng.randf_range(-.014,.014)
			var size := Vector3(unit*(.54 if narrow else 1.039),rng.randf_range(.245,.283),wide)
			var tilt := Vector3(rng.randfn(.0,.056),rng.randfn(.0,.055),rng.randfn(.0,.034))
			var base := heading*Basis.from_euler(tilt)
			row.add(Transform3D(base.scaled_local(size),p+Vector3.UP*y),Color(DYED[rng.randi()%6]))


func finish(parent: Node3D) -> void:
	if not canvas:
		canvas = ShaderMaterial.new()
		canvas.shader = preload("res://world/population/duck.gdshader")
		canvas.set_shader_parameter("grit",preload("res://world/materials/dirt_aerial_03_height.webp"))
	row.publish(parent,"CanvasRevetments",canvas,139.)
