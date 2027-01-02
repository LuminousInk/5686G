extends "res://world/look/works.gd"
# Carswell's flight line: a bomber on its nose, a wing, a bomb nobody loaded, runway heaved on edge, and glass where the ground ran.
# Places are metres from the sector's origin. The rim stands along z -45; the runway comes up from the south between x -15 and 15.
const SET := {
	"tail":[[-31.,-16.,-20.,0.,1.]],
	"wing":[[-44.,2.,28.,0.,1.]],
	"bomb":[[14.6,14.,150.,0.,1.]],
	"post":[[-13.,27.,10.,0.,1.]],
	"slab_a":[[-10.,-29.,8.,0.,1.],[22.,-31.,-14.,0.,1.],[-38.,-31.6,20.,0.,1.],[56.,-30.,-8.,0.,1.]],
	"slab_b":[[9.4,-26.,24.,0.,1.],[-22.,-32.,-30.,0.,1.],[38.,-30.,10.,0.,1.],[-56.,-29.,-16.,0.,1.]],
	"drips_a":[[-48.,-33.,10.,0.,1.3],[-28.,-29.,-20.,0.,1.1],[-5.,-33.6,4.,0.,1.4],[4.,-27.,60.,0.,.9],[17.,-33.,-8.,0.,1.3],[46.,-33.,6.,0.,1.3],[30.,-27.,30.,0.,1.],[-16.,-25.,80.,0.,.9],[-1.,-38.,0.,0.,1.2],[33.,-41.,90.,0.,1.3],[-33.5,-41.,86.,0.,1.3]],
	"drips_b":[[-40.,-26.,50.,0.,1.],[-10.,-22.,-30.,0.,.9],[12.,-20.,20.,0.,.8],[25.,-24.,-50.,0.,1.],[52.,-25.,0.,0.,1.1],[-54.,-22.,110.,0.,1.],[-22.,-20.,0.,0.,.8]],
	"wire":[[-22.,29.,6.,0.,1.],[-29.,29.6,-4.,0.,1.],[9.,29.,-4.,0.,1.],[16.,29.4,3.,0.,1.],[23.,29.,-2.,0.,1.]],
	"hedgehog":[[-8.,31.,20.,0.,1.2],[6.4,31.4,60.,0.,1.2],[-17.6,31.,100.,0.,1.2],[12.,32.,10.,0.,1.1]],
	"bones":[[-7.,-15.,0.,0.,1.1],[8.,-12.,70.,0.,1.1],[18.,4.,30.,0.,1.],[-24.,-5.,90.,0.,1.1]],
	"drums":[[17.6,10.4,0.,0.,1.],[18.4,19.,60.,0.,1.],[-38.,8.6,20.,0.,1.],[-9.4,20.,90.,0.,1.]],
	"tyres":[[16.4,18.6,0.,0.,1.],[-36.,-4.,80.,0.,1.],[56.,10.,30.,0.,1.]],
	"cage":[[17.4,-1.,-20.,0.,1.]],
	"fire_drum":[[19.,23.,0.,0.,1.15],[-9.4,25.6,0.,0.,1.15]],
	"rubble_a":[[24.,-18.,0.,0.,1.3],[-46.,-14.,50.,0.,1.2],[50.,-16.,120.,0.,1.3]],
	"rubble_b":[[-13.,-18.,0.,0.,1.6],[15.,-23.,40.,0.,1.6],[-30.,-24.,90.,0.,1.6],[20.,20.4,10.,0.,1.5],[53.,20.,70.,0.,1.6],[44.,-20.,20.,0.,1.6]]}
