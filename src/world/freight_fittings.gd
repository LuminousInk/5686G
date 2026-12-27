extends RefCounted

# Cover is authored in the depot mesh. Follow the same centres, stack count
# and rotation, leaving the original bodies and route clearances alone.
const Stock = preload("res://world/model_stock.gd")
const Kit = preload("res://world/civic.gd")
const PAINT := {"Oxide":"9c4931","Canary":"9e6d36","Ivory":"b5a481","Turquoise":"376461"}
const PIPE := "403b34"
const METAL := "695744"
const SAND := "d0b079"
var plates := Kit.new()
var trim := Kit.new()
var frame := Transform3D.IDENTITY
var root: Node3D
var roofs: Array[Vector3] = []


func supported(at: Vector3) -> bool:
	return roofs.any(func(p: Vector3) -> bool:
		return p.distance_squared_to(at)<.0001)



func dress(zone: Node3D,stacks: Array) -> void:
	# YardMoves replaces the baked stock and supplies its own hinges and latches.
	# Do not fit a second set of hardware to the new freight meshes.
	if ResourceLoader.exists("res://archive/freight/container_oxide.gltf","PackedScene") and \
			ResourceLoader.exists("res://archive/freight/boxcar_oxide.gltf","PackedScene"):
		return
	if stacks.is_empty():
		return
	roofs.clear()
	root = Node3D.new()
	root.name = "FreightYard"
	zone.add_child(root)
	for i in stacks.size():
		var stack: Array = stacks[i]
		roofs.append(Vector3(stack[0],stack[3],stack[1]))
		var direction := Basis(Vector3.UP,-PI*.5 if stack[2] else 0.)
		var tone: String = PAINT.get(stack[4],PIPE)
		for level in int(stack[3]):
			var origin := Vector3(stack[0],1.29+level*2.58,stack[1])
			var id := 27*i+level*173+14
			frame = Transform3D(direction*Basis(Vector3.UP,-PI*.5),origin-direction.x*3.)
			gate(tone,id)
			var sign_z := 1. if direction.z.dot(origin)<0. else -1.
			var turn := direction*Basis(Vector3.UP,PI if sign_z<0. else 0.)
			frame = Transform3D(turn,origin+direction.z*1.17*sign_z)
			flank(id)
			if level==0 and i%3==2:
				frame = Transform3D(direction*Basis(Vector3.UP,PI*.5),origin+direction.x*3.)
				text(Vector3(0.,.385,.047),"B R T   /   %03d"%id,.164)
	if supported(Vector3(3.6,1,18.6)) and supported(Vector3(8.2,2,20)):
		bay()
	plates.publish(root,"wayfinding",Vector3.ONE)
	var details := Node3D.new()
	details.name = "Hardware"
	root.add_child(details)
	trim.publish(details,"wayfinding",Vector3.ONE)
	for layer: MultiMeshInstance3D in details.find_children("*","MultiMeshInstance3D",false,false):
		layer.visibility_range_end = 87.
		layer.visibility_range_end_margin = 13.
	stock()


func piece(p: Vector3,size: Vector3,color: String,shape := "steel",roll := 0.) -> void:
	var kit := trim if size.length()<.85 else plates
	kit.place(shape,frame*p,size,color,frame.basis*Basis(Vector3.BACK,roll))


func text(p: Vector3,message: String,height: float,shade := "ebc897") -> void:
	var sign := Label3D.new()
	sign.transform = frame*Transform3D(Basis.IDENTITY,p)
	sign.text = message
	sign.font = preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
	sign.font_size = 54
	sign.pixel_size = height/43.
	sign.outline_size = 0
	sign.modulate = Color(shade)
	sign.double_sided = false
	sign.shaded = true
	sign.visibility_range_end = 64.
	sign.visibility_range_end_margin = 12.
	root.add_child(sign)


func gate(tone: String,id: int) -> void:
	piece(Vector3(0.,0.,.007),Vector3(2.32,2.55,.013),PIPE)
	for side: float in [-1.,1.]:
		piece(Vector3(.581*side,.0,.021),Vector3(1.108,2.347,.024),tone)
		piece(Vector3(1.141*side,0.,.026),Vector3(.078,2.58,.063),METAL)
		piece(Vector3(0.,1.217*side,.027),Vector3(2.377,.126,.055),METAL)
		for corner: float in [-1.,1.]:
			piece(Vector3(1.115*side,corner*1.213,.06),Vector3(.178,.143,.052),PIPE)
			piece(Vector3(1.116*side,corner*1.214,.087),Vector3(.071,.044,.009),"231c16")
		for i in 5:
			piece(Vector3(.57*side,(i-2)*.431,.038),Vector3(.977,.061,.019),tone)
		for i in 4:
			piece(Vector3(side*1.048,(i-1.5)*.651,.058),Vector3(.184,.074,.043),PIPE)
		for x: float in [.153,.916]:
			piece(Vector3(side*x,0.,.063),Vector3(.034,2.351,.034),"94816c","patinated")
			for y: float in [-1.119,-.46,.456,1.116]:
				piece(Vector3(side*x,y,.064),Vector3(.076,.064,.054),METAL)
			piece(Vector3(side*(.323 if x<.5 else .744),-.322,.092),
				Vector3(.379,.039,.032),PIPE,"steel",-.08*side)
		piece(Vector3(.574*side,-.303,.075),Vector3(.251,.159,.03),METAL)
		piece(Vector3(.588*side,-.306,.094),Vector3(.051,.094,.019),SAND)
	var worn := id%4==0
	piece(Vector3(.532,.726,.062),Vector3(.665,.279,.015),PIPE)
	text(Vector3(.531,.731,.072),"BRTU\n%06d"%(174700+id),.081)
	if worn:
		piece(Vector3(-.522,.642,.07),Vector3(.41,.41,.023),"b18042","steel",PI*.25)
		text(Vector3(-.522,.654,.086),"!",.236,PIPE)
	else:
		text(Vector3(-.538,.669,.054),"HIGH\nCUBE",.103)
	for i in 4:
		piece(Vector3(-.541,-.805+.054*i,.058),Vector3(.372,.022,.028),PIPE)


