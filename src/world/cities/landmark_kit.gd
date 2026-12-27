extends RefCounted

const TYPES := ["cooling_tower","containment_dome","cave_entrance","wattz_billboard",
	"nukees_beaver_sign","wooden_hall","travel_store","military_hangar","chip_fab",
	"executive_dome","pump_room","concrete_dam","canyon_dam","race_grandstand",
	"hangar_ruin","foundry_bay","loading_bay","crimson_banyan","spring","cooling_lake",
	"eyebot","securitron_wattz","robobrain_dave","protectron","bos_paladin","odessa",
	"scarlet","cutter_rawls","demolitionist","tanker_wreck","crimson_vines","jersey_barrier"]
const INK := "292723"
const STEEL := "615d52"
const CREAM := "e4d1a6"
const OXIDE := "9e4826"
const BLUE := "335b62"
var k
var s: Vector3


func piece(p: Vector3,size: Vector3,tone: String,style := "stone",axis := Basis.IDENTITY) -> void:
	k.place(style,p,size,tone,axis)


func build(owner,kind: String,size: Vector3) -> void:
	k = owner
	s = size
	match kind:
		"spring":
			# The sector owns the flowing surface and the mineral banks.
			piece(Vector3.DOWN*.38,s*Vector3(.78,2.,.84),"354f43","drum")
		"cooling_lake":
			piece(Vector3.UP*s.y*.43,s,"49665d","drum")
		"crimson_banyan","crimson_vines":
			tree()
		"nukees_beaver_sign":
			beaver()
		"wattz_billboard":
			piece(Vector3.UP*2.5,s,BLUE)
			k.labels.append([Vector3(0,2.5,.61),.019,84,Color("ffe5a4"),"W A T T Z"])
		"cooling_tower":
			tower()
		"containment_dome","executive_dome":
			piece(Vector3.UP*s.y*.25,Vector3(s.x,s.y*.5,s.z),STEEL,"drum")
			piece(Vector3.UP*s.y*.5,Vector3(s.x,s.y*.5,s.z),CREAM,"calotte")
			for i in 3:
				piece(Vector3.UP*s.y*(.4+.037*i),Vector3(s.x+.4,.21,s.z+.4),OXIDE,"drum")
		"eyebot","securitron_wattz","robobrain_dave","protectron":
			robot(kind)
		"bos_paladin","odessa","scarlet","cutter_rawls","demolitionist":
			var resident := preload("res://world/cities/occupation.gd").new()
			resident.k = k
			resident.resident(kind)
			if kind=="bos_paladin":
				for side in [-1,1]:
					piece(Vector3(.31*side,1.43,0),Vector3(.43,.45,.55),STEEL,"round")
				piece(Vector3(0,1.59,-.26),Vector3(.32,.072,.047),"e7953d","lamp")
		"tanker_wreck":
			piece(Vector3(0,1.36,0),Vector3(2.7,12,2.7),OXIDE,"drum",Basis(Vector3.BACK,PI*.5))
			for x in [-5.,-3.,3.,5.]:
				piece(Vector3(x,1.36,0),Vector3(2.82,.18,2.82),STEEL,"drum",Basis(Vector3.BACK,PI*.5))
				piece(Vector3(x,2.28,1.14),Vector3(1.16,.52,1.16),INK,"drum",Basis(Vector3.RIGHT,.47))
		"cave_entrance":
			for i in 8:
				var angle := sin(i*7.2)
				piece(Vector3(angle*.8,s.y*.5,i*3.6-12.6),Vector3(s.x+angle, s.y+angle*2,5.6),"967553","stone",Basis(Vector3.BACK,angle*.16))
		"jersey_barrier":
			piece(Vector3.UP*s.y*.2,s*Vector3(1,.4,1),STEEL)
			piece(Vector3.UP*s.y*.66,s*Vector3(.6,.68,.92),CREAM)
		_:
			facade(kind)