const SOLID := {
	"tail":[Vector3(4.4,7.,5.),Vector3(0,3.,-5.2)],"wing":[Vector3(16.,1.4,4.6),Vector3(0,.7,.6)],"bomb":[Vector3(1.4,1.6,3.8),Vector3(0,.8,0)],"post":[Vector3(6.2,3.4,.6),Vector3(0,1.7,0)],
	"slab_a":[Vector3(5.,1.6,4.6),Vector3(0,.6,0)],"slab_b":[Vector3(4.,1.6,4.2),Vector3(0,.6,0)],"hedgehog":[Vector3(1.3,1.4,1.3),Vector3(0,.7,0)],"drums":[Vector3(1.3,.9,1.3),Vector3(.25,.45,.2)],"tyres":[Vector3(1.6,.9,1.2),Vector3(.2,.45,.2)],
	"cage":[Vector3(1.4,2.2,1.4),Vector3(0,1.1,0)],"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"rubble_a":[Vector3(2.,.7,2.),Vector3(0,.3,0)]}
const SPILLS := [[7,-3.,-18.,20.,7.,"0c120c"],[7,10.,-16.,80.,6.,"0c120c"],[7,-30.,-10.,140.,7.,"100f0a"],[7,-43.,6.,10.,6.,"100f0a"],[7,16.,15.,200.,4.,"080706"]]
const SICK := Color(.62,1.,.34)


func _init() -> void:
	origin = Vector3(-2856,0,-5771)
	level = Vector2(40,-45)
	pieces = SET
	solid = SOLID
	spills = SPILLS
	rust = 1.05
	ruddy = .55
	streaks = .5
	wrecks = [["hauler",26.,26.,70.,0.,Vector3.ZERO,false],["pickup",-26.,16.,200.,0.,Vector3.ZERO,false]]
	for d: Array in SET.fire_drum:
		fires.append([d[0],d[1],.82,Vector2(1.1,1.5),.30,true])
	# The glass still gives a little light back.
	glows = [[-46.,-33.5,1.4,13.,1.5,SICK],[-15.,-33.5,1.4,13.,1.6,SICK],[16.,-33.5,1.4,13.,1.7,SICK],[48.,-33.5,1.4,13.,1.6,SICK],[0.,-40.,1.8,12.,1.8,SICK]]
	smoke = [[2.,-52.,9.,38.,.35]]
	tall = ["tail","wing","bomb","post","slab_a","slab_b","drips_a","drips_b","wire"]
	shady = ["rim_6","rim_8","rim_10","rim_12","ruin","tail","wing","bomb","post","slab_a","slab_b"]
	crisp = ["post"]
	flat = ["rubble_b","drips_a","drips_b"]


func lay(id: String, rows: Array[Transform3D], mesh: Mesh) -> void:
	super(id,rows,mesh)
	# The fin shows from the highway.
	if id=="tail":
		for node in get_children():
			if node is MeshInstance3D and node.mesh==mesh:
				node.visibility_range_end = 320.
				node.lod_bias = .6 if phone else 1.


# The runway itself: concrete bays five metres square with open joints, some sunk or tipped, and none left whole at the rim.
func runway(relief: Callable, maps: Dictionary) -> void:
	const BAY := 5.
	const SIDES := 3	# quads along each bay, so it follows the ground
	var dice := RandomNumberGenerator.new()
	dice.seed = 1942
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 15:
		later(func() -> void:
			for col in 6:
				var mid := Vector2(-12.5+col*BAY,47.5-row*BAY)
				# Nearer the rim more bays are gone, and what is left is black.
				var near := smoothstep(4.,-24.,mid.y)
				var luck := dice.randf()
				var tip := Vector2(dice.randf_range(-1.,1.),dice.randf_range(-1.,1.))*(.010+.030*near)
				var drop := dice.randf_range(-.030,.0)
				var tone := Color(.70,.68,.62).lerp(Color(.58,.56,.51),dice.randf()).lerp(Color(.17,.17,.14),near*.85)
				if luck<.05+.55*near:
					continue
				var half := BAY*.5-.035
				var top := func(u: float, v: float) -> Vector3:
					var p := mid+Vector2(u,v)
					return Vector3(p.x,relief.call(origin.x+p.x,origin.z+p.y)+.075+drop+tip.x*u+tip.y*v,p.y)
				var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, shade: Color) -> void:
					shade.a = 7./15.
					var n := (b-a).cross(c-a).normalized()
					for v: Vector3 in [a,c,b,a,d,c]:
						st.set_color(shade)
						st.set_normal(n)
						st.set_uv(Vector2(v.x,v.z) if absf(n.y)>.5 else Vector2(v.x+v.z,v.y))
						st.add_vertex(v)
				for i in SIDES:
					for k in SIDES:
						var u0 := lerpf(-half,half,float(i)/SIDES)
						var u1 := lerpf(-half,half,float(i+1)/SIDES)
						var v0 := lerpf(-half,half,float(k)/SIDES)
						var v1 := lerpf(-half,half,float(k+1)/SIDES)
						quad.call(top.call(u0,v1),top.call(u1,v1),top.call(u1,v0),top.call(u0,v0),tone)
				var corners := [top.call(-half,-half),top.call(half,-half),top.call(half,half),top.call(-half,half)]
				for i in 4:
					var a: Vector3 = corners[i]
					var b: Vector3 = corners[(i+1)%4]
					quad.call(a,b,b+Vector3.DOWN*.22,a+Vector3.DOWN*.22,tone.darkened(.5))
				# Paint: a broken centre line, a line down each side, and the keys at the south end.
				var strokes := []
				if col in [2,3] and row%3!=2:
					strokes.append([-half if col==3 else half-.42,-half,-half+.42 if col==3 else half,half])
				if col in [0,5]:
					strokes.append([-half+.5 if col==0 else half-1.1,-half,-half+1.1 if col==0 else half-.5,half])
				if row<2:
					for s in 2:
						strokes.append([-1.9+s*2.3,-half,-.5+s*2.3,half])
				var white := Color(.97,.94,.86).lerp(tone,.15+.6*near)
				for s: Array in strokes:
					for k in SIDES:
						var v0 := lerpf(s[1],s[3],float(k)/SIDES)
						var v1 := lerpf(s[1],s[3],float(k+1)/SIDES)
						var lift := Vector3.UP*.014
						quad.call(top.call(s[0],v1)+lift,top.call(s[2],v1)+lift,top.call(s[2],v0)+lift,top.call(s[0],v0)+lift,white))
	later(st.index)
	later(st.generate_tangents)
	later(func() -> void:
		var node := MeshInstance3D.new()
		node.name = "Runway"
		node.mesh = st.commit()
		var concrete: ShaderMaterial = scrap.duplicate()
		concrete.set_shader_parameter("stone",maps.asphalt_a)
		concrete.set_shader_parameter("stone_n",maps.asphalt_n)
		concrete.set_shader_parameter("stone_metres",4.)
		concrete.set_shader_parameter("streaks",0.)
		node.material_override = concrete
		node.visibility_range_end = 320.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node))
