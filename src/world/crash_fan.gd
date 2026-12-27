extends RefCounted

# Parallel furrows cut into the alluvium beside the old hoist. The larger
# spoil bank catches the low wing. Fragments fan out past the nose.
const Batch = preload("res://world/static_batch.gd")
const Stone = preload("res://world/sediment.gd")
const Scrub = preload("res://world/dry_scrub.gd")
const Stock = preload("res://world/model_stock.gd")
const PAINT := ["723c2a","b48952","62665e","3b302e","372c25"]
const CENTER := Vector2(-11.,10.)
const TURN := .50615
var rig
var patches := {}
var scrub := Scrub.new()
var rng := RandomNumberGenerator.new()


func grade(x: float,z: float) -> Vector3:
	var local := CENTER+Vector2(x,z).rotated(-TURN)
	return rig.foot(local.x,local.y)


func scatter(id: int,point: Vector3,span: Vector3,tint: Color) -> void:
	if not patches.has(id):
		var group := Batch.new()
		group.template = Stone.build(id,true) if id<7 else scrub.mesh(id-7)
		patches[id] = group
	var dir := Basis(Vector3.UP,rng.randf_range(-PI,PI))
	patches[id].add(Transform3D(dir.scaled_local(span),point),tint)


func rock(at: Vector3,radius: float,burn := false) -> void:
	var tint := Color("5c4435") if burn else Color("ae7750")
	tint = tint.lerp(Color("dcc39a"),rng.randf()*.29)
	var shape := Vector3(radius,radius*rng.randf_range(.32,1.16),radius*rng.randf_range(.55,1.3))
	scatter(rng.randi_range(0,5),at,shape,tint)


func build(works) -> void:
	rig = works
	rng.seed = 7831
	var right := Vector3.RIGHT.rotated(Vector3.UP,TURN)
	var nose := Vector3.BACK.rotated(Vector3.UP,TURN)
	# Two sliding skid marks, narrowing to a point behind the tail.
	for side: float in [-1.,1.]:
		for i in 25:
			var t := float(i)/24.
			var x := side*(1.19+sin(t*3.)*.32)+rng.randf_range(-.15,.15)
			var p := grade(x,2.3-11.6*t)
			var scale := (.62-.36*t)*rng.randf_range(.69,1.11)
			scatter(i%5,p,Vector3(scale,.08,scale*1.31),Color("55392c"))
			rock(p+right*side*.43,scale*rng.randf_range(.21,.79),true)
		for i in 19:
			var q := grade(side*rng.randf_range(1.18,2.07),rng.randf_range(-2.45,2.3))
			rock(q,rng.randf_range(.24,.86),true)
	for i in 14:
		var p := grade(rng.randf_range(2.5,4.1),rng.randf_range(2.04,3.3))
		rock(p,rng.randf_range(.34,.87))
	for i in 90:
		var range_z := rng.randf_range(-2.1,6.5)
		var p := grade(rng.randf_range(-6.2,6.7),range_z)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-.4,.4),i*.73,rng.randf_range(-.34,.34)))
		var span := Vector3(rng.randf_range(.06,.54),.035,rng.randf_range(.04,.3))
		rig.kit.place("steel",p+Vector3.UP*.042,span,PAINT[i%5],tilt)
		rock(p+right*.34,rng.randf_range(.027,.165),i%4==0)
	# Split cowling and exposed ribs. Keep the approach to the crate clear.
	var rim := grade(-3.5,5.15)
	for j in 7:
		var edge := rim+right*(j*.32)+Vector3.UP*(.84-.055*pow(j-3.,2.))
		rig.bar(edge,edge+nose*.92,.17,"8f6941")
		rig.bar(edge,rim+right*(j*.32),.065,"42372f")
	var end := grade(-.81,2.98)
	rig.cable(rim+Vector3.UP*.5,end+Vector3.UP*.34,.52,.04)
	for i in 130:
		var side := 1. if i%2 else -1.
		var x := rng.randf_range(4.4,9.47)*side
		var p := grade(x,rng.randf_range(-7.,9.1))
		var size := rng.randf_range(.19,.86)
		if i%4==0:
			rock(p,.23*size)
		else:
			var id := 9 if i%7==0 else (8 if i%5==0 else 1)
			scatter(7+id,p,Vector3.ONE*size,Color("c5ad87"))
	for id: int in patches:
		var material := Stone.material() if id<7 else Scrub.material()
		patches[id].publish(rig.layout.root,"CrashFan",material,151.)
	var root: Node3D = rig.layout.root
	for i in 3:
		var p := grade(-4.65+i*.79,-2.43+sin(i*4.))
		Stock.place(root,54,p-Vector3.UP*.06,i*.72,.82,114.,"Tyre_LOD2")
	var bin := Stock.place(root,54,grade(-5.37,-1.9),.27,1.05,152.,"RedBarrel_LOD2")
	Stock.solid(bin,Vector3(.53,.92,.53))
	rig = null
