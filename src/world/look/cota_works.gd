extends "res://world/look/works.gd"
# What the Asphalt Comanches have put round the circuit: a start gantry, pits, race control, barriers, tyre walls, rigs, and a board with the count.
# Places are metres from the sector's origin. The track is an oval round x 122, z 0, 81 by 49 metres to its middle line and 11 wide. All of it stays open.
const RING := Vector2(122.,0.)
const REACH := Vector2(81.,49.)
const HALF := 5.5
const FAR := 420.
const SET := {
	"gantry":[[122.,-49.,-90.,0.,1.]],
	"arch":[[27.,17.6,-90.,0.,1.]],
	"pits":[[124.,-29.,180.,0.,1.]],
	"tower":[[149.,-27.,180.,0.,1.]],
	"tally":[[98.,-33.,180.,0.,1.]],
	"mast":[[91.3,-62.,0.,0.,1.],[143.3,-62.,0.,0.,1.],[37.,-38.,60.,0.,1.],[208.,-36.,-60.,0.,1.],[62.,58.,150.,0.,1.],[178.,58.,200.,0.,1.]],
	"barrier_a":[[69.,-58.6,180.,0.,1.],[74.1,-58.6,180.,0.,1.],[79.2,-58.6,180.,0.,1.],[95.,-59.4,180.,0.,1.],[100.1,-59.4,180.,0.,1.],[105.2,-59.4,180.,0.,1.],[116.,-59.6,180.,0.,1.],[121.1,-59.6,180.,0.,1.],[131.,-59.4,180.,0.,1.],[136.1,-59.4,180.,0.,1.],[150.,-58.4,180.,0.,1.],[155.1,-58.4,180.,0.,1.],[160.2,-58.2,180.,0.,1.]],
	"barrier_b":[[85.,-59.2,172.,0.,1.],[110.6,-59.8,186.,0.,1.],[126.,-59.9,176.,0.,1.]],
	"flag_a":[[114.4,-58.,-20.,0.,1.],[129.6,-58.,10.,0.,1.],[38.,2.,0.,0.,1.],[36.4,37.,30.,0.,1.]],
	"flag_b":[[92.,-36.,0.,0.,1.],[135.4,-36.4,20.,0.,1.],[24.,8.,200.,0.,1.],[60.,24.,40.,0.,1.]],
	"signwall_a":[[27.,4.2,-90.,0.,1.],[27.4,31.2,-92.,0.,1.],[41.,38.4,-30.,0.,1.]],
	"signwall_b":[[27.2,-1.2,-88.,0.,1.],[29.2,36.4,-60.,0.,1.]],
	"stand":[[76.,64.,180.,0.,1.],[83.2,64.4,180.,0.,1.],[104.,65.4,180.,0.,1.],[111.2,65.6,180.,0.,1.],[137.,65.,180.,0.,1.]],
	"rig_a":[[111.,-52.4,90.,0.,1.],[137.4,-22.4,30.,0.,1.]],
	"rig_b":[[104.6,-52.2,90.,0.,1.],[116.,-34.6,200.,0.,1.]],
	"rig_c":[[97.6,-51.6,92.,0.,1.],[38.6,34.,120.,0.,1.]],
	"rig_d":[[90.8,-50.8,95.,0.,1.],[130.,-35.,160.,0.,1.]],
	"bike":[[118.,-36.6,70.,0.,1.],[119.6,-37.,60.,0.,1.],[34.,31.6,100.,0.,1.]],
	"hoist":[[139.,-34.4,0.,0.,1.]],
	"tyres":[[72.,14.,0.,0.,1.],[104.,20.,120.,0.,1.],[150.,-4.,60.,0.,1.],[86.,-22.,200.,0.,1.],[168.,18.,20.,0.,1.],[112.6,-35.,0.,0.,1.],[133.6,-38.,80.,0.,1.],[145.,-34.,30.,0.,1.],[33.6,15.4,10.,0.,1.],[70.,60.,0.,0.,1.]],
	"drums":[[109.8,-33.6,0.,0.,1.],[142.,-38.,60.,0.,1.],[36.,26.6,20.,0.,1.],[92.,62.,40.,0.,1.]],
	"fire_drum":[[31.6,8.6,0.,0.,1.15],[32.,31.4,20.,0.,1.15],[113.,-58.,0.,0.,1.15],[131.2,-58.,40.,0.,1.15],[106.4,-34.6,10.,0.,1.15],[96.,63.4,0.,0.,1.15]],
	"hedgehog":[[36.,6.4,20.,0.,1.2],[30.,-6.,70.,0.,1.2],[46.,34.,110.,0.,1.2]],
	"pike":[[29.,12.6,-90.,0.,1.2],[29.4,27.,-90.,0.,1.2],[115.6,-60.6,0.,0.,1.1],[128.6,-60.8,0.,0.,1.1]],
	"rubble_b":[[78.,-8.,20.,0.,1.5],[116.,8.,70.,0.,1.5],[140.,16.,0.,0.,1.4],[160.,-14.,50.,0.,1.5],[92.,8.,140.,0.,1.3],[52.,-36.,0.,0.,1.3],[188.,40.,40.,0.,1.3],[172.,-26.,90.,0.,1.4],[86.,34.,10.,0.,1.2],[150.,30.,70.,0.,1.3]]}
