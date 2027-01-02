extends Node3D

# Field repairs resolve against real stock. The flatbed hands back to the
# existing physics vehicle at the open east bay with room to turn.
const Kit = preload("res://first_watch/stage/hardware.gd")
const FLEET := {"truck":"hauler","pickup":"pickup","outrider":"outrider"}
const SCALE := {"truck":.88,"pickup":.92,"outrider":.91}
var k: Kit
var game
var rigs := {}
var jobs := {}
var tires := {}
var blocking := {}
var offroad := false
var parking := []


func build(kit: Kit, camp) -> void:
	k = kit
	game = camp.game
	for id in FLEET:
		var root: Node3D = camp.station(self,id)
		var hull := k.prop(root,FLEET[id],Vector3.ZERO,0.,SCALE[id])
		rigs[id] = hull
		var wheel := hull.get_node("FrontWheel_L") as MeshInstance3D
		tires[id] = wheel
		var jack := k.pivot(root,"Service")
		jobs[id] = jack
		var center := Vector3(.95,.44,1.16 if id=="truck" else 1.889)*float(SCALE[id])
		# Read the hub from the imported mesh, including its bind offset.
		if wheel:
			center = hull.transform * wheel.transform * wheel.get_aabb().get_center()
		k.tube(jack,center-Vector3.RIGHT*.25,center+Vector3.RIGHT*.024,.057,k.IRON,.52)
		k.tube(jack,center,center+Vector3.RIGHT*.091,.143,k.STEEL,.87,.84)
		k.tube(jack,center+Vector3.RIGHT*.09,center+Vector3.RIGHT*.134,.068,k.RED,.55)
		var base := Vector3(center.x,0,center.z)
		k.block(jack,base+Vector3.UP*.055,Vector3(.38,.111,.39),k.OAK,0,.013)
		k.tube(jack,base+Vector3.UP*.112,center,.147,k.RED,.43,.34)
		k.prop(jack,"wheel",base+Vector3(.479,.008,-.339),.4,1.13)
		k.weld(jack)
		k.shadow(root,Vector3.ZERO,3.8,6.57,.71)
		blocking[id] = k.solid(root,Vector3(0,.89,0),Vector3(2.07,1.78,4.58),id)
		if id=="truck":
			_litter(root)
			k.lamp(root,Vector3(1.6,2.72,2.16),"f2ab67",3.86,5.88)
		else:
			k.lantern(root,Vector3(1.33,.005,.74),1.14)
			k.lamp(root,Vector3(-.81,2.56,1.9),"92bfff",1.54,5.1)
		k.weld(root,[jack])
	if game:
		parking = [game.car.collision_layer, game.car.collision_mask]
		_adapt_fallback()


func _litter(root: Node3D) -> void:
	k.prop(root,"splinters",Vector3(1.03,.012,2.63),-.63)
	k.prop(root,"wheel",Vector3(.23,.04,2.55),.51,1.16)
	var jerry := k.pivot(root,"Jerrycan",Vector3(.85,.034,2.51),.34)
	k.block(jerry,Vector3(0,.21,0),Vector3(.312,.397,.151),k.RED,.48,.029)
	k.block(jerry,Vector3(.036,.457,0),Vector3(.184,.035,.05),k.RED,.45,.013)
	k.tube(jerry,Vector3(-.074,.388,0),Vector3(-.11,.487,0),.042,k.DARK,.4)
	for sign_x in [-1.,1.]:
		k.block(jerry,Vector3(.038+.074*sign_x,.424,0),Vector3(.029,.065,.05),k.RED,.45)
		k.block(jerry,Vector3(0,.2,.076),Vector3(.028,.296,.018),"b25339",.47,.006).rotation.z = .71*sign_x


func _adapt_fallback() -> void:
	# Keep a mounted archive vehicle intact. A clean checkout can still
	# recognise its own truck after the repair and keep the stock suspension.
	var body = game.car.body
	if body.model:
		return
	for part in body.get_children():
		if part is MeshInstance3D and part.mesh is BoxMesh:
			part.hide()
	var cover := k.prop(body,"hauler",Vector3(0,.079,.458))
	cover.scale = Vector3(.837,.717,1.)
	for node in ["FrontWheel_L","FrontWheel_R","BackWheels"]:
		cover.get_node(node).hide()
	for wheel in body.wheels:
		for piece in wheel.get_children():
			if piece is MeshInstance3D:
				piece.hide()
		var hub := k.prop(wheel,"wheel",Vector3(.173,0,0),0,1.61)
		hub.rotation.z = PI*.5


func sync(fixed: Array) -> void:
	for id in FLEET:
		tires[id].visible = id in fixed
		jobs[id].visible = id not in fixed
	rigs.truck.visible = "truck" not in fixed
	blocking.truck.collision_layer = 1 if rigs.truck.visible else 0
	if not game or offroad==rigs.truck.visible:
		return
	offroad = rigs.truck.visible
	var car = game.car
	car.visible = not offroad
	car.body.visible = not offroad
	car.collision_layer = 0 if offroad else parking[0]
	car.collision_mask = 0 if offroad else parking[1]
	car.freeze = offroad
	if not offroad:
		car.body.snap()