func facade(kind: String) -> void:
	var wood := kind=="wooden_hall"
	var dam := kind.ends_with("_dam")
	var front := s.z*.5
	var trim := OXIDE if wood or kind=="travel_store" else BLUE
	piece(Vector3.UP*(s.y*.5-.75),s+Vector3.UP*1.5,"774229" if wood else "998a72","brick" if wood else "stone")
	piece(Vector3.UP*s.y,Vector3(s.x+.75,.42,s.z+.74),trim)
	var count := maxi(3,int(s.x/4.))
	for i in count:
		var x := (i+.5)*s.x/count-s.x*.5
		piece(Vector3(x,s.y*.5,front+.24),Vector3(.38,s.y+1.,.8),STEEL)
		if not dam:
			piece(Vector3(x+1,s.y*.66,front+.055),Vector3(1.4,1.75,.2),INK)
			piece(Vector3(x+1,s.y*.66,front+.18),Vector3(.07,1.75,.08),CREAM)
		else:
			piece(Vector3(x,s.y*.34,front+.6),Vector3(1.7,s.y*.78,2.8),STEEL,"stone",Basis(Vector3.RIGHT,-.24))
	if not dam:
		piece(Vector3(0,1.65,front+.31),Vector3(4.,3.3,.24),INK)
		piece(Vector3(0,3.55,front+.7),Vector3(5.2,.3,2.5),trim)
		k.labels.append([Vector3(0,4.5,front+.85),.012,65,Color(CREAM),kind.replace("_"," ").to_upper() if not wood else "GRUENE HALL"])


func tree() -> void:
	piece(Vector3.UP*s.y*.33,Vector3(s.x*.18,s.y*.7,s.x*.18),"4a3026","bough")
	for i in 11:
		var axis := Basis(Vector3.UP,i*2.4)
		var p := axis*Vector3(.32*s.x,s.y*(.59+.25*sin(i*1.3)),0)
		piece(p*.72,Vector3(.34,s.y*.45,.37),"5f3021","bough",axis*Basis(Vector3.BACK,-.76))
		for j in 6:
			piece(p,Vector3(s.x*.64,s.y*.36,1.),["87202e","bc4625","ac2433"][j%3],"sprig",axis*Basis(Vector3.UP,j*.61)*Basis(Vector3.RIGHT,.24*j))


func tower() -> void:
	for i in 24:
		var t := i/23.
		var width: float = s.x*(.71+.29*pow((t-.67)/.67,2))
		piece(Vector3.UP*(i+.5)*s.y/24.,Vector3(width,s.y/24.+.15,width),"b3a086" if i<22 else OXIDE,"drum")
	piece(Vector3.UP*(s.y+.1),Vector3(s.x*.74,.1,s.x*.74),INK,"drum")


func beaver() -> void:
	for x in [-1.1,1.1]:
		piece(Vector3(x,7,0),Vector3(.43,14,.43),OXIDE,"drum")
	piece(Vector3(0,14,0),Vector3(8.,.72,8.),"edb723","drum",Basis(Vector3.RIGHT,PI*.5))
	piece(Vector3(0,14,.62),Vector3(6.,5.3,1.4),"84412b","round")
	for side in [-1,1]:
		piece(Vector3(side*1.1,14.4,1.28),Vector3(.48,.74,.38),INK,"round")
		piece(Vector3(side*.38,12.45,1.35),Vector3(.72,1.27,.34),CREAM)
	piece(Vector3(0,13.47,1.42),Vector3(1.4,.82,.78),INK,"round")
	piece(Vector3(0,16.4,1.),Vector3(5.,1.,1.8),"ab2424","round")
	k.labels.append([Vector3(0,9.15,1.),.023,72,Color("ffce62"),"NUK-EE’S"])


func robot(kind: String) -> void:
	if kind=="eyebot":
		piece(Vector3.UP*.38,Vector3.ONE*.73,STEEL,"round")
		for i in 6:
			piece(Vector3(0,.22+i*.055,-.35),Vector3(.45,.034,.05),INK)
		return
	var track := kind=="securitron_wattz"
	piece(Vector3.UP*.46,Vector3(.76,.41,.76),INK,"drum",Basis(Vector3.BACK,PI*.5))
	piece(Vector3.UP*1.13,Vector3(.83,.91,.59),BLUE,"stone" if track else "round")
	piece(Vector3(0,1.29,-.31),Vector3(.58,.39,.078),"96e5cd","lamp")
	for side in [-1,1]:
		piece(Vector3(side*.5,1.,0),Vector3(.18,.64,.25),STEEL,"drum")
	if not track:
		piece(Vector3.UP*1.58,Vector3(.68,.52,.65),"83b79c","round")