const SOLID := {
	"pits":[Vector3(19.,4.8,1.2),Vector3(0,2.4,-3.)],"tower":[Vector3(4.6,22.,4.),Vector3(0,9.,0)],"tally":[Vector3(6.6,1.,.5),Vector3(0,3.5,0)],"mast":[Vector3(1.3,4.,1.3),Vector3(0,1.5,0)],
	"barrier_a":[Vector3(5.,1.9,.64),Vector3(0,.5,0)],"barrier_b":[Vector3(5.,1.9,.64),Vector3(0,.5,0)],
	"signwall_a":[Vector3(5.2,3.,1.1),Vector3(0,1.5,-.4)],"signwall_b":[Vector3(5.2,3.,1.1),Vector3(0,1.5,-.4)],"tyrewall_a":[Vector3(3.9,1.5,.95),Vector3(0,.75,.1)],"tyrewall_b":[Vector3(3.9,1.5,.95),Vector3(0,.75,.1)],
	"stand":[Vector3(7.,3.2,3.2),Vector3(0,1.6,1.65)],"hoist":[Vector3(2.6,2.8,1.5),Vector3(0,1.4,0)],"rig_a":[Vector3(2.,1.4,5.2),Vector3(0,.7,.2)],"rig_b":[Vector3(2.,1.4,5.2),Vector3(0,.7,.2)],"rig_c":[Vector3(2.,1.4,5.2),Vector3(0,.7,.2)],"rig_d":[Vector3(2.,1.9,4.6),Vector3(0,.95,.1)],
	"tyres":[Vector3(1.6,.9,1.2),Vector3(.2,.45,.2)],"drums":[Vector3(1.3,.9,1.3),Vector3(.25,.45,.2)],"fire_drum":[Vector3(.6,.9,.6),Vector3(0,.45,0)],"hedgehog":[Vector3(1.3,1.4,1.3),Vector3(0,.7,0)]}
const SPILLS := [[7,95.,-4.,20.,5.,"120c06"],[7,158.,8.,90.,5.6,"0c0906"],[7,70.,2.,40.,4.6,"080706"],[7,106.,-51.,20.,5.,"080706"],[7,120.,-35.,130.,5.,"080706"],[7,136.,-30.,200.,4.6,"080706"],[7,196.,28.,10.,6.,"120806"],[7,36.,32.,10.,4.,"080706"]]
# Tyre walls stand in a run round both ends of the oval: degrees round it, and how far off its middle line.
const ENDS := [[-38.,8.6],[-26.,8.6],[-14.,8.6],[-2.,8.6],[10.,8.6],[22.,8.6],[34.,8.6],[146.,-8.4],[158.,-8.4],[202.,-8.4],[214.,-8.4],[226.,8.6],[214.,8.6],[202.,8.6],[134.,8.6]]