func flank(id: int) -> void:
	for i in range(-6,7):
		if posmod(id+i*5,9)>1:
			piece(Vector3(i*.435-.055,0.,.03),Vector3(.017,2.29,.02),METAL)
		piece(Vector3(i*.435,-1.154,.061),Vector3(.19,.047,.013),SAND if i%2 else "892f1b")
	for side: float in [-1.,1.]:
		piece(Vector3(2.9*side,0.,.061),Vector3(.085,2.561,.041),PIPE)
	var x := -1.83 if id%3 else 1.83
	piece(Vector3(x,.792,.047),Vector3(1.579,.537,.021),PIPE)
	text(Vector3(x,.804,.062),"BRAZOS   /   %03d"%id,.141)
	for i in 3:
		piece(Vector3(-x-.34+i*.189,-.798,.049),Vector3(.119,.306,.02),
			"ba883f","steel",-.43)


func bay() -> void:
	# Bolt the sign to the container over the weapon bench. Nothing projects
	# down into the AI lanes or the workbench interaction radius.
	frame = Transform3D(Basis(Vector3.UP,PI),Vector3(8.2,2.844,18.709))
	piece(Vector3.ZERO,Vector3(4.818,.664,.116),PIPE)
	piece(Vector3(0.,0.,.073),Vector3(4.663,.535,.047),"305050")
	text(Vector3(.008,.006,.1),"R E P A I R S    /    0 6",.274)
	for end: float in [-1.,1.]:
		piece(Vector3(end*2.115,.0,.132),Vector3(.297,.283,.042),"ac792d","steel",PI*.25)
		piece(Vector3(end*2.115,.0,.167),Vector3(.139,.046,.023),PIPE)
		piece(Vector3(end*1.338,.376,.211),Vector3(.034,.041,.463),METAL)
		piece(Vector3(end*1.338,.327,.431),Vector3(.186,.109,.194),PIPE,"calotte")
		piece(Vector3(end*1.338,.342,.429),Vector3(.131,.065,.131),"f5bd75","lamp")
	var posts := [Vector3(4.628,2.605,15.822),Vector3(10.863,5.165,18.961)]
	for i in 2:
		var pole: Vector3 = posts[i]
		plates.place("patinated",pole+Vector3.UP*1.071,Vector3(.127,2.219,.127),METAL)
		plates.place("steel",pole+Vector3.UP*1.704,Vector3(.105,.101,1.515),PIPE)
		for end: float in [-1.,1.]:
			plates.place("patinated",pole+Vector3(0.,1.79,end*.632),Vector3(.111,.136,.111),SAND)
	for s: float in [-1.,1.]:
		var offset := Vector3(0.,1.85,s*.632)
		var last: Vector3 = posts[0]+offset
		for i in range(1,15):
			var t := float(i)/14.
			var p: Vector3 = posts[0].lerp(posts[1],t)+offset-Vector3.UP*((3.8+s*.88)*t*(1.-t))
			preload("res://vehicles/coachwork.gd").bar(trim,last,p,.014,PIPE)
			last = p
	preload("res://world/mineworks.gd").pennant(root,posts[1]+Vector3.UP*1.631,.739)


func stock() -> void:
	# Loose components from the downloaded salvage shed, tied to the actual
	# stack heights. Keep the ground lanes clear for the vehicle and ambush.
	for row: Array in [
			[4.13,2.601,16.39,"RedBarrel_LOD2",.948,Vector3(3.6,1,18.6)],
			[3.43,2.601,16.11,"BlueBarrel_LOD2",.959,Vector3(3.6,1,18.6)],
			[-2.94,5.181,16.593,"BlueBarrel_LOD2",.928,Vector3(-3.6,2,18.6)],
			[-8.51,2.601,19.73,"RedBarrel_LOD2",.951,Vector3(-8.2,1,20)],
			[16.27,5.181,33.19,"RedBarrel_LOD2",.974,Vector3(16,2,33)]]:
		if not supported(row[5]):
			continue
		Stock.place(root,54,Vector3(row[0],row[1],row[2]),row[0],row[4],113.,row[3])
	if supported(Vector3(3.6,1,18.6)):
		for j in 3:
			Stock.place(root,54,Vector3(3.04,2.602+.238*j,17.27),.371+1.41*j,.759,88.,"Tyre_LOD2")
	if not supported(Vector3(8.2,2,20)):
		return
	Stock.place(root,71,Vector3(9.26,5.181,19.722),.114,1.103,118.)
	Stock.place(root,71,Vector3(8.149,5.181,19.948),-.087,.807,106.)
	Stock.place(root,65,Vector3(8.142,5.747,19.962),PI,.527,63.)
