extends "res://world/towns/fittings.gd"

# Fort Worth. The municipal basins still use the four original collision
# slabs. Every weir sits on the terrain sample used by its own slab.
const PINE := "345853"
const STONE := "948673"
const COPPER := "994f29"
const AIR := "a1c890"
var site
static var current: ShaderMaterial
static var spray: ShaderMaterial


func fill(yard) -> void:
	site = yard
	start(yard.art,Vector3.ONE)
	rng.seed = 81301
	build_water()
	for edge: int in [-1,1]:
		abutment(edge)
	public_steps()
	station()
	basin()
	site = null
	k = null


func build_water() -> void:
	if not current:
		current = ShaderMaterial.new()
		current.shader = preload("res://world/cities/cascade.gdshader")
		current.set_shader_parameter("current",preload("res://world/materials/rock023_nrm_rgh.webp"))
		spray = ShaderMaterial.new()
		spray.shader = preload("res://world/cities/fall_spray.gdshader")
		spray.set_shader_parameter("spume",preload("res://world/materials/dirty_concrete_height.webp"))
	var water := SurfaceTool.new()
	var haze := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	haze.begin(Mesh.PRIMITIVE_TRIANGLES)
	var row := 0
	var span := 0
	var lower := .108
	for i in 4:
		var z := -53.-5.*i
		var p: Vector3 = site.at(.0,z)
		var head := p.y+i+1.11
		var bend := minf(1.,head-lower)
		var arc := [Vector4(-2.07,head,0.,.42),Vector4(-1.67,head,0.,.11),
			Vector4(1.82,head,.12,.12),Vector4(2.14,head-.022,.45,.18),
			Vector4(2.39,head-.19*bend,.84,.22),Vector4(2.61,head-.53*bend,1.,.25),
			Vector4(2.72,lower+.042,.86,.81),Vector4(2.83,lower,.34,.76),Vector4(3.04,lower,.05,.49)]
		for side: int in [-1,1]:
			var x0 := -12.1 if side<0 else 2.44
			var width := 9.66
			if i==3 and side==1:
				width = 6.91
			var strip := 32
			for j in arc.size():
				var sample: Vector4 = arc[j]
				for col in strip+1:
					var t := float(col)/strip
					var x := x0+t*width
					var curl := sin(2.7*x+z)*.045+sin(6.11*x+z)*.054
					var drop := sample.x+curl*sample.z
					var v := Vector3(x,sample.y+.38*curl*sample.w,z+drop)
					water.set_color(Color(sample.z,sample.w,.78))
					water.set_uv(Vector2(x,z+sample.x+head-sample.y))
					water.add_vertex(v)
					if j>0 and col>0:
						quad(water,row-strip-2,strip+1)
					row += 1
			for wing in 2:
				for v in 2:
					for u in 6:
						var t := float(u)*.2
						var y := lower-.26+v*(1.54+.89*sin(t*4.2+i*2.78+wing)*.57)
						haze.set_uv(Vector2(t,v))
						haze.add_vertex(Vector3(x0+t*width,y,z+2.67+wing*.47+.16*sin(t*4.31+i)+.41*v))
						if v==1 and u>0:
							quad(haze,span-7,6)
						span += 1
		lower = head
	publish(water,current,"Trinity")
	publish(haze,spray,"CoolingMist")


func quad(tool: SurfaceTool,n: int,step: int) -> void:
	for j: int in [0,1,step,1,step+1,step]:
		tool.add_index(n+j)


func publish(tool: SurfaceTool,mat: ShaderMaterial,title: String) -> void:
	tool.generate_normals()
	tool.generate_tangents()
	var strip := MeshInstance3D.new()
	strip.name = title
	strip.mesh = tool.commit()
	strip.material_override = mat
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.visibility_range_end = 182. if mat==spray else 386.
	site.body.add_child(strip)


