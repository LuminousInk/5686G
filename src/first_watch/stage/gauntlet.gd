extends Node3D

# The same enamel, type and green glass extend from the world into the menu.
# Origin is between the clasp and the backplate. +Z faces the wearer.
const Kit = preload("res://first_watch/stage/hardware.gd")
const Actor = preload("res://first_watch/actors/actor.gd")
const SLEEVE = preload("res://first_watch/stage/sleeve.gdshader")
const ENAMEL = preload("res://first_watch/art/enamel.webp")
const RESIN = preload("res://first_watch/art/resin.webp")
const FACE = preload("res://first_watch/art/tomorrow-700.ttf")
const CODE = preload("res://first_watch/art/ibm-plex-mono-500.ttf")
const KEY := Vector3(.087,.032,.044)
const BLACK := "191d19"
const WEAVE := "4c4036"
const STRAP := "603e2a"
var k: Kit
var arm: Node3D
var button: MeshInstance3D
var dial: Label3D
var glass: MeshInstance3D
var bar: MeshInstance3D
var lamp: MeshInstance3D
var open: StandardMaterial3D
var closed: StandardMaterial3D


func build(kit: Kit) -> void:
	k = kit
	name = "TX77"
	_sleeve()
	_casework()
	_controls()
	burn(-1.)


