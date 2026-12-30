extends MeshInstance3D

# An insulated three-wire run with lampholders and small blown globes. The
# distance along the cable controls the wave of light and its motion in wind.
const Tags := preload("plaques.gd")
const AXIS := Vector3(-3.,5.86,-17.23)
var build := SurfaceTool.new()
var rubber := ShaderMaterial.new()
var bulbs: Array[Vector3] = []
var warmers: Array[OmniLight3D] = []
var sides := 6


func setup(west: Vector3, east: Vector3) -> void:
	name = "LampRun"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	rubber.shader = preload("filament.gdshader")
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	build.set_material(rubber)
	run(west,east,.59,12,0.,1.)
	run(west+Vector3.LEFT*.26+Vector3.UP*.035,east+Vector3.RIGHT*.26+Vector3.UP*.035,.42,0,0.,1.)
	run(west,AXIS,.67,0,.02,.46)
	run(east,AXIS+Vector3.RIGHT*.17,.88,0,.98,.55)
	run(AXIS,Vector3(-3.,1.69,-9.067),.29,0,.44,.54)
	mesh = build.commit()
	build = null
	extra_cull_margin = .28
	visibility_range_end = 115.
	for i in [1,4,7,10]:
		warmers.append(Tags.lamp(self,bulbs[i]+.075*Vector3.DOWN,5.85,Color("ffb769")))


func at(a: Vector3,b: Vector3,t: float,drop: float) -> Vector3:
	var x := (t-.5)*1.6
	return a.lerp(b,t)+Vector3.DOWN*drop*(cosh(.8)-cosh(x))/(cosh(.8)-1.)


func run(a: Vector3,b: Vector3,drop: float,count: int,start: float,end: float) -> void:
	var prev: Array
	var segments := maxi(8,ceili(a.distance_to(b)*1.8))
	for i in segments+1:
		var u := float(i)/segments
		var axis := at(a,b,u+.01,drop)-at(a,b,u-.01,drop)
		var shade := Color(lerpf(start,end,u),sin(PI*u),0.)
		var next := ring(at(a,b,u,drop),axis.normalized(),.013 if count else .008,shade)
		if i>0:
			join(prev,next)
		prev = next
	for i in count:
		var u := (i+.5)/count
		var pos := at(a,b,u,drop)
		lamp(pos,u)
		bulbs.append(pos+Vector3.DOWN*.215)


func ring(pos: Vector3, axis: Vector3, radius: float, shade: Color) -> Array:
	var x := axis.cross(Vector3.UP if absf(axis.y)<.93 else Vector3.RIGHT).normalized()
	var y := axis.cross(x)
	var points := []
	for j in sides:
		var t := TAU*j/sides
		var normal := cos(t)*x+sin(t)*y
		points.append([pos+radius*normal,normal,shade])
	return points


func join(from: Array,to: Array) -> void:
	for i in sides:
		var j := (i+1)%sides
		for p in [from[i],to[i],from[j],from[j],to[i],to[j]]:
			build.set_color(p[2])
			build.set_normal(p[1])
			build.add_vertex(p[0])


func lamp(pos: Vector3,u: float) -> void:
	var prev := []
	for row in [[0.,.016,0.],[.087,.012,0.],[.09,.041,.5],[.135,.045,.5],[.158,.098,.5],
			[.171,.099,.5],[.172,.031,1.],[.217,.057,1.],[.244,.049,1.],[.26,.025,1.],[.266,.001,1.]]:
		var shade := Color(u,sin(PI*u),row[2])
		var next := ring(pos+Vector3.DOWN*row[0],Vector3.DOWN,row[1],shade)
		if not prev.is_empty():
			join(prev,next)
		prev = next


func tick(time: float, wind: float, level: float, east_first: bool) -> void:
	rubber.set_shader_parameter("time",time)
	rubber.set_shader_parameter("wind",wind)
	rubber.set_shader_parameter("direction",1. if east_first else 0.)
	rubber.set_shader_parameter("power",level)
	for i in warmers.size():
		var start := .24*(warmers.size()-1-i if east_first else i)+.04
		warmers[i].light_energy = .82*smoothstep(start,start+.13,level)
		warmers[i].visible = warmers[i].light_energy>.01
