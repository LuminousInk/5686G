extends RefCounted

# Compact service lots. +Z is the driveway. Reuse the travel plaza, Wattz,
# cavern and Stockyards archive slots while keeping the walkable voids open.
const Civic = preload("res://world/civic.gd")
const SLOTS := {
	"rocket":["landmark.red_rocket","LS-E4904FCDBD",Vector3(17,10,11)],
	"board":["landmark.wattz_billboard","LS-D138D52371",Vector3(14,8,1.4)],
	"market":["landmark.travel_store","LS-C8D230AE38",Vector3(14,4,8)],
	"rest":["landmark.shelter_lintel","LS-29F81A07DC",Vector3(10,3.6,6)],
	"pump":["prop.fuel_pump_row","LS-0FEAD66547",Vector3(.65,1.75,.5)],
	"counter":["prop.counter","LS-66992DD285",Vector3(1.4,.76,.7)]
}
const OIL := "262f32"
const RUST := "9c4f32"
const RED := "e64126"
const IVORY := "f4dfaf"
const STRAW := "fbb047"
const TURQUOISE := "378085"
const LAMP := "ffcf77"
var kit
var pivot: Node3D
var resolver
var key: String
var rng := RandomNumberGenerator.new()


func build(root: Node3D, world, kind: String, caption: String, seed_id: int) -> void:
	resolver = world.resolver
	key = "roadside_%s_%s" % [kind,seed_id]
	rng.seed = seed_id
	if not begin(root,kind,caption,Vector3.ZERO,key):
		return
	match kind:
		"board": board(caption)
		"rocket": rocket(caption)
		"market": market(caption)
		"rest": rest(caption)
	if kind!="board":
		service_yard(kind,seed_id)
	kit.publish(pivot,kind,SLOTS[kind][2])
	if kind=="rocket":
		for side in [-1,1]:
			for lane in [-1,1]:
				pump(root,side,lane)
	if kind in ["market","rest"]:
		for side in [-1,1]:
			counter(root,side,kind=="market",caption=="WACO IRON EXCHANGE")


func begin(root: Node3D, kind: String, caption: String, at: Vector3, id: String) -> bool:
	var slot: Array = SLOTS[kind]
	var spec: Dictionary = resolver.spec(slot[0],slot[2],Color(RUST),caption)
	spec.ls_tag = slot[1]
	spec.instance_id = id
	spec.resolved = resolver.lookup(spec)
	if not spec.resolved.is_empty():
		var model: Node3D = resolver.create(spec)
		model.position = at
		root.add_child(model)
		return false
	var body := StaticBody3D.new()
	body.name = id
	body.position = at
	resolver.tag(body,spec,"")
	body.set_meta("label",caption)
	pivot = Node3D.new()
	pivot.name = "VisualRoot"
	body.add_child(pivot)
	root.add_child(body)
	kit = Civic.new()
	return true


func part(pos: Vector3, size: Vector3, tint: String, solid := false, style := "stone", angle := 0.) -> void:
	kit.place(style,pos,size,tint,Basis(Vector3.BACK,deg_to_rad(angle)))
	if solid:
		kit.boxes.append([pos,size])


func label(words: String, at: Vector3, width: float, height: float, color := IVORY) -> void:
	var sign := Label3D.new()
	sign.font = preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")
	sign.text = words.to_upper()
	sign.font_size = 96
	var span := sign.font.get_string_size(sign.text,HORIZONTAL_ALIGNMENT_LEFT,-1,96).x
	sign.pixel_size = minf(height / 96.,width / maxf(1.,span))
	sign.outline_size = 6
	sign.position = at
	sign.modulate = Color(color)
	sign.visibility_range_end = 240
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(sign)


func board(caption: String) -> void:
	var face: String = [TURQUOISE,RED,"375562","823f29"][rng.randi_range(0,3)]
	for side in [-1,1]:
		part(Vector3(side*4,2.8,0),Vector3(.32,9.6,.38),RUST,true)
		part(Vector3(side*4,-.45,0),Vector3(.85,1.75,.91),OIL,true)
		part(Vector3(0,5,-.34),Vector3(.17,9.3,.15),RUST,false,"stone",side*59.)
	part(Vector3(0,6.1,0),Vector3(13.8,4.1,.18),OIL,true)
	for i in 18:
		var x := (i-8.5)*.75
		part(Vector3(x,6.1,.11),Vector3(.743,3.81,.09),face)
		if i%3==0:
			part(Vector3(x,6.1,-.17),Vector3(.1,4.15,.12),RUST)
	for y in [4.39,7.81]:
		part(Vector3(0,y,.17),Vector3(13.17,.07,.03),IVORY)
	# A rising sun and four horizontal bands of prairie.
	part(Vector3(-4.68,6.45,.17),Vector3(2,2,.17),STRAW,false,"round")
	for i in 4:
		part(Vector3(-4.68,5+i*.24,.3),Vector3(3.1-i*.27,.17,.04),IVORY)
	label(caption,Vector3(1.61,6.36,.23),9.15,1.46)
	label("T E X A S    /    T R A V E L   B U R E A U",Vector3(1.6,5.1,.23),8.52,.39,STRAW)
	part(Vector3(0,3.96,.39),Vector3(13.7,.12,1.15),RUST,true)
	for x in [-5,0,5]:
		part(Vector3(x,4.1,.83),Vector3(.91,.24,.16),OIL)
		part(Vector3(x,4.25,.83),Vector3(.77,.04,.1),LAMP,false,"lamp")


