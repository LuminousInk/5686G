extends "res://world/towns/fittings.gd"

# The 48 race_track slots remain quest gates. Their ribbon is drawn once
# from their actual coordinates, across the seams between adjacent gates.
const TYPES := ["race_track","race_grandstand","tire_barrier","scrap_ramp"]
const GRADE := .113
const STEPS := 6
const CUTS := [0.,1.83,3.26,4.9,5.23,6.28,6.62]
var site
var path := PackedVector2Array()


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	match kind:
		"race_grandstand": bleachers()
		"tire_barrier": tires()
		"scrap_ramp": jump()


func bleachers() -> void:
	var section := clampi((number-48)/2,0,3)
	var coat: String = [RED,"773d30",BONE,BLUE][section]
	var ruined := section==2
	box(0,1.,0.,22.7,4.,11.98,"a57a58","brick")
	box(0,4.1,-5.59,23.,11.,.58,SAND)
	for j in 10:
		var y := 3.+.59*j
		var z := 5.42-j*1.11
		box(0,y-.32,z,22.6,.61,1.15,"92816c")
		for i in 6:
			if ruined and j>5 and i>2:
				continue
			var x := -9.49+i*3.81
			if (i+2*j+number)%8==0:
				continue
			box(x,y+.32,z,3.13,.15,.44,coat,"steel")
			box(x,y+.55,z-.23,3.18,.5,.12,coat,"steel",Basis(Vector3.RIGHT,-.16))
			for edge: int in [-1,1]:
				box(x+edge*1.13,y+.12,z,.092,.38,.11,IRON,"steel")
		for side: int in [-1,1]:
			box(side*11.45,y-.38,z,.38,.73,1.18,IRON,"steel")
	for i in 5:
		var x := (i-2)*5.43
		box(x,5.27,-5.27,.41,16.54,.41,IRON,"steel")
		beam(Vector3(x,8.3,-5.16),Vector3(x,12.69,-2.11),.24,STEEL)
		if ruined and i>2:
			beam(Vector3(x,12.12,-5.26),Vector3(x+.3,9.36,1.25),.21,IRON)
			continue
		gantry(Vector3(x,11.9,-5.39),Vector3(x,13.07,6.71),.71,6,.14,STEEL)
		if i<4 and (not ruined or i<2):
			box(x+2.715,13.36,.69,5.46,.21,12.38,STEEL,"steel",Basis(Vector3.RIGHT,-.098))
			box(x+2.715,13.54,6.86,5.43,.83,.21,coat,"steel")
			box(x+2.715,13.03,6.86,5.34,.083,.11,BONE)
	if ruined:
		wire(Vector3(0,13.12,6.63),Vector3(10.76,9.31,1.3),4.23,.061)
		box(6.14,6.57,1.9,7.76,.19,5.3,"85432d","steel",Basis.from_euler(Vector3(.43,-.21,-.4)))
	else:
		for i in 8:
			box(-9.85+i*2.8,14.14,.77,.116,.08,12.37,STEEL,"steel",Basis(Vector3.RIGHT,-.098))
	guard(Vector3(-11.,3.04,6.),Vector3(11.,3.04,6.),12)
	box(0,1.89,6.11,22.68,1.98,.31,coat,"steel")
	label(Vector3(0,1.93,6.32),1.46,["CIRCUIT","OF THE","AMERICAS","PIT  04"][section])
	for x in [-10.84,10.84]:
		box(x,1.6,6.4,.3,3.53,.24,BONE)
		ladder(x,-5.12,8.92,13.89)


func tires() -> void:
	for j in 3:
		box(0,.18+.32*j,0,1.01,.31,1.02,BLACK,"drum")
		box(0,.19+.32*j,0,1.04,.066,1.04,"51463c","drum")
	box(0,.988,0,.54,.056,.54,"11100e","drum")
	for side: int in [-1,1]:
		box(side*.43,.54,.26,.081,.98,.06,RUST,"steel")
	if number in [49,53]:
		for j in 6:
			box(.21*sin(j),1.24+.07*j,.19*cos(j),.18,.66+.18*(j%3),.17,"ff671f" if j%3 else LAMP,"beacon",Basis(Vector3.BACK,sin(j)*.23))


func jump() -> void:
	var frame := Basis.from_euler(Vector3(.271,.665,0))
	var p := Vector3.UP*.59
	k.boxes.append([p,Vector3(5.9,.31,5.),frame])
	k.place("steel",p,Vector3(5.96,.32,5.),IRON,frame)
	for j in 12:
		k.place("steel",p+frame*Vector3(-2.75+j*.5,.191,0),Vector3(.26,.073,4.81),SAND if j%3==0 else STEEL,frame)
	for x in [-2.7,0.,2.7]:
		var a := p+frame*Vector3(x,0.,-2.3)
		beam(a,a-Vector3.UP*1.95,.23,RUST)


