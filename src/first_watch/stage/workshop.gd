extends Node3D

# Buildable sites retain their worktable. State switches the construction,
# signs, lights and available interaction together, including after a load.
const Kit = preload("res://first_watch/stage/hardware.gd")
const MARKS := {"pallet":"TIMBER","tires":"RUBBER","barrel":"FUEL","breaker":"BREAKERS",
	"crate":"SPARES","drain":"PUMP","locker":"RATIONS"}
const PROJECTS := {"still":"STILL","defense":"BARRICADE","shelter":"BUNKS"}
var k: Kit
var camp
var bins := {}
var progress := {}
var tags := {}
var collision := {}
var complete := []
var foreman: Node3D
var reactor: Node3D


func build(kit: Kit, base) -> void:
	k = kit
	camp = base
	for id in MARKS:
		var root: Node3D = camp.station(self,id)
		bins[id] = root
		if id=="locker":
			continue
		_salvage(id,root)
		var height := .71 if id!="barrel" else 1.15
		var span := Vector3(.72,height,.67)
		collision[id] = k.solid(root,Vector3(0,height*.5,0),span,id)
		k.shadow(root,Vector3.ZERO,1.61,1.61)
		placard(root,Vector3(0,height-.236,.38),MARKS[id])
	for id in PROJECTS:
		var root: Node3D = camp.station(self,id)
		var parts := k.pivot(root,"Built")
		progress[id] = parts
		tags[id] = k.pivot(root,"Survey")
		k.prop(tags[id],"splinters",Vector3.ZERO,.43,.76)
		k.tube(tags[id],Vector3.ZERO,Vector3.UP*.91,.034,k.OAK)
		placard(tags[id],Vector3(0,.812,.033),PROJECTS[id])
		k.shadow(root,Vector3.ZERO,1.85,1.55)
		match id:
			"still": _still(parts)
			"defense": _wall(parts)
			"shelter": _berths(parts)
	if camp.game:
		var world = camp.game.corridor
		world.sectors.instantiated.connect(_bind)
		if world.sectors.loaded.has("boneyard"):
			for child in world.sectors.loaded.boneyard.get_children():
				_bind("boneyard",child)
		_locker(camp.game.get_parent().get_node("SupplyLocker"))


func _bind(zone: String, body: Node) -> void:
	if zone!="boneyard" or not body.has_meta("asset_tag") or body.has_meta("watch_dressed"):
		return
	var tag: String = body.get_meta("asset_tag")
	if tag not in ["npc.mr_handy_randy","prop.reactor_core","prop.freight_crate","prop.generator","landmark.engine_bay_3"]:
		return
	body.set_meta("watch_dressed",true)
	if tag in ["npc.mr_handy_randy","prop.reactor_core"]:
		body.set_meta("camp","randy" if tag=="npc.mr_handy_randy" else "reactor")
	for child in body.get_children():
		if child is Label3D:
			child.hide()
	if not body.get_meta("placeholder_pending",false):
		return
	body.get_node("VisualRoot").hide()
	var root := k.pivot(body,"LocalKit")
	match tag:
		"npc.mr_handy_randy": _cart(root)
		"prop.reactor_core": _power(root)
		"landmark.engine_bay_3":
			k.block(root,Vector3(0,.24,0),Vector3(2.,.48,.102),k.GREEN,.3,.028)
			k.words(root,Vector3(0,.24,.06),"BRAZOS     06",.214,k.IVORY)
		"prop.generator": _generator(root)
		"prop.freight_crate":
			k.prop(root,"case",Vector3.ZERO,.07,1.25)
			k.prop(root,"case",Vector3(0,.507,0),-.09,.88)
	_status()


func _locker(body: StaticBody3D) -> void:
	body.set_meta("camp","locker")
	var root := k.pivot(body,"RationChest",Vector3.ZERO,PI)
	# The original collider spans the whole locker about its center.
	for sign_x in [-1.,1.]:
		var panel := Vector3(.242*sign_x,0,.311)
		k.block(root,panel,Vector3(.46,1.73,.042),k.GREEN,.38,.013)
		for i in 6:
			k.block(root,panel+Vector3(0,.49+.041*i,.025),Vector3(.27,.018,.022),k.IRON,.45,.006)
		k.block(root,panel+Vector3(-.155*sign_x,.03,.037),Vector3(.036,.211,.06),k.STEEL,.69,.01)
		k.words(root,panel+Vector3(0,.317,.027),"WATER" if sign_x<0 else "RATIONS",.062)
	k.lantern(root,Vector3(.207,.9,0),1.1)


