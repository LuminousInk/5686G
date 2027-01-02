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
var fittings := {}
var fitting: MeshInstance3D
var rest := Vector3.ZERO
var seating: Tween
var dust: CPUParticles3D
var pantry_fabric: ShaderMaterial
var defense_ready_sign: Node3D
var defense_held_sign: Node3D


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
		k.weld(root)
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
		# The last piece settles into place when the work is done.
		k.weld(parts,[fittings[id]])
		k.weld(tags[id])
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
	# Keep actual existing world visuals (in particular the owner-approved
	# Mr. Handy and Claude yard). Only the camp-owned work orders are dressed;
	# no late archive mount can be hidden by this optional opening.
	return


func _locker(body: StaticBody3D) -> void:
	body.set_meta("camp","locker")
	# Visual-only open pantry, existing 1 x 1.8 x .6 m body/shape remains.
	# The optional original locker mount is an exact known scene path only.
	var root := k.pivot(body,"RationChest",Vector3.ZERO,PI)
	for child in body.get_children():
		if child is MeshInstance3D and child.name==&"Mesh":
			child.hide()
		elif child is Node3D and child.scene_file_path=="res://archive/prop/locker.gltf":
			child.hide()
	# Full-sized reclaimed open shelves make the solid original footprint legible.
	for side in [-1.,1.]:
		for z in [-.245,.245]:
			k.block(root,Vector3(.46*side,0,z),Vector3(.068,1.76,.065),"6c5841",.1,.009)
	for y in [-.83,-.405,.065,.84]:
		k.block(root,Vector3(0,y,0),Vector3(.94,.055,.54),"746449",0.,.008)
		for z in [-.273,.273]:
			k.block(root,Vector3(0,y,z),Vector3(.94,.067,.025),"483d2d",0.,.006)
	# Real open silhouette, not another closed locker; all visual nodes only.
	for z in [-.245,.245]:
		k.block(root,Vector3(0,.67,z),Vector3(.93,.038,.035),"80705b",.12,.006)
	# One pressed steel 20-L-style water can, visible cap and open grip.
	var can := k.pivot(root,"WaterJerrycan",Vector3(-.225,.094,0),-.035)
	var shell := k.block(can,Vector3(0,.263,0),Vector3(.385,.51,.245),"536450",.46,.039)
	shell.name="PressedCan"
	_pantry_can_finish(shell)
	k.block(can,Vector3(0,.027,0),Vector3(.358,.032,.219),"354437",.47,.011)
	k.block(can,Vector3(0,.506,0),Vector3(.338,.028,.208),"78816a",.55,.01)
	for x in [-.118,.118]:
		k.block(can,Vector3(x,.562,0),Vector3(.037,.094,.064),"495749",.48,.015)
	k.block(can,Vector3(0,.618,0),Vector3(.273,.038,.078),"65725b",.48,.015)
	k.tube(can,Vector3(.141,.505,0),Vector3(.141,.56,0),.039,"39423b",.76)
	k.tube(can,Vector3(.141,.558,0),Vector3(.141,.58,0),.046,"818273",.64)
	for side in [-1.,1.]:
		var z: float = .119*float(side)
		for slope in [-1.,1.]:
			var rib := k.block(can,Vector3(0,.254,z),Vector3(.365,.035,.018),"66745e",.48,.007)
			rib.rotation.z=slope*.86
		# Deliberately irregular chipped paint at pressed corners, not an automatic texture claim.
		for i in 5:
			var x := -.15+.075*i
			k.block(can,Vector3(x,.055+.009*sin(float(i)*2.1),.129*side),Vector3(.025+.009*float(i%2),.012,.003),"94816c",.44,.001)
		# Individual imperfect letter baselines/angles give a hand-painted mark.
		var paint := k.pivot(can,"WaterPaintFront" if side>0 else "WaterPaintBack",Vector3(0,.366,.133*side),0. if side>0 else PI)
		var letters := ["W","A","T","E","R"]
		for i in letters.size():
			var glyph := k.words(paint,Vector3((float(i)-2.)*.057,[.001,-.007,.005,-.002,.003][i],0),letters[i],.069,"e1dbc0")
			glyph.rotation.z=[-.09,.045,-.035,.075,-.065][i]
	# Real fabric packages with tapered, bulged and corrugated sewn edges.
	_pantry_sack(root,Vector3(.235,.094,-.06),.34,.39,.31,-.12,"CORN GRITS")
	_pantry_sack(root,Vector3(-.22,-.375,-.025),.37,.4,.38,.1,"CORN GRITS")
	_pantry_sack(root,Vector3(.22,-.375,.015),.34,.36,.37,-.17,"CORN GRITS")
	_pantry_sack(root,Vector3(-.22,-.8,0),.38,.36,.38,-.08,"CORN GRITS")
	# Open shallow tray, paper liner and individually recognizable dark dried strips.
	var tray := k.pivot(root,"BighornerJerky",Vector3(.225,-.76,0))
	k.block(tray,Vector3(0,.033,0),Vector3(.39,.055,.42),"8c6142",0.,.012)
	for z in [-.2,.2]:
		k.block(tray,Vector3(0,.081,z),Vector3(.39,.094,.028),"69452c",0.,.005)
	for x in [-.183,.183]:
		k.block(tray,Vector3(x,.081,0),Vector3(.028,.094,.394),"69452c",0.,.005)
	k.block(tray,Vector3(0,.069,0),Vector3(.338,.012,.36),"c0a079",0.,.003)
	for i in 7:
		var x := -.127+.041*i
		var strip := k.block(tray,Vector3(x,.113+.011*float(i%3),-.019+.025*sin(float(i)*1.4)),Vector3(.034+.008*float(i%2),.034,.239+.023*float(i%3)),["603526","814a30","713c27"][i%3],0.,.013)
		strip.rotation.y=.12*sin(float(i)*1.9)
		k.block(tray,strip.position+Vector3(0,.015,0),Vector3(.012,.007,.16),"ae7146",0.,.003)
	for side in [-1.,1.]:
		var mark := k.pivot(tray,"JerkyTagFront" if side>0 else "JerkyTagBack",Vector3(0,.083,.217*side),0. if side>0 else PI)
		k.words(mark,Vector3(0,.017,0),"BIGHORNER",.035,"eee0bd")
		k.words(mark,Vector3(0,-.021,0),"JERKY",.036,"eee0bd")
	k.lantern(root,Vector3(.207,.9,0),1.1)
	k.weld(root)