func _skin(part: MeshInstance3D, tex: Texture2D, shine: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = .58
	mat.metallic = shine
	mat.metallic_specular = .23
	mat.uv1_scale = Vector3(2.24,2.24,1.)
	mat.uv1_offset = Vector3(.084,-.19,0)
	part.material_override = mat


func _casework() -> void:
	for x: float in [-.061,.061]:
		var a := Vector3(x-.016,0,-.059)
		k.tube(self,a,a+Vector3.RIGHT*.032,.061,STRAP)
		for edge: float in [-.002,.029]:
			var b := a+Vector3.RIGHT*edge
			k.tube(self,b,b+Vector3.RIGHT*.004,.0614,k.TRIM,.54)
		k.block(self,Vector3(x,-.058,-.026),Vector3(.038,.014,.036),k.STEEL,.79,.004)
	k.block(self,Vector3.ZERO,Vector3(.232,.135,.043),BLACK,.42,.017)
	var frame := k.block(self,Vector3(0,0,.019),Vector3(.24,.141,.041),k.IRON,.43,.019)
	_skin(frame,ENAMEL,.31)
	for x: float in [-.103,.103]:
		for y in [-.058,.058]:
			var b := Vector3(x,y,.0388)
			k.tube(self,b,b+Vector3.BACK*.003,.0047,k.STEEL,.76)
			k.block(self,b+Vector3.BACK*.003,Vector3(.007,.0012,.0012),BLACK,.59).rotation.z=x*10.+y*26.
	var ctr := Vector3(-.023,.006,.04)
	k.block(self,ctr,Vector3(.164,.105,.018),k.TRIM,.49,.008)
	k.block(self,ctr+Vector3.BACK*.002,Vector3(.162,.103,.02),BLACK,.41,.009)
	glass = k.block(self,ctr+Vector3.BACK*.006,Vector3(.152,.092,.014),"131a18",.26,.006)
	closed = k.finish("121b1a",.37)
	open = k.finish("13211c",.23,.38)
	dial = k.words(self,ctr+Vector3.BACK*.0134,"",.011,"94ff86")
	dial.font = FACE
	dial.shaded = false
	dial.line_spacing = 7.
	bar = k.block(self,ctr+Vector3(0,-.035,.0136),Vector3(.13,.003,.001),"94ff86")
	bar.material_override = k.finish("6de25e",.0,1.6)
	k.words(self,Vector3(-.065,-.0563,.0401),"TX-77",.012,k.IVORY).font = FACE
	for i in 9:
		var b := Vector3(-.023+i*.009,-.056,.0399)
		k.block(self,b,Vector3(.004,.012,.0018),BLACK,.0,.0008).rotation.z = -.23


func _controls() -> void:
	var base := Vector3(.087,.0,.04)
	k.tube(self,KEY-Vector3.BACK*.01,KEY+Vector3.BACK*.003,.021,k.IRON,.55)
	k.tube(self,KEY+Vector3.BACK*.003,KEY+Vector3.BACK*.006,.02,k.TRIM,.81,.96)
	k.tube(self,KEY+Vector3.BACK*.006,KEY+Vector3.BACK*.007,.017,BLACK)
	button = k.tube(self,KEY,KEY+Vector3.BACK*.015,.0157,"ac3216",.19,.88,.27)
	lamp = k.ball(self,base+Vector3(.0,-.002,.001),Vector3(.009,.009,.008),"f6bb62",.16,.84)
	for i in 2:
		var a := base+Vector3(0,-.023-i*.022,0)
		k.block(self,a,Vector3(.039,.019,.009),BLACK,.55,.003)
		var cap := k.block(self,a+Vector3.BACK*.004,Vector3(.036,.016,.012),k.DUST,.0,.003)
		_skin(cap,RESIN,.0)
		var mark := "+" if not i else "–"
		k.words(self,a+Vector3.BACK*.0103,mark,.01,k.IVORY).font = CODE
	var shaft := Vector3(.023,.068,.003)
	k.tube(self,shaft,shaft+Vector3.UP*.011,.011,k.STEEL,.74,.8)
	k.tube(self,shaft,shaft+Vector3.UP*.031,.0043,k.IRON,.45)


func _sleeve() -> void:
	arm = k.pivot(self,"Gauntlet")
	var end := Vector3(0,.0,-.06)
	k.tube(arm,end-Vector3.RIGHT*.395,end+Vector3.RIGHT*.103,.092,WEAVE,.0,.53)
	for x: float in [-.096,.096]:
		var base := end+Vector3.RIGHT*x
		k.tube(arm,base,base+Vector3.RIGHT*.011,.062,STRAP)
	var cuff := end-Vector3.RIGHT*.195
	var b := k.tube(arm,cuff-Vector3.RIGHT*.23,cuff+Vector3.RIGHT*.077,.103,"675449",.0,.682)
	var cloth := ShaderMaterial.new()
	cloth.shader = SLEEVE
	b.material_override = cloth
	k.tube(arm,cuff+Vector3.RIGHT*.026,cuff+Vector3.RIGHT*.067,.081,k.GREEN,.0,.965)
	k.tube(arm,cuff+Vector3.RIGHT*.038,cuff+Vector3.RIGHT*.052,.082,k.TRIM,.43)
	var hand := Actor.new()
	arm.add_child(hand)
	hand.dress({"body":1,"gloves":true})
	hand.facial_motion = false
	hand.anim.active = false
	hand.skel.reset_bone_poses()
	var index := hand.skel.find_bone("hand_l")
	var wrist := hand.skel.get_bone_global_rest(index).origin
	hand.basis = Basis(Vector3.RIGHT,1.69)*Basis(Vector3.UP,.11)
	hand.position = end+Vector3.RIGHT*.105-hand.basis*wrist
	hand.reach._fingers(hand.skel,"l",Basis.IDENTITY,1.055,1.)
	for part in hand.skel.get_children():
		if part is MeshInstance3D:
			part.visible = part.name=="Hands"
			if part.visible:
				part.material_override.albedo_color = Color("594a3e")
				part.material_override.roughness = .7
	var guard := k.block(arm,Vector3(.148,.003,-.035),Vector3(.039,.064,.013),k.GREEN,.0,.005)
	guard.rotation.y=.11
	for mark in [-.021,.0,.021]:
		k.block(guard,Vector3(.002,mark,.006),Vector3(.024,.003,.002),k.IRON,.12,.0008)


func burn(t: float) -> void:
	button.position = KEY+Vector3.BACK*(.0075-.006*smoothstep(.0,.091,t)*(1.-smoothstep(.156,.242,t)))
	dial.visible = t>.19
	bar.visible = t>.26
	glass.material_override = open if t>.125 else closed
	lamp.material_override = k.finish("86e566",.04,1.91) if t>.127 else k.finish("f2b25d",.08,1.36)
	var progress := maxf(.003,smoothstep(.26,1.53,t))
	bar.scale.x = progress
	bar.position.x = -.023-.065*(1.-progress)
	dial.text = "TX-77" if t<.61 else ("USER SCAN" if t<1.48 else "NEW USER\nDETECTED")