func abutment(side: int) -> void:
	# Finger-shaped walls recall the dry stone steps on the upper levels.
	for i in 7:
		var z := -46.22-i*3.66
		var x := side*(11.47+sin(i*1.31)*1.2)
		var p: Vector3 = site.at(x,z)
		var h := i*.789+1.12
		var w := 3.41+(i%2)*1.96
		var block: Vector3 = site.at(14.1*side,z)
		site.part("flaking",block+Vector3.UP*(.5*h-.21),Vector3(w,h+.37,3.63),
			"877360" if i%3!=0 else "897968",Basis.IDENTITY,true)
		for j in 3:
			var rise := h-j*.37
			var q := block+Vector3(side*(w*.5+.53+j*1.08),rise*.5-.13,.03)
			k.place("flaking",q,Vector3(1.051,rise+.28,3.57),STONE)
			k.place("steel",q+Vector3.UP*(rise*.5-.24),Vector3(1.077,.073,3.64),PINE)
		if i>1:
			k.place("flaking",p+Vector3(0,h*.5,0),Vector3(1.3,h+.31,2.4),"b8a485")
			k.place("lamp",p+Vector3(0,h+.26,1.19),Vector3(.81,.165,.171),AIR)
		if i in [0,2,6]:
			for n in 2:
				var q := block+Vector3(side*(.37-n*.74),h,0)
				var pole := q+Vector3.UP*(2.46+n*.21)
				beam(q,pole,.108,IRON)
				k.place("lamp",pole,Vector3(.177,.717,.177),AIR)
				k.place("steel",pole+Vector3.UP*.38,Vector3(.28,.06,.24),IRON)
		if i==0:
			site.piece("barrels",site.at(9.84*side,z),1.78,-.07*side)
	for i in 8:
		var x := (3.03+i*1.21)*side
		var p: Vector3 = site.at(x,-48.)
		var y := rng.randf_range(.021,.63)
		k.place("flaking",p+Vector3.UP*y*.5,Vector3(1.181,y+.13,2.41),STONE)
	site.dust.gather(site,14.23*side,-43.1,3.4,39)


func public_steps() -> void:
	# A dry route up the centre. Sloped Jolt faces behind the visible
	# treads keep the water courts navigable on foot.
	var before := .036
	for stage in 4:
		var z := -53.-stage*5.
		var p: Vector3 = site.at(0.,z)
		var y := p.y+stage+1.143
		var height := y-before
		var run := 3.06
		for step in 8:
			var h := height*(step+1)*.125
			k.place("flaking",Vector3(0,before+h*.5-.07,z+4.88-(step+.5)*run*.125),
				Vector3(4.73,h+.138,run*.126),STONE if step%4 else "baad8f")
		var top := Vector3(0,y,z+.862)
		var front := Vector3(0,before,z+4.88)
		var end := Vector3(0,y,z+4.88-run)
		var b := Basis(Vector3.RIGHT,atan2(height,run))
		site.shape((front+end)*.5-Vector3.UP*.064,Vector3(4.714,.226,front.distance_to(end)),b)
		site.part("flaking",top-Vector3.UP*.097,Vector3(4.71,.21,1.976),STONE,Basis.IDENTITY,true)
		for side: int in [-1,1]:
			var lip := Vector3(side*2.3,0.,0.)
			for q: Vector3 in [front,end]:
				beam(q+lip,q+lip+Vector3.UP*1.1,.086,IRON)
			for rise: float in [.48,1.06]:
				var v := lip+Vector3.UP*rise
				beam(front+v,end+v,.074,COPPER)
				beam(end+v,end+v-Vector3.BACK*1.94,.076,COPPER)
		before = y
	for side: int in [-1,1]:
		site.rail(Vector2(2.34*side,-46.17),Vector2(2.34*side,-42.64),true)
		var q := Vector3(4.04*side,0,-46.1)
		for pin in [-1.16,1.16]:
			beam(q+Vector3(pin,-.14,0),q+Vector3(pin,2.71,0),.122,IRON)
		site.plank_sign(q+Vector3.UP*2.18,"NO  DRINKING" if side>0 else "HOT  WATER",2.84,RUST,0.,.76)
		site.plank_sign(q+Vector3.UP*1.41,"TRINITY" if side>0 else "RADIATION",2.31,BLACK,0.,.52)


