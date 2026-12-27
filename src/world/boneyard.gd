extends RefCounted

const Stock = preload("res://world/model_stock.gd")

const METAL := "5a5350"
const BRASS := "c89044"
const RED := "873822"
var eye: OmniLight3D


func part(parent: Node3D, at: Vector3, size: Vector3, tint: String, round_shape := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var form: PrimitiveMesh = SphereMesh.new() if round_shape else BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.metallic = .59
	mat.roughness = .47
	form.material = mat
	node.mesh = form
	node.position = at
	node.scale = size
	parent.add_child(node)
	return node


func sign_at(parent: Node3D, text: String, at: Vector3) -> void:
	var sign := Label3D.new()
	sign.text = text
	sign.position = at
	sign.pixel_size = .0029
	sign.font_size = 52
	sign.modulate = Color("ffcc78")
	sign.layers = 1<<(preload("res://world/flight_path.gd").GUIDE_LAYER-1)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.visibility_range_end = 36.
	parent.add_child(sign)


func setup(game) -> void:
	var zone = game.get_parent()
	preload("res://world/depot_fittings.gd").furnish(zone)
	preload("res://world/freight_fittings.gd").new().dress(zone,game.cover_stacks)
	var robot: Node3D = zone.get_node("Ticket")
	var dealer: Node3D = zone.get_node("Dealer")
	if dealer.get_node("Mesh").visible:
		var coat := Stock.place(dealer,22,Vector3.DOWN,.46,1.79,105.)
		if coat:
			dealer.get_node("Mesh").hide()
			dealer.set_meta("placeholder_pending",false)
			dealer.set_meta("resolved_path",coat.get_meta("resolved_path"))
	if Stock.available(80):
		preload("res://world/ditch_dog.gd").new().setup(zone,game.player)
	var handy := Stock.place(robot,33,Vector3.DOWN*.59,0.,1.38,175.)
	if handy:
		robot.get_node("Mesh").hide()
		robot.set_meta("resolved_path",handy.get_meta("resolved_path"))
		robot.set_meta("placeholder_pending",false)
	elif robot.get_node("Mesh").visible:
		robot.get_node("Mesh").hide()
		part(robot,Vector3.ZERO,Vector3(.88,.74,.88),BRASS,true)
		part(robot,Vector3.DOWN*.39,Vector3(.31,.27,.31),METAL,true)
		for i in 3:
			var dir := Vector3.BACK.rotated(Vector3.UP,i*TAU/3)
			var head := dir*.36+Vector3.UP*.4
			part(robot,head*.8,Vector3(.11,.4,.11),METAL)
			part(robot,head,Vector3.ONE*.27,RED,true)
			part(robot,head+dir*.11,Vector3.ONE*.13,"b9ebee",true)
			part(robot,dir*.45,Vector3.ONE*.17,METAL,true)
			part(robot,dir*.51-Vector3.UP*.2,Vector3(.08,.4,.08),BRASS)
			part(robot,dir*.51-Vector3.UP*.43,Vector3(.16,.13,.16),METAL)
	eye = OmniLight3D.new()
	eye.position = Vector3(0,.33,.55)
	eye.omni_range = 1.6
	eye.light_color = Color("81dedd")
	robot.add_child(eye)
	sync(game)
	sign_at(robot,"RANDY",Vector3.UP*1.12)
	sign_at(game.car.bay.terminal,"VEHICLE BAY",Vector3.UP*1.5)
	sign_at(game.armory.bench,"WEAPON BENCH",Vector3.UP*1.4)
	sign_at(zone.get_node("Locomotive6"),"NO. 6    /    REACTOR",Vector3.UP*4.7)
	var rail := preload("res://world/verge.gd").new()
	rail.batch.template = BoxMesh.new()
	for side in [-1,1]:
		var last := Vector3.ZERO
		for j in 6:
			var foot := Vector3(-50+j*20,0,-16+side*6)
			var top := foot+Vector3.UP*7.6
			rail.beam(foot,top,.2,.2,METAL)
			rail.beam(top-Vector3.BACK*1.3,top+Vector3.BACK*1.3,.2,.19,RED)
			if j:
				var prev := last
				for k in range(1,11):
					var u := k*.1
					var point := last.lerp(top,u)-Vector3.UP*3.2*u*(1.-u)
					rail.beam(prev,point,.046,.046,"32291d")
					prev = point
			last = top
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	rail.batch.publish(zone,"Catenary",paint)


func sync(game) -> void:
	eye.visible = game.saves.deltas.sectors.get("boneyard",{}).has("randy_awake") or game.ticket.quest.stage!="available"
