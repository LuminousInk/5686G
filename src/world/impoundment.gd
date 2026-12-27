extends RefCounted

# Water level, the upper bank and the maintenance deck are in game metres.
# See canyon_dam in tools/terrain/landforms.py for the matching excavation.
const LEVEL := 24.5
const Stone = preload("res://world/sediment.gd")
const Batch = preload("res://world/static_batch.gd")
const Plants = preload("res://world/dry_scrub.gd")
const OXIDE := "813a29"
const LIMESTONE := "a39982"
const STEEL := "414449"
const MINT := "6a817e"
var rig
var site
var random := RandomNumberGenerator.new()
var shore := {}
var sedge := Plants.new()
var bank := StaticBody3D.new()
var faces := PackedVector3Array()


func build(plant) -> void:
	rig = plant
	site = rig.layout
	random.seed = 1858224
	bank.name = "Abutments"
	site.root.add_child(bank)
	sluice()
	outcrops()
	gravel()
	feeder()


func sluice() -> void:
	# The water sits above a dry chamber. Neither the rear wall nor the
	# two return walls intersect the furnished seed bank or its approach.
	var y: float = LEVEL-site.root.global_position.y
	var crown := Vector3(15.,y,-66.)
	rig.base(crown-Vector3.UP*1.82,Vector3(32.,6.5,26.83),LIMESTONE)
	rig.base(crown+Vector3(0.,-7.,-14.2),Vector3(32.,19.,3.5),STEEL)
	for side: float in [-1.,1.]:
		var toe := crown+Vector3(14.35*side,-7.,0.)
		rig.base(toe,Vector3(3.31,18.1,26.9),LIMESTONE)
		for i in 6:
			var top := toe+Vector3(0.,9.1,11.-i*4.14)
			rig.bar(top,top+Vector3.UP*1.31,.146,OXIDE)
			if i<5:
				var a := top+Vector3.UP*1.26
				rig.bar(a,a-Vector3.BACK*4.14,.143,STEEL)
			rig.bar(top-Vector3.UP*1.56,top+Vector3.RIGHT*side*2.8-Vector3.UP*6.2,1.1,STEEL)
	for i in 6:
		var p := crown+Vector3(i*3.64-9.,2.14,-11.)
		rig.bar(p-Vector3.UP*7.,p+Vector3.UP*.98,2.56,MINT,"patinated")
		rig.bar(p+Vector3.UP,p+Vector3.UP*1.4,2.72,STEEL,"patinated")
		rig.bar(p,p+Vector3.FORWARD*8.,1.04,OXIDE,"patinated")
		rig.bar(p+Vector3.FORWARD*8.,p+Vector3(0.,-7.,-8.),.94,OXIDE,"patinated")
	# The valve tower at the far end of the original service jetty.
	var tower := Vector3(-22.,y,-84.1)
	rig.bar(tower-Vector3.UP*13.,tower+Vector3.UP*4.3,5.7,STEEL,"patinated")
	for j in 3:
		var rim := tower+Vector3.UP*j*1.92
		rig.bar(rim,rim+Vector3.UP*.29,5.99,OXIDE,"patinated")
	rig.base(tower+Vector3.UP*4.46,Vector3(7.9,.55,7.9),LIMESTONE)
	rig.base(tower+Vector3.UP*6.19,Vector3(4.85,3.31,4.3),MINT,"steel")
	rig.base(tower+Vector3.UP*7.96,Vector3(5.86,.31,5.48),STEEL,"steel")
	rig.cable(tower+Vector3.UP*8.,crown+Vector3(-6.,2.38,1.6),3.31,.071)