func rocket(caption: String) -> void:
	# Open apron between the two pump islands. The maintenance bay stays sealed.
	part(Vector3(0,-.59,0),Vector3(16.7,1.42,11.3),"90846e",true)
	part(Vector3(0,2,-3.31),Vector3(13,3.8,3.9),IVORY,true)
	part(Vector3(0,3.99,-3.3),Vector3(13.42,.26,4.2),TURQUOISE,true)
	part(Vector3(-3.3,1.87,-1.3),Vector3(5.1,3.3,.18),OIL)
	for i in 12:
		part(Vector3(-3.3,.31+i*.25,-1.18),Vector3(4.87,.217,.12),RUST if i<3 else TURQUOISE)
	for x in [1,2.88,4.76]:
		part(Vector3(x,2,-1.29),Vector3(1.75,1.75,.16),OIL)
		part(Vector3(x,2.28,-1.2),Vector3(1.74,.045,.05),IVORY)
	part(Vector3(0,4.56,1.26),Vector3(16,.57,7.4),RED,true)
	part(Vector3(0,4.56,4.99),Vector3(16,.13,.07),IVORY)
	part(Vector3(0,5.43,4.48),Vector3(8.24,1.36,.26),OIL)
	label("RED ROCKET",Vector3(0,5.45,4.65),7.95,1.21,"ff6643")
	label(caption,Vector3(2.94,3.43,-1.19),5.63,.52,OIL)
	for side in [-1,1]:
		var x: float = side*4.9
		part(Vector3(x,.21,1.78),Vector3(1.58,.18,5.1),IVORY,true)
		part(Vector3(x,2.34,1.78),Vector3(.33,4.1,.47),RED,true)
		for arm in [-1,1]:
			part(Vector3(x+.52*arm,3.45,1.78),Vector3(.22,2,.33),RED,false,"stone",-arm*32.)
		part(Vector3(x,4.24,1.78),Vector3(.13,.07,5.43),LAMP,false,"lamp")
		for z in [-.48,4.07]:
			part(Vector3(x,.75,z),Vector3(.16,.9,.16),STRAW,true,"drum")
	# Canted rooftop rocket with swept fins.
	var base := Vector3(-4.9,4.84,3.8)
	var axis := Vector3.UP.rotated(Vector3.BACK,deg_to_rad(24.))
	part(base+axis*1.75,Vector3(1.08,3.55,1.08),RED,false,"drum",24.)
	for y in [.7,2.75]:
		part(base+axis*y,Vector3(1.13,.24,1.13),IVORY,false,"drum",24.)
	for i in 5:
		var r := 1.05-.2*i
		part(base+axis*(3.6+.24*i),Vector3(r,.26,r),RED,false,"drum",24.)
	for signum in [-1,1]:
		part(base+axis*.8+Vector3.RIGHT*signum*.71,Vector3(.31,1.8,.49),IVORY,false,"stone",24.+signum*29.)
	part(base+axis*4.75,Vector3.ONE*.19,STRAW,false,"beacon")


func pump(root: Node3D, side: int, lane: int) -> void:
	var pos := Vector3(4.9*side,.3,1.78+lane*1.31)
	if not begin(root,"pump","Fuel pump",pos,key+"_pump_%s_%s"%[side,lane]):
		return
	part(Vector3(0,.85,0),Vector3(.67,1.7,.55),RED,true)
	part(Vector3(0,1.27,0),Vector3(.73,.69,.59),IVORY)
	part(Vector3(0,1.79,0),Vector3(.39,.4,.22),LAMP,false,"round")
	for face in [-1,1]:
		part(Vector3(0,1.34,.3*face),Vector3(.52,.23,.04),OIL)
		part(Vector3(.39*face,.89,0),Vector3(.07,1.04,.12),OIL)
	kit.publish(pivot,"pump",SLOTS.pump[2])


func market(caption: String) -> void:
	part(Vector3(0,-.67,-.8),Vector3(14,1.58,7.8),"8f795e",true)
	part(Vector3(0,1.68,-3.5),Vector3(10.2,3.16,1.62),RUST,true)
	for x in [-4.9,0,4.9]:
		part(Vector3(x,1.67,1.2),Vector3(.16,3.18,.19),OIL,true)
	for i in 24:
		var x := (i-11.5)*.46
		var color := IVORY if i%2 else TURQUOISE
		part(Vector3(x,3.26,-1.13),Vector3(.46,.12,6.34),color)
		part(Vector3(x,3.07,2),Vector3(.46,rng.randf_range(.33,.49),.08),color)
	kit.boxes.append([Vector3(0,3.26,-1.13),Vector3(11,.12,6.34)])
	part(Vector3(0,3.84,1.15),Vector3(8,1.12,.27),RED)
	label(caption,Vector3(0,3.84,1.32),7.71,.93)
	for x in [-2.6,2.6]:
		for y in [.89,1.72,2.56]:
			part(Vector3(x,y,-2.29),Vector3(4,.12,.87),OIL)
			# The Waco sector owns the individual shelf lots and till.
			if caption=="WACO IRON EXCHANGE":
				continue
			for i in 6:
				part(Vector3(x-1.6+i*.61,y+.24,-2.32),Vector3(.41,.36,.5),[IVORY,RED,STRAW][i%3])
		kit.boxes.append([Vector3(x,1.54,-2.26),Vector3(4,2.82,.88)])