func _init() -> void:
	origin = Vector3(582,0,3743)
	level = Vector2(52,28)
	pieces = SET.duplicate(true)
	pieces["tyrewall_a"] = []
	pieces["tyrewall_b"] = []
	for i in ENDS.size():
		var a := deg_to_rad(ENDS[i][0])
		var out := Vector2(cos(a)/REACH.x,sin(a)/REACH.y).normalized()
		var at: Vector2 = RING+Vector2(REACH.x*cos(a),REACH.y*sin(a))+out*ENDS[i][1]
		var turn := rad_to_deg(atan2(-out.x,-out.y)) if ENDS[i][1]>0. else rad_to_deg(atan2(out.x,out.y))
		pieces["tyrewall_a" if i%2==0 else "tyrewall_b"].append([at.x,at.y,turn,0.,1.])
	solid = SOLID
	spills = SPILLS
	ruddy = .75
	rust = .9
	streaks = .45
	wrecks = [["pickup",95.,-4.,200.,0.,Vector3(0,0,0),false],["pickup",158.,8.,-40.,.35,Vector3(0,0,172),false],["pickup",197.,27.,64.,0.,Vector3.ZERO,true],["hauler",46.,-30.,140.,0.,Vector3.ZERO,false],["pickup",150.,-50.6,82.,0.,Vector3(0,0,4),false]]
	for d: Array in SET.fire_drum:
		fires.append([d[0],d[1],.82,Vector2(1.1,1.5),.30,true])
	# The chicane burns: four stacks the lap swings between.
	for s: Vector2 in [Vector2(83,52),Vector2(100,44),Vector2(117,52),Vector2(134,44)]:
		fires.append([s.x,s.y,.72,Vector2(1.9,2.7),.85,true])
	glows = [[135.,-27.,3.,9.,1.2],[122.,-48.6,4.2,9.,1.4,Color(1.,.25,.15)]]
	smoke = [[197.,27.,5.,34.,.9],[100.,46.,6.,40.,.7],[240.,-80.,16.,80.,.7]]
	tall = ["gantry","arch","pits","tower","tally","mast","barrier_a","barrier_b","stand","signwall_a","signwall_b","tyrewall_a","tyrewall_b","flag_a","flag_b"]
	shady = ["seats_a","seats_b","seats_c","seats_d","gantry","arch","pits","tower","tally","mast","signwall_a","signwall_b","stand","rig_a","rig_b","rig_c","rig_d","stack_a","stack_b","ramp"]
	flat = ["rubble_b"]


func lay(id: String, rows: Array[Transform3D], mesh: Mesh) -> void:
	super(id,rows,mesh)
	# The start, the tower, the board and the lamps show from all round the lap.
	if id in ["gantry","arch","tower","tally","mast","pits"]:
		for node in get_children():
			if node is MeshInstance3D and node.mesh==mesh:
				node.visibility_range_end = 320.
				node.lod_bias = .5 if phone else 1.


func build(relief: Callable, maps: Dictionary, packed: PackedScene, also: PackedScene = null) -> void:
	super(relief,maps,packed,also)
	# The gantry stands on two legs, and the lap runs between them.
	for z: float in [8.1,27.1]:
		block(Transform3D(Basis.IDENTITY,Vector3(27,relief.call(origin.x+27.,origin.z+z),z)),Vector3(1.6,7.,1.9),Vector3(0,3.3,0))
	for z: float in [-56.75,-41.25]:
		block(Transform3D(Basis.IDENTITY,Vector3(122,relief.call(origin.x+122.,origin.z+z),z)),Vector3(1.2,6.4,1.1),Vector3(0,3.,0))


const COLS := [-6.9,-5.35,-4.65,-2.3,0.,2.3,4.65,5.35,6.9]
const STEPS := 260