func _pantry_can_finish(part: MeshInstance3D) -> void:
	# Existing exact authenticated iron normal/ORM only, no new atlas or shared mutation.
	var normal_path := "res://rendering/materials/iron_normal.png"
	var orm_path := "res://rendering/materials/iron_orm.png"
	# Exact raw inputs and imported targets are sealed at release build time.
	# Imported PNG aliases in a normal exported package need not ship raw bytes.
	if OS.has_feature("editor") or FileAccess.file_exists(normal_path) or FileAccess.file_exists(orm_path):
		if FileAccess.get_sha256(normal_path)!="df222229fc06f60637239a8ba6948ba85daaafb7abc9786e57825da8120b6754" or FileAccess.get_sha256(orm_path)!="87817b9fd8d5ba8cb81616f9302b2d11d000a31ac0f05d92dc41ce4398a23f60":
			return
	if not ResourceLoader.exists(normal_path,"Texture2D") or not ResourceLoader.exists(orm_path,"Texture2D"):
		return
	var normal := ResourceLoader.load(normal_path,"Texture2D") as Texture2D
	var orm := ResourceLoader.load(orm_path,"Texture2D") as Texture2D
	if normal==null or orm==null or normal.get_size()!=Vector2(1024,1024) or orm.get_size()!=Vector2(1024,1024):
		return
	var skin := part.material_override.duplicate() as StandardMaterial3D
	skin.normal_enabled=true
	skin.normal_texture=normal
	skin.normal_scale=.36
	skin.roughness=1.
	skin.roughness_texture=orm
	skin.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	skin.ao_enabled=true
	skin.ao_texture=orm
	skin.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	skin.uv1_triplanar=true
	skin.uv1_scale=Vector3.ONE
	part.material_override=skin