func placard(root: Node3D, at: Vector3, text: String, wide := .561) -> void:
	k.block(root,at,Vector3(wide,.179,.038),k.GREEN,.46,.012)
	k.block(root,at+Vector3(0,.068,.021),Vector3(wide-.021,.009,.004),k.TRIM)
	k.words(root,at+Vector3(0,-.012,.021),text,.072)


func _salvage(id: String, root: Node3D) -> void:
	match id:
		"pallet":
			for i in 4:
				k.prop(root,"skid",Vector3(0,.142*i,0),1.54+i*.025,.94)
			k.prop(root,"splinters",Vector3(.076,.554,.001),-.89,.87)
		"tires":
			k.prop(root,"tires",Vector3.ZERO,.104,1.19)
			k.prop(root,"wheel",Vector3(-.48,.0,-.104),.217)
		"barrel":
			k.prop(root,"barrel")
			k.prop(root,"barrel",Vector3(.26,0,-.603),.7,.87)
		"breaker","crate":
			k.prop(root,"case",Vector3.ZERO,-.046,1.08)
			k.prop(root,"case",Vector3(.06,.448,0),.226,.738)
			if id=="breaker":
				for i in 5:
					k.tube(root,Vector3(-.136+i*.069,.754,0),Vector3(-.136+i*.069,.859,0),.026,k.COPPER,.48)
		"drain":
			k.prop(root,"skid",Vector3.ZERO,-.047,.71)
			_generator(k.pivot(root,"Pump",Vector3.UP*.099))
	k.lamp(root,Vector3(.2,1.44,.394),"fff1be",.42,2.45)


func _generator(root: Node3D) -> void:
	k.block(root,Vector3(0,.348,0),Vector3(.653,.663,.562),k.RED,.32,.046)
	for i in 7:
		k.block(root,Vector3(0,.138+.066*i,.278),Vector3(.508,.049,.061),k.IRON,.57,.009)
	k.tube(root,Vector3(.216,.49,-.14),Vector3(.216,1.08,-.14),.041,k.IRON,.73)
	k.block(root,Vector3(-.062,.714,.025),Vector3(.424,.146,.383),k.IRON,.41,.023)
	k.tube(root,Vector3(-.063,.792,0),Vector3(-.063,.821,0),.055,k.TRIM,.71)


func _cart(root: Node3D) -> void:
	# A maintenance trolley built around a railway switch. One inspection
	# lens, a bell and the shop's battered punch clock.
	k.shadow(root,Vector3.ZERO,1.3,1.12)
	for sign_x in [-1.,1.]:
		var d := Vector3(.24*sign_x,.207,0)
		k.tube(root,d,d+Vector3.RIGHT*sign_x*.126,.204,k.DARK,.2)
		k.tube(root,d,d+Vector3.RIGHT*sign_x*.142,.129,k.TRIM,.69)
	k.block(root,Vector3(0,.468,0),Vector3(.559,.486,.559),k.OVERALL,.61,.056)
	k.tube(root,Vector3.UP*.634,Vector3.UP*1.12,.121,k.STEEL,.8)
	k.block(root,Vector3(0,1.096,0),Vector3(.61,.409,.516),"b37c37",.51,.086)
	k.tube(root,Vector3.UP*1.288,Vector3.UP*1.522,.074,k.IRON,.73)
	k.tube(root,Vector3.UP*1.47,Vector3.UP*1.63,.158,k.TRIM,.78,.29)
	k.words(root,Vector3(0,.515,.286),"RANDY",.074)
	for i in 4:
		k.tube(root,Vector3(0,.719+i*.059,0),Vector3(0,.739+i*.059,0),.148,k.IRON,.76)
	foreman = k.pivot(root,"Head",Vector3.UP*1.104)
	k.tube(foreman,Vector3(0,0,.223),Vector3(0,0,.313),.152,k.IRON,.57)
	led(foreman,Vector3(0,0,.316),.106)


func led(root: Node3D, at: Vector3, radius: float) -> void:
	k.ball(root,at,Vector3(radius*2,radius*2,radius*.76),"543626")
	var lens := k.ball(root,at+Vector3(0,0,.009),Vector3(radius*2,radius*2,radius*.83),"91ffe0",.2,2.1)
	lens.name = "Online"
	k.lamp(lens,Vector3(0,0,.13),"7bffdd",.62,1.79)