func centerline(i: int,count: int) -> Vector2:
	var j := i/STEPS
	var a := path[posmod(j,path.size())]
	var b := path[posmod(j+1,path.size())]
	return a.cubic_interpolate(b,path[posmod(j-1,path.size())],path[posmod(j+2,path.size())],float(posmod(i,count)%STEPS)/STEPS)


func track_pos(p: Vector2) -> Vector3:
	return site.location(p.x,p.y)+Vector3.UP*GRADE


func course(details,entries: Array) -> void:
	site = details
	k = site.kit
	for entry in entries:
		if entry.asset_tag=="landmark.race_track":
			var p: Array = entry.transform.pos
			path.append(Vector2(p[0],p[2]))
	if path.size()<3:
		return
	var count := STEPS*path.size()
	var road := preload("res://world/highway.gd")
	var material := road.road_finish(6.62)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last: Array[Vector3] = []
	var faces := PackedVector3Array()
	for i in range(count+1):
		var p := centerline(i,count)
		var v := centerline(posmod(i-1,count),count).direction_to(centerline(i+1,count))
		var normal := Vector2(v.y,-v.x)
		var row: Array[Vector3] = []
		for side: int in [-1,1]:
			for j in CUTS.size():
				var next := track_pos(p+normal*side*float(CUTS[j]))
				var n := row.size()
				row.append(next)
				if i==0 or j==0:
					continue
				var shade := Color("4a413d")
				if j==4:
					shade = Color("e5d4ac")
				if j==5:
					shade = Color("d9492b") if i%4<2 else Color("e2d5b9")
				var a := last[n-1]
				var b := row[n-1]
				var c := last[n]
				var d := row[n]
				if side>0:
					quad(st,b,a,d,c,shade,CUTS[j-1],CUTS[j],faces)
				else:
					quad(st,a,b,c,d,shade,CUTS[j-1],CUTS[j],faces)
		last = row
		if i%4==0 and i<count:
			fence(i,count)
	var surface := StaticBody3D.new()
	surface.name = "Circuit"
	site.root.add_child(surface)
	var strip := MeshInstance3D.new()
	strip.name = "RaceCircuit"
	strip.mesh = st.commit()
	strip.material_override = material
	strip.visibility_range_end = 830.
	surface.add_child(strip)
	var collision := ConcavePolygonShape3D.new()
	collision.backface_collision = true
	collision.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = collision
	surface.add_child(collider)
	start_line()
	pit_tower()
	paddock()
	site = null


func quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,inner: float,outer: float,faces: PackedVector3Array) -> void:
	var n := (c-a).cross(b-a).normalized()
	st.set_normal(n if n.y>0 else -n)
	st.set_color(tint)
	for i in [0,1,2,2,1,3]:
		var v: Vector3 = [a,b,c,d][i]
		st.set_uv(Vector2(0.,inner if i<2 else outer))
		st.add_vertex(v)
		faces.append(v)


func outside(i: int,count: int) -> Vector3:
	var v := centerline(i,count).direction_to(centerline(i+1,count))
	return track_pos(centerline(i,count)+Vector2(v.y,-v.x)*8.22)


func fence(i: int,count: int) -> void:
	# Breaks in the outside rail open into the paddock and highway turnoff.
	var sector := i/6
	if sector in [5,6,11,19,22,23,24,25,29,33,39,41]:
		return
	var a := outside(i,count)
	var b := outside(i+4,count)
	var up := Vector3.UP
	beam(a-.61*up,a+up*.86,.21,IRON)
	beam(a+up*.51,b+up*.51,.21,STEEL,"steel",.32)
	beam(a+up*.79,b+up*.79,.15,RUST)
	if i%16==0:
		beam(a+up*.83,a+up*3.13,.11,STEEL)
		k.place("stone",a+up*2.51,Vector3(.26,.61,.26),GOLD)


func start_line() -> void:
	var p := track_pos(path[0])
	for side: int in [-1,1]:
		var q := p+Vector3(8.43*side,0,0)
		for z in [-.82,.82]:
			beam(q+Vector3(0,-2.,z),q+Vector3(0,8.,z),.39,IRON)
			for i in 6:
				beam(q+Vector3(0,i*1.37,z),q+Vector3(0,(i+1)*1.37,-z),.17,STEEL)
	gantry(p+Vector3(-9.,6.2,0),p+Vector3(9.,6.2,0),1.82,14,.24,IRON)
	for side: int in [-1,1]:
		k.place("steel",p+Vector3(0,7.1,side*.39),Vector3(15.,1.69,.24),"842d1d")
		label(p+Vector3(0,7.12,side*.55),1.11,"COMANCHE    500",BONE,0. if side>0 else PI)
	for j in 5:
		k.place("steel",p+Vector3((j-2)*.72,5.54,0),Vector3(.63,.94,.59),BLACK)
		k.place("beacon",p+Vector3((j-2)*.72,5.54,-.32),Vector3(.43,.43,.21),RED if j!=4 else "74cc93")