func _pantry_sack(root: Node3D, at: Vector3, width: float, height: float, depth: float, yaw: float, text: String) -> void:
	var bag := k.pivot(root,"CornGritsSack",at,yaw)
	# Closed 12-sided loft through measured bulge/taper rings; corrugation
	# breaks the perfect cylinder and narrow top is tied like a fabric sack.
	var surf := SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [Vector2(.0,.69),Vector2(.09,.93),Vector2(.38,1.),Vector2(.69,.92),Vector2(.86,.64),Vector2(.96,.29),Vector2(1.,.22)]
	var points: Array[Vector3] = []
	for r in rings.size():
		for i in 12:
			var angle := TAU*float(i)/12.
			var bulge := 1.+.044*cos(angle*4.+float(r)*.61)+.027*sin(angle*5.-float(r)*1.2)
			points.append(Vector3(cos(angle)*width*.5*rings[r].y*bulge,height*rings[r].x,sin(angle)*depth*.5*rings[r].y*bulge))
	for r in rings.size()-1:
		for i in 12:
			var j := (i+1)%12
			# The wrapped side still has the original vertices. Give its last
			# edge U=1 instead of jumping back to zero across the final quad.
			var ids := [r*12+i,r*12+j,(r+1)*12+i,r*12+j,(r+1)*12+j,(r+1)*12+i]
			var us := [i,i+1,i,i+1,i+1,i]
			for corner in ids.size():
				var idx: int = ids[corner]
				surf.set_uv(Vector2(float(us[corner])/12.,float(floori(float(idx)/12.))/float(rings.size()-1)))
				surf.add_vertex(points[idx])
	for i in 12:
		var j := (i+1)%12
		for v in [Vector3.ZERO,points[j],points[i],Vector3.UP*height,points[72+i],points[72+j]]:
			surf.set_uv(Vector2(.5,.5))
			surf.add_vertex(v)
	surf.generate_normals()
	# Reuse the actual existing ward canvas finish and grain. Filled sacks
	# do not flap like the tent: lift=0 preserves exact authored geometry.
	# The four sacks share one material, with no new image or shader asset.
	if pantry_fabric==null:
		pantry_fabric = ShaderMaterial.new()
		pantry_fabric.shader = preload("res://first_watch/stage/canvas.gdshader")
		pantry_fabric.set_shader_parameter("grain",preload("res://first_watch/art/enamel.webp"))
		pantry_fabric.set_shader_parameter("cloth",Color("a79876"))
		pantry_fabric.set_shader_parameter("lift",0.0)
		pantry_fabric.set_shader_parameter("seams",1.0)
	var sack := k.mount(bag,surf.commit(),Vector3.ZERO,pantry_fabric)
	sack.name="BulgedFabric"
	k.tube(bag,Vector3.UP*height*.91,Vector3.UP*height*.95,width*.145,"6f5a3d",0.,1.)
	for side in [-1.,1.]:
		var seam := k.pivot(bag,"SackMarkFront" if side>0 else "SackMarkBack",Vector3(0,height*.47,depth*.515*side),0. if side>0 else PI)
		k.words(seam,Vector3(0,.04,0),text.get_slice(" ",0),.049,"514534")
		k.words(seam,Vector3(0,-.018,0),text.get_slice(" ",1),.049,"514534")
		for i in 5:
			k.block(seam,Vector3(-width*.29,-.07+.026*i,0),Vector3(.012,.009,.006),"746247",0.,.001)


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
	fittings.defense = k.block(root,Vector3(0,.53,.207),Vector3(1.95,.143,.086),k.GREEN,.42)
	fittings.defense.rotation.z = .38
	k.lantern(root,Vector3(.91,1.114,0),1.31)
	# Readable in-world completion state, on the real timber barricade.
	# Signs are visual-only, on its existing built root and within its
	# original outline. No new collision or placement.
	defense_ready_sign = k.pivot(root,"WatchReady",Vector3(-.40,.91,.26))
	placard(defense_ready_sign,Vector3.ZERO,"WATCH READY",.80)
	defense_held_sign = k.pivot(root,"WatchHeld",Vector3(-.40,.91,.26))
	placard(defense_held_sign,Vector3.ZERO,"SCOUTS HELD",.80)
	defense_held_sign.hide()
	collision.defense = k.solid(root,Vector3(0,.541,.046),Vector3(2.22,1.1,.298),"defense")


func _still(root: Node3D) -> void:
	k.prop(root,"barrel")
	for i in 6:
		var z := .12 if i%2 else -.12
		k.tube(root,Vector3(-.199,1.17+i*.069,z),Vector3(.199,1.17+i*.069,-z),.022,k.COPPER,.68)
	k.tube(root,Vector3(.224,1.51,-.12),Vector3(.42,.51,.21),.02,k.COPPER,.7)
	fittings.still = k.tube(root,Vector3(.45,.029,.239),Vector3(.45,.366,.239),.129,k.STEEL,.68,1.21)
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
	fittings.shelter = k.block(root,Vector3(0,2.,0),Vector3(1.71,.056,2.46),k.CANVAS)
	fittings.shelter.rotation.x = .13
	k.lantern(root,Vector3(.64,1.413,.834),.92)
	collision.shelter = k.solid(root,Vector3(0,.856,0),Vector3(1.51,1.71,2.104),"shelter")