func station() -> void:
	var rear: Vector3 = site.at(0,-70)
	var lip := Vector3(0.,site.at(0.,-68.).y+4.069,rear.z)
	for i in range(-4,5):
		var h := 2.85+sin(i*1.79)*.97
		var x := i*3.1
		var p := lip+Vector3(x,h*.5,-.4)
		site.part("flaking",p-Vector3.UP*2.54,Vector3(3.07,h+5.24,1.34),"7b7466",Basis.IDENTITY,true)
		for lane in 3:
			var px := x+.91*(lane-1)
			box(px,p.y+.13,-69.68,.776,1.64,.25,PINE,"flaking")
			for j in 4:
				box(px,p.y-.56+j*.31,-69.54,.781,.162,.097,IRON,"steel")
			box(px,p.y+.93,-69.53,.861,.155,.183,COPPER,"steel")
		k.place("steel",p+Vector3.UP*h*.5,Vector3(3.08,.15,1.39),PINE)
		if i%2==0:
			k.place("beacon",p+Vector3(0,h*.5+.13,0),Vector3(.19,.24,.19),AIR)
	for x in [-8.63,8.63]:
		var p := lip+Vector3(x,6.01,-.31)
		beam(Vector3(x,.02,-70.2),p+Vector3.UP*1.51,.29,IRON)
		beam(p-Vector3.UP*2.43,p+Vector3(-x*.4,-.31,0),.178,IRON)
		wire(p+Vector3.UP*1.46,site.at(x*1.69,-50.)+Vector3.UP*4.22,2.88,.084)
	var sign := lip+Vector3(0,5.,-.23)
	gantry(sign+Vector3(-8.68,-.94,0),sign+Vector3(8.68,-.94,0),2.07,15,.16,IRON)
	site.plank_sign(sign+Vector3.BACK*.72,"FORT   WORTH     /     WATER   GARDENS",17.42,PINE,0.,1.81)
	for i in 3:
		var x := 13.27-i*.97
		var start := Vector3(x,6.939+i*.48,-70.51)
		var p := Vector3(x,6.939+i*.48,-61.37)
		beam(start-Vector3.UP*7.04,start,.55,COPPER,"patinated")
		beam(start,p,.56,COPPER,"patinated")
		beam(p,p-Vector3.UP*(p.y-3.39),.56,COPPER,"patinated")
		for j in 4:
			var ring := p-Vector3.BACK*(.36+2.48*j)
			k.place("patinated",ring,Vector3(.679,.148,.679),BLACK,Basis(Vector3.RIGHT,PI*.5))
		if i==0:
			wire(p,sign+Vector3(8.69,.08,0),1.58)


func basin() -> void:
	# The lowest trough catches the two streams behind the old lip.
	for side: int in [-1,1]:
		var x := side*7.29
		var water := SurfaceTool.new()
		water.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in 5:
			for n in 18:
				var p := Vector3(x-4.81+.566*n,.116+.024*sin(n+v*.85),-50.123+v*.244)
				water.set_color(Color(.07,.721*exp(-v*.7),.71))
				water.set_uv(Vector2(p.x,p.z))
				water.add_vertex(p)
				if n>0 and v>0:
					quad(water,(v-1)*18+n-1,18)
		publish(water,current,"Runoff")
		site.part("flaking",Vector3(7.27*side,.085,-49.07),Vector3(9.72,.454,.218),
			"796c52",Basis.IDENTITY,true)
		site.part("flaking",Vector3(12.31*side,.237,-50.11),Vector3(.263,.666,2.52),
			"887762",Basis.IDENTITY,true)
		var joint := Vector3(2.416*side,.231,-50.01)
		k.place("flaking",joint,Vector3(.247,.611,2.026),STONE)
		for j in 4:
			var p := Vector3(side*12.58,1.1+j*1.35,-51.-j*5.)
			box(p.x,p.y,p.z,.28,1.66,1.17,PINE,"steel")
			for i in 6:
				var pad := p+Vector3(-.16*side,.538-i*.228,.01)
				k.place("steel",pad,Vector3(.14,.162,1.09),IRON if i%2 else COPPER)
		for i in 3:
			var p := Vector3(side*(4.15+i*3.42),1.476,-69.12)
			beam(p+Vector3.UP*3.79,p+Vector3.UP*5.99,.146,COPPER)
			k.place("lamp",p+Vector3.UP*6.01,Vector3(.28,.13,.244),AIR)
			beam(p+Vector3.UP*6.091,p+Vector3.UP*6.18,.361,IRON)
		for i in 11:
			var p: Vector3 = site.at(side*(11.5+.61*i),-44.13+1.26*sin(i*.49))
			yard_debris(p)
		site.dust.gather(site,7.23*side,-46.132,1.75,53)
	site.piece("railing",site.at(8.74,-42.19),4.51,.06,true)
	site.piece("cans",site.at(6.81,-43.04),1.22,-.239)
	site.piece("barrels",site.at(-7.14,-47.12),1.23,.47)
	site.stack(7.06,-44.01,-.182,3)
	site.hire("porter-pecos-1","Lena Flood",5.62,-44.21,-.73,
		"Mireles owns the pressure in those pipes. We get the poison.|Drink from a sealed can.","canteen","aid")


func yard_debris(p: Vector3) -> void:
	for n in 4:
		var q := p+Vector3(rng.randf_range(-.9,.9),.069,rng.randf_range(-.43,.751))
		var b := Basis(Vector3.UP,rng.randf_range(-2.,2.))*Basis(Vector3.BACK,rng.randf_range(-.69,.49))
		k.place("flaking",q,Vector3(rng.randf_range(.21,.774),.148,.32),STONE,b)
		if n==1:
			k.place("steel",q+Vector3.UP*.22,Vector3(.052,.79,.051),IRON,b)