func outcrops() -> void:
	# The walls rake back into rock. Break up the larger slope with offset
	# pairs of resistant beds and aprons of shattered capstone.
	var groups := [
		Vector4(-57.,-51.,12.,13.),Vector4(-78.,-59.,22.,11.),
		Vector4(-98.,-91.,19.,25.),Vector4(-135.,-69.,26.,13.),
		Vector4(-143.,-39.,20.,12.),Vector4(-110.,-15.,10.,9.),
		Vector4(87.,-55.,12.,12.),Vector4(112.,-66.,18.,23.),
		Vector4(142.,-57.,14.,11.),Vector4(167.,-25.,16.,19.),
		Vector4(85.,-101.,14.,15.),Vector4(45.,-143.,25.,26.),
		Vector4(7.,-157.,22.,34.),Vector4(-27.,-139.,14.,29.),
		Vector4(-65.,-147.,20.,17.),Vector4(-119.,-160.,25.,28.)]
	for i in groups.size():
		var a: Vector4 = groups[i]
		for j in 5:
			var t := i*1.93+j*2.4
			var r := clampf(j*.41,0.,1.3)
			var p: Vector3 = rig.foot(a.x+cos(t)*a.z*r,a.y+sin(t)*a.z*r*.7)
			if p.z> -64. and p.x> -52. and p.x<83.:
				continue
			var scale_x := a.z*random.randf_range(.69,.96)/(1.+.28*j)
			var scale_y := a.w*random.randf_range(.81,1.26)/(1.+.39*j)
			var span := Vector3(scale_x,scale_y,scale_x*random.randf_range(.62,1.05))
			var k := (i*3+j)%7
			var turn := Basis(Vector3.UP,random.randf_range(-.53,.39))
			var pose := Transform3D(turn.scaled_local(span),p)
			add(k,pose,Color(.93,.96,.91))
			if scale_y>2.7:
				faces.append_array(pose*Stone.build(k).get_faces())
	Stone.shell(bank,faces)


func gravel() -> void:
	# Follow the actual shoreline, including the long submerged slant.
	var y: float = LEVEL-site.root.global_position.y
	for i in 440:
		var x := random.randf_range(-63.,88.)
		var z := random.randf_range(-119.,-61.)
		if absf(rig.foot(x,z).y-y)>2.27:
			continue
		for k in random.randi_range(5,16):
			var p: Vector3 = rig.foot(x+random.randfn(0,1.23),z+random.randfn(0,1.2))
			var depth := y-p.y
			if depth>1.47 or p.y>y+3.2:
				continue
			var d := random.randf_range(.18,1.41)
			if k==0:
				d *= 2.42
			var size := Vector3(d,.45*d,.82*d)
			var id := 8+(i+k)%3
			if depth<.22 and k>=4 and i%3==0:
				id = 12
				size = Vector3(.83,1.82,1.)*d
			var yaw := Basis(Vector3.UP,random.randf()*TAU)
			add(id,Transform3D(yaw.scaled_local(size),p),Color(.75,.89,.93))
	for j: int in shore:
		var mat := Stone.material() if j!=12 else Plants.material()
		shore[j].publish(bank,"Bank%d"%j,mat,484. if j>=8 else 1160.)


func add(k: int,pose: Transform3D,tint: Color) -> void:
	if not shore.has(k):
		var layer := Batch.new()
		layer.template = sedge.mesh(1) if k==12 else Stone.build(k,k>=8)
		shore[k] = layer
	shore[k].add(pose,tint)


func feeder() -> void:
	# Power leaves the turbine hall via a crooked line on the east bank.
	var line: Array[Vector3] = [
		rig.foot(99.,-34.),rig.foot(141.,10.),rig.foot(194.,22.)]
	for i in line.size():
		rig.power(line[i],line[mini(i+1,line.size()-1)],21.54,i)
	var top := line[0]+Vector3.UP*19.7
	rig.cable(top,rig.foot(48.,-51.)+Vector3(30.5,28.,0.),4.31,.141)
	rig.cable(top+Vector3.BACK*2.,rig.foot(48.,-51.)+Vector3(30.5,25.3,0.),5.67,.105)