# One ribbon of old tar that lies on the ground all the way round, kerbs in the turns, and a chequered line under the gantry.
func pave(relief: Callable, maps: Dictionary, burnt_soil: Vector3) -> void:
	var rows := []
	var so_far := {"run":0.,"last":Vector2.ZERO}
	for from in range(0,STEPS+1,20):
		later(survey.bind(relief,rows,so_far,from,mini(from+20,STEPS+1)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for from in range(0,STEPS,40):
		later(ribbon.bind(st,rows,from,mini(from+40,STEPS)))
	later(func() -> void:
		# The line: three rows of squares, painted on.
		var start: Array = rows[0][0]
		var next: Array = rows[2][0]
		for j in 4:
			for i in 18:
				if (i+j)%2==0:
					continue
				var at := func(u: float, v: float) -> Vector3:
					var c := lerpf(-4.5,4.5,u)
					var k := 0
					while k<COLS.size()-2 and COLS[k+1]<c:
						k += 1
					var t: float = (c-COLS[k])/(COLS[k+1]-COLS[k])
					var e: Vector3 = start[k].lerp(start[k+1],t)
					return e.lerp(next[k].lerp(next[k+1],t),v*.72)+Vector3.UP*.016
				var q := [at.call(i/18.,j/4.),at.call((i+1)/18.,j/4.),at.call((i+1)/18.,(j+1)/4.),at.call(i/18.,(j+1)/4.)]
				for c: int in [0,1,2,0,2,3]:
					st.set_color(Color(.90,.88,.82))
					st.set_uv(Vector2(lerpf(-4.5,4.5,(i+float(c==1 or c==2))/18.),j))
					st.add_vertex(q[c]))
	later(st.index)
	later(st.generate_normals)
	later(func() -> void:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://world/look/road.gdshader")
		for pair in [["road","asphalt_a"],["road_n","asphalt_n"],["soil","earth_a"],["soil_n","earth_n"]]:
			mat.set_shader_parameter(pair[0],maps[pair[1]])
		mat.set_shader_parameter("grime",preload("res://world/look/maps/grime.png"))
		mat.set_shader_parameter("road_radius",HALF+.3)
		mat.set_shader_parameter("burn",burnt_soil)
		var node := MeshInstance3D.new()
		node.name = "Track"
		node.mesh = st.commit()
		node.material_override = mat
		node.visibility_range_end = FAR
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node))


func survey(relief: Callable, rows: Array, so_far: Dictionary, from: int, to: int) -> void:
	for i in range(from,to):
		var a := TAU*(i%STEPS)/STEPS-PI*.5
		var mid := RING+Vector2(REACH.x*cos(a),REACH.y*sin(a))
		var out := Vector2(cos(a)/REACH.x,sin(a)/REACH.y).normalized()
		if i>0:
			so_far.run += mid.distance_to(so_far.last)
		so_far.last = mid
		var row := []
		for c: float in COLS:
			var p := mid+out*c
			var y: float = rows[0][0][row.size()].y if i==STEPS else relief.call(origin.x+p.x,origin.z+p.y)+(-.20 if absf(c)>6. else .09)
			row.append(Vector3(p.x,y,p.y))
		rows.append([row,so_far.run,absf(cos(a))>.72])


func ribbon(st: SurfaceTool, rows: Array, from: int, to: int) -> void:
	var tar := Color(.20,.19,.18)
	for i in range(from,to):
		for k in COLS.size()-1:
			var tone := tar
			if (k==1 or k==6) and rows[i][2]:
				tone = Color(.62,.12,.08) if i%2==0 else Color(.86,.83,.76)
			elif (k==1 or k==6) and i%7!=0:
				tone = Color(.80,.78,.72)
			for c: Array in [[i,k],[i,k+1],[i+1,k+1],[i,k],[i+1,k+1],[i+1,k]]:
				st.set_color(tone)
				st.set_uv(Vector2(COLS[c[1]],rows[c[0]][1]))
				st.add_vertex(rows[c[0]][0][c[1]])