func _status() -> void:
	if is_instance_valid(foreman):
		foreman.get_node("Online").visible = "randy" in complete
	if is_instance_valid(reactor):
		reactor.get_node("Online").visible = "reactor" in complete


# Only Field calls this after payment or collection. Never infer success
# from a sync, which also runs on travel and checkpoint restore.
func respond(id: String, site: Variant = null) -> void:
	if VfxParts.reduced_motion():
		return
	# The supply locker stays solid. Use its facing surface like a repair.
	if id=="locker":
		site = camp.aim_at(id)
	if id in bins and id!="locker":
		# The source has already disappeared. Leave the dust in the yard.
		dust = VfxParts.work_dust(self,to_local(bins[id].global_position)+Vector3.UP*.13,Vector3(.48,0,.4),true)
	elif id in fittings:
		_seat(fittings[id],Vector3.UP*.095)
		var foot := to_local(progress[id].global_position)+Vector3.UP*.06
		var span: Vector3 = collision[id].get_child(0).shape.size
		seating.tween_callback(_contact.bind(foot,span))
	elif site is Vector3:
		var at: Vector3 = site
		if id=="truck":
			# The original hub stays at the work site even when the truck
			# hands over to the driveable vehicle at the east bay.
			var wheel: MeshInstance3D = camp.pool.tires[id]
			at = wheel.to_global(wheel.get_aabb().get_center())
		else:
			var camera: Camera3D = camp.game.player.camera
			var eye := camera.global_position
			var skip := [camp.game.player.get_rid()]
			var hit := {}
			var parked: bool = id in camp.pool.tires
			if parked:
				# The fitted wheel can be on the far side. Shake dust off
				# the panel the player faced when they opened the work order.
				_seat(camp.pool.tires[id],Vector3.RIGHT*.08)
				hit = camp.game.ray(eye,eye-camera.global_basis.z*3.28,skip)
			if not hit or hit.collider.get_meta("camp","")!=id:
				hit = camp.game.ray(eye,site,skip)
			if hit and hit.collider.get_meta("camp","")==id:
				# Settle below the point of aim, along the face of the panel.
				at = hit.position+hit.normal*.09+Vector3.DOWN.slide(hit.normal)*(.30 if parked else .16)
		dust = VfxParts.work_dust(self,to_local(at),Vector3(.17,0,.12),true)
		dust.scale_amount_min = .46
		dust.scale_amount_max = .72
		dust.color.a = .24


func _seat(part: MeshInstance3D, offset: Vector3) -> void:
	fitting = part
	rest = part.position
	part.position += offset
	seating = part.create_tween()
	seating.tween_property(part,"position",rest,.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _contact(foot: Vector3, span: Vector3) -> void:
	if not VfxParts.reduced_motion():
		dust = VfxParts.work_dust(self,foot,span)


func sync(record: ConvoyState) -> void:
	if seating and seating.is_valid():
		seating.kill()
		fitting.position = rest
	if is_instance_valid(dust):
		dust.hide()
		dust.queue_free()
	complete = record.fixed
	_status()
	for id in progress:
		progress[id].visible = id in record.fixed
		tags[id].visible = id not in record.fixed
		collision[id].collision_layer = 1 if id in record.fixed else 0
	# Existing Day Four mechanic: only an already-built defense avoids
	# the Ironhide scout fight. If that actual fight was owed, never show
	# the successful preparation sign just because the wall was built later.
	if is_instance_valid(defense_ready_sign) and is_instance_valid(defense_held_sign):
		var held_watch: bool = "defense" in record.fixed and record.day>=4 and camp.game!=null and not camp.game.story.has("watch_scouts")
		defense_ready_sign.visible = "defense" in record.fixed and not held_watch
		defense_held_sign.visible = held_watch
	for id in bins:
		bins[id].visible = id not in record.found
		if id in collision:
			collision[id].collision_layer = 1 if bins[id].visible else 0