func pit_tower() -> void:
	var p: Vector3 = site.location(183.,-75.)
	for side: int in [-1,1]:
		var base := p+Vector3(side*3.,-2.,0)
		var top := p+Vector3(side*2.,33.,0)
		beam(base,top,.6,BONE)
		beam(base+Vector3.FORWARD*4.,top+Vector3.FORWARD*4.,.52,STEEL)
		for j in 7:
			var a := base.lerp(top,j/7.)
			var b := base.lerp(top,(j+1)/7.)
			beam(a,b+Vector3.FORWARD*4.,.27,IRON)
			beam(a+Vector3.FORWARD*4.,b,.19,RUST)
			k.place("steel",b+Vector3(-2.51*side,0,-2.),Vector3(5.,.21,4.4),IRON)
	k.place("steel",p+Vector3(0,30.67,-.64),Vector3(8.75,1.06,10.5),RUST)
	k.place("stone",p+Vector3(0,32.46,-1.6),Vector3(7.1,2.9,6.),GLASS)
	k.place("steel",p+Vector3(0,34.18,-1.1),Vector3(8.61,.51,8.4),BONE)
	for x in range(-3,4):
		k.place("steel",p+Vector3(x,32.46,1.45),Vector3(.1,3.,.12),STEEL)
	for j in 7:
		var a := p+Vector3(j*.62-1.82,0,-5.)
		beam(a-Vector3.UP*1.41,a+Vector3.UP*32.,.27,RED)
		beam(a+Vector3.UP*32.,a+Vector3(0.,4.6,6.),.32,RED)
	beam(p+Vector3.UP*34.,p+Vector3.UP*39.7,.18,IRON)
	k.place("beacon",p+Vector3.UP*39.81,Vector3(.39,.5,.39),RED)


func paddock() -> void:
	# Broken timing stands face the grandstands. Build only inside the
	# infield so cars can enter from the bypass and cross every quest gate.
	var salvage := preload("res://world/salvage.gd").new()
	for i in 8:
		var p: Vector3 = site.location(94.+i*8.,-30.)
		var fallen := i==2 or i==6
		for side: int in [-1,1]:
			var q := p+Vector3(3.47*side,0,-3.16)
			var h := (1.6 if fallen and side==1 else 4.13)
			beam(q-Vector3.UP*2.,q+Vector3.UP*h,.19,STEEL)
			beam(q+Vector3(0,h,0),q+Vector3(0,h+.3,6.44),.201,IRON)
			beam(q+Vector3(0,-1.,6.44),q+Vector3(0,h+.3,6.44),.15,RUST)
		var slope := Basis(Vector3.BACK,-.34 if fallen else 0.)
		var tone: String = [RUST,STEEL,IRON,BLUE][i%4]
		k.place("steel",p+Vector3(0,3.16 if fallen else 4.36,0),Vector3(8.06,.23,7.51),tone,slope)
		if not fallen:
			k.place("steel",p+Vector3(0,4.,-3.44),Vector3(7.82,1.1,.24),tone)
			label(p+Vector3(0,4.02,-3.61),.75,"PIT   0"+str(i+1),BONE,PI)
			k.place("lamp",p+Vector3(0,3.37,-2.71),Vector3(2.64,.11,.17),LAMP)
		if i%3!=1:
			salvage.add(site.root,p,Vector3(.1*i,0,-1.).normalized(),i+1)
		for j in 3:
			k.place("patinated",p+Vector3(2.51,.42,j-1.),Vector3(.71,.97,.71),RED if j==0 else STEEL)
	for i in 4:
		var p: Vector3 = site.location(90.+17.4*i,-34.61)
		var tip := p+Vector3(.26*sin(i),11.+.5*cos(i),-.32)
		beam(p-Vector3.UP,tip,.22,IRON,"patinated")
		k.place("steel",tip,Vector3(3.5,1.76,.53),IRON)
		for j in 5:
			for row in [-.37,.37]:
				k.place("lamp" if (j+i)%4 else "steel",tip+Vector3(-1.34+.67*j,row,-.29),Vector3(.55,.55,.14),"ffe0a8")
	for i in 23:
		var x := 76.+4.*i
		var p: Vector3 = site.location(x,-35.51)
		var q: Vector3 = site.location(x+4.,-35.51)
		if i%9!=4:
			beam(p+Vector3.UP*.36,q+Vector3.UP*.36,.83,BONE if i%2 else RED,"stone",.56)
	var score: Vector3 = site.location(160.,-5.)
	for side: int in [-1,1]:
		var a := score+Vector3(6.4*side,0,0)
		beam(a-Vector3.UP*2.,a+Vector3.UP*14.1,.45,IRON)
		beam(a+Vector3(0,-1.,6.2),a+Vector3.UP*11.21,.36,STEEL)
	k.place("steel",score+Vector3.UP*11.21,Vector3(15.41,5.69,.62),BLACK)
	label(score+Vector3(0,12.22,-.41),1.33,"LAST   LAP",GOLD,PI)
	label(score+Vector3(0,10.,-.41),1.69,"00   00   00",RED,PI)
	label(score+Vector3(0,11.33,.41),1.75,"RAWLS   01",BONE)