func rest(caption: String) -> void:
	part(Vector3(0,-.68,0),Vector3(11,1.6,6.8),"bca585",true)
	for x in [-4.4,4.4]:
		for z in [-2,2]:
			part(Vector3(x,1.64,z),Vector3(.32,3.04,.32),RUST,true)
		part(Vector3(x,3.04,0),Vector3(.36,.23,6.19),OIL)
	part(Vector3(0,3.27,0),Vector3(10.34,.25,6.17),TURQUOISE,true)
	for i in 23:
		part(Vector3((i-11)*.45,3.44,0),Vector3(.061,.13,6.19),OIL)
	part(Vector3(0,2.96,3.11),Vector3(8,.94,.16),OIL)
	label(caption,Vector3(0,2.95,3.23),7.54,.75)
	for x in [-2.35,2.35]:
		for z in [-.78,.78]:
			part(Vector3(x,.51,z),Vector3(1.82,.15,.38),RUST,true)
			for leg in [-.67,.67]:
				part(Vector3(x+leg,.33,z),Vector3(.14,.42,.2),OIL)
	for i in 7:
		part(Vector3(0,.74+i*.31,-2.1),Vector3(8.51,.22,.13),IVORY)
	kit.boxes.append([Vector3(0,1.6,-2.1),Vector3(8.51,2.21,.13)])


func counter(root: Node3D, side: int, trade: bool, stocked: bool) -> void:
	var at := Vector3(side*2.35,.12,1.2 if trade else 0.)
	if not begin(root,"counter","Trading counter" if trade else "Picnic table",at,key+"_table_"+str(side)):
		return
	part(Vector3(0,.7,0),Vector3(1.78,.12,.82),IVORY,true)
	for x in [-.72,.72]:
		part(Vector3(x,.34,0),Vector3(.12,.68,.7),OIL,true)
	if trade and not stocked:
		for i in 5:
			part(Vector3((i-2)*.29,.89,0),Vector3(.18,.26,.18),STRAW if i%2 else RED,false,"drum")
	kit.publish(pivot,"counter",SLOTS.counter[2])


func service_yard(kind: String, number: int) -> void:
	# Keep both access tracks and the centre path open. Service clutter stays
	# with the swappable roadside building, all within its level apron.
	var side := 1. if number%2 else -1.
	var x := 9.4*side
	var sign_color := RED if kind=="rocket" else TURQUOISE
	for d in [-1,1]:
		part(Vector3(9.25*d,.24,5.7),Vector3(1.85,.47,.48),"aea184",true)
		for n in 4:
			part(Vector3(9.25*d-.69+n*.45,.25,5.95),Vector3(.19,.43,.028),STRAW,false,"stone",19.)
	for z in [-4.2,-1.35,1.5]:
		part(Vector3(-x,1.18,z),Vector3(.17,2.62,.19),OIL,true)
	for i in 13:
		var h := rng.randf_range(1.41,2.12)
		part(Vector3(-x,h*.5,-4.23+i*.45),Vector3(.085,h,.431),[RUST,"846545","776d59"][i%3])
	kit.boxes.append([Vector3(-x,.82,-1.48),Vector3(.22,1.64,5.9)])
	for i in 3:
		var p := Vector3(-x+side*(.7+.72*(i%2)),.47,-1.1+floori(i*.5)*.79)
		part(p,Vector3(.63,.95,.63),[TURQUOISE,RUST,OIL][i],true,"drum")
		for band in [-.28,.28]:
			part(p+Vector3.UP*band,Vector3(.65,.046,.65),OIL,false,"drum")
	part(Vector3(x,1.92,1.35),Vector3(.26,4.02,.3),RUST,true)
	part(Vector3(x,3.6,1.35),Vector3(2.74,1.65,.27),OIL)
	part(Vector3(x,4.15,1.5),Vector3(2.61,.46,.04),sign_color)
	label(["REST","GAS","TRADE"][["rest","rocket","market"].find(kind)],Vector3(x,4.15,1.55),2.19,.4)
	var offer := "REG   89⁹" if kind=="rocket" else ("COLD SODA" if kind=="market" else "SHADE")
	label(offer,Vector3(x,3.49,1.54),2.38,.51,STRAW)
	label("OPEN   24 HRS" if number%3 else "CLOSED",Vector3(x,3.04,1.55),2.27,.22)