func _power(root: Node3D) -> void:
	k.block(root,Vector3(0,.74,0),Vector3(1.08,1.454,.84),k.OVERALL,.5,.076)
	for i in 9:
		k.block(root,Vector3(.225,.309+.064*i,.41),Vector3(.416,.046,.089),k.IRON,.54,.02)
	for side in [-1.,1.]:
		k.tube(root,Vector3(.55*side,.068,0),Vector3(.55*side,1.41,0),.066,k.COPPER,.64)
	k.block(root,Vector3(0,1.167,.416),Vector3(.92,.34,.122),k.IRON,.47,.031)
	k.words(root,Vector3(-.109,1.166,.482),"FUSION  06",.101,k.TRIM)
	k.tube(root,Vector3(-.216,.212,.461),Vector3(-.216,.892,.461),.105,k.LENS,.22,1.,1.36)
	reactor = root
	led(root,Vector3(.318,1.172,.492),.071)
	k.lamp(root,Vector3(-.28,1.02,.82),"ffbd68",1.16,2.8)


func _wall(root: Node3D) -> void:
	for x in [-.92,.0,.92]:
		k.block(root,Vector3(x,.547,0),Vector3(.128,1.121,.128),k.LEATHER,0,.013)
	for i in 5:
		k.block(root,Vector3(0,.144+i*.207,.086),Vector3(2.2,.18,.116),k.OAK,0,.018)
	k.block(root,Vector3(0,.53,.207),Vector3(1.95,.143,.086),k.GREEN,.42).rotation.z = .38
	k.lantern(root,Vector3(.91,1.114,0),1.31)
	collision.defense = k.solid(root,Vector3(0,.541,.046),Vector3(2.22,1.1,.298),"defense")


func _still(root: Node3D) -> void:
	k.prop(root,"barrel")
	for i in 6:
		var z := .12 if i%2 else -.12
		k.tube(root,Vector3(-.199,1.17+i*.069,z),Vector3(.199,1.17+i*.069,-z),.022,k.COPPER,.68)
	k.tube(root,Vector3(.224,1.51,-.12),Vector3(.42,.51,.21),.02,k.COPPER,.7)
	k.tube(root,Vector3(.45,.029,.239),Vector3(.45,.366,.239),.129,k.STEEL,.68,1.21)
	placard(root,Vector3(0,.734,.362),"DRINK")
	k.lamp(root,Vector3(.443,1.39,.52),"acdbff",1.55,3.1)
	collision.still = k.solid(root,Vector3(0,.63,0),Vector3(.79,1.27,.74),"still")


func _berths(root: Node3D) -> void:
	for x in [-.731,.731]:
		for z in [-1.,1.]:
			k.tube(root,Vector3(x,0,z),Vector3(x,2.-z*.13,z),.037,k.OAK)
	for y in [.42,1.21]:
		k.block(root,Vector3(0,y,0),Vector3(1.473,.106,2.097),k.OAK,0,.016)
		k.block(root,Vector3(0,y+.094,0),Vector3(1.407,.169,2.022),k.GREEN,0,.066)
		k.block(root,Vector3(0,y+.183,-.621),Vector3(.972,.158,.452),k.CANVAS,0,.076)
	k.block(root,Vector3(0,2.,0),Vector3(1.71,.056,2.46),k.CANVAS).rotation.x = .13
	k.lantern(root,Vector3(.64,1.413,.834),.92)
	collision.shelter = k.solid(root,Vector3(0,.856,0),Vector3(1.51,1.71,2.104),"shelter")


func _status() -> void:
	if is_instance_valid(foreman):
		foreman.get_node("Online").visible = "randy" in complete
	if is_instance_valid(reactor):
		reactor.get_node("Online").visible = "reactor" in complete


func sync(record: ConvoyState) -> void:
	complete = record.fixed
	_status()
	for id in progress:
		progress[id].visible = id in record.fixed
		tags[id].visible = id not in record.fixed
		collision[id].collision_layer = 1 if id in record.fixed else 0
	for id in bins:
		bins[id].visible = id not in record.found
		if id in collision:
			collision[id].collision_layer = 1 if bins[id].visible else 0
