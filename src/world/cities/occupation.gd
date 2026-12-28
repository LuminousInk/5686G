extends RefCounted

const TYPES := ["clinic","first_aid","sandbag_wall","deliverance_flamer","bounty_board",
	"marshal_pike","mother_superia","mireles","harkins","navarro","ironhide","hephaestus",
	"patrol_car","saloon","auction_pens","counter","glassed_rim","iron_rampart","crucible",
	"corporate_vault","eden_tunnel","calix_core","fev_furnace","water_gardens"]
const OIL := "302e2d"
const CANVAS := "b8996e"
const RUST := "99412b"
const IVORY := "decda3"
var k


func part(x: float,y: float,z: float,w: float,h: float,d: float,tone: String,style := "stone",a := Basis.IDENTITY) -> void:
	k.place(style,Vector3(x,y,z),Vector3(w,h,d),tone,a)


func build(owner, kind: String, s: Vector3) -> void:
	k = owner
	match kind:
		"sandbag_wall":
			var rng := RandomNumberGenerator.new()
			rng.seed = k.slot.hash()
			for level in 5:
				for col in 20-level%2:
					var x := (col-9.5+.5*(level%2))*.9
					var y := .09+level*.19
					part(x,y,rng.randf_range(-.08,.08),1.27,.295,1.13,
						[CANVAS,"8b7457","897758","85734f"][rng.randi()%4],"round",
						Basis(Vector3.UP,rng.randf_range(-.3,.3)))
		"clinic","first_aid","counter":
			var desk := kind!="first_aid"
			var h := .43 if desk else .2
			if desk:
				for x in [-.42,.42]:
					for z in [-.4,.4]:
						part(s.x*x,.36,s.z*z,.08,.72,.09,OIL)
			part(0,h+.21,0,s.x,.24,s.z,"644b34")
			part(0,h+.35 if desk else .22,0,s.x+.04,.09,s.z+.03,CANVAS)
			if kind!="counter":
				var t := .12 if not desk else .98
				part(0,t,.03,.53,.32,.36,IVORY)
				part(0,t,.22,.052,.26,.021,"a32715")
				part(0,t,.22,.24,.052,.022,"a32715")
			if kind=="clinic":
				for x in [-.44,.44]:
					for z in [-.92,.92]:
						part(x,1.35,z,.064,2.7,.064,OIL)
				for i in 8:
					part((i-3.5)*.22,2.7,.0,.22,.09,2.65,RUST if i%3 else IVORY)
		"deliverance_flamer":
			part(0,.18,0,1.7,.36,.61,OIL)
			for i in [-1,1]:
				part(-.32,.52,i*.12,.54,.22,.18,RUST,"round")
			part(.15,.55,0,1.41,.12,.16,CANVAS)
			part(.76,.56,0,.31,.24,.21,OIL)
		"bounty_board":
			for x in [-1.84,1.84]:
				part(x,1,0,.18,2.53,.22,OIL)
			part(0,1.47,0,3.65,1.39,.14,"54311b")
			for i in 7:
				part((i-3)*.46,1.48,.1,.41,.61,.045,IVORY,"stone",Basis(Vector3.BACK,sin(i)*.18))
		"patrol_car":
			part(0,.65,0,2,.74,5.1,"496963","round")
			part(0,.57,0,1.96,.56,4.9,"4e6a65")
			part(0,1.03,-.24,1.74,1.1,2.6,OIL,"round")
			part(0,1.48,-.24,1.73,.2,2.36,IVORY,"round")
			for x in [-1,1]:
				for z in [-1.58,1.58]:
					part(x*.9,.38,z,.76,.35,.76,OIL,"drum",Basis(Vector3.BACK,PI*.5))
				part(x*.48,1.63,-.24,.65,.17,.31,RUST if x>0 else "277486")
				part(x*.67,.66,2.52,.22,.22,.17,IVORY,"round")
			part(0,.38,2.53,2,.18,.22,CANVAS)
		"water_gardens":
			# Four physics ledges are already authored in the sector plan.
			# Face them with concrete and exposed runs of tile at the lip.
			k.place("flaking",Vector3.UP*(s.y*.5-.21),s+Vector3.UP*.42,"817361")
			for i in 16:
				var x := -13.125+1.75*i
				var tint: String = ["9d9077","92826c","776859","a19681"][(i+int(s.y))%4]
				part(x,s.y-.247,2.,1.72,.471,.18,tint,"flaking")
				part(x,s.y-.093,.04,1.728,.219,4.05,tint,"flaking")
				for j in 3:
					part(x+(j-1)*.53,s.y-.52,2.059,.511,.123,.069,"34685c","steel")
			for side in [-1,1]:
				part(side*13.76,s.y*.5,0,.42,s.y+.54,4.1,"716650","flaking")
		"auction_pens":
			for z in range(-12,13,3):
				part(0,1,z,.26,2,.25,OIL)
			for y in [.48,1,1.65]:
				part(0,y,0,.15,.16,26,RUST)
		"glassed_rim":
			for i in 5:
				part(0,1.,(i-2)*2.8,s.x,5+i%3,4.3,"383b30","stone",Basis(Vector3.BACK,.68-i*.26))
		"mother_superia","marshal_pike","mireles","harkins","navarro","hephaestus","ironhide":
			resident(kind)
		_:
			industrial(kind,s)


func resident(kind: String) -> void:
	k.humanoid = true
	var rose := kind=="mother_superia"
	var hat := kind=="marshal_pike" or kind=="harkins"
	var coat: String = {"mother_superia":"8c2822","marshal_pike":"605441","mireles":"4f7978",
		"odessa":"c4984c","scarlet":"992e42","cutter_rawls":"713b1c","bos_paladin":"737874",
		"navarro":"a34429","harkins":"536479","hephaestus":"745946"}.get(kind,"63503a")
	part(0,.93,0,.41,.35,.32,OIL,"round")
	part(0,1.25,0,.54,.59,.38,coat,"round")
	part(0,1.0,0,.43,.09,.34,"392416","drum")
	part(0,1.57,.025,.346,.42,.38,coat if rose else OIL,"round")
	part(0,1.59,-.09,.29,.33,.29,"ac7550","round")
	part(0,1.58,-.224,.26,.091,.069,OIL,"round")
	part(0,1.751,0,.49 if hat else .32,.06 if hat else .19,.43 if hat else .36,coat,"drum")
	if hat:
		part(0,1.8,0,.32,.16,.31,coat,"round")
	if rose:
		part(0,.53,0,.49,1.,.45,coat,"drum")
		part(0,.33,0,.55,.58,.49,coat,"drum")
		part(0,1.35,-.19,.27,.12,.06,IVORY)
		part(0,1.15,-.19,.06,.28,.06,IVORY)
	for side in [-1,1]:
		part(.12*side,.51,0,.215,.96,.251,OIL,"round")
		part(.13*side,.097,-.043,.2,.19,.34,"312622","round")
		part(.269*side,1.28,0,.207,.42,.22,coat,"round",Basis(Vector3.BACK,.23*side))
		part(.274*side,1.02,-.066,.157,.39,.169,coat,"round",Basis(Vector3.RIGHT,.39))
		part(.27*side,.89,-.141,.15,.18,.17,OIL,"round")


func industrial(kind: String, s: Vector3) -> void:
	var bar := kind=="saloon"
	var core := kind in ["fev_furnace","calix_core"]
	k.block(s,"97472b" if bar else "514c44","brick" if bar else "stone")
	for y in [.14,.81,.99]:
		part(0,s.y*y,0,s.x+.7,.29,s.z+.64,RUST)
	for side in [-1,1]:
		part(s.x*.43*side,s.y*.5,0,.54,s.y+.57,s.z+.86,OIL)
		for x in range(-int(s.x*.38),int(s.x*.38),2):
			part(x,s.y*.6,side*s.z*.51,1.58,s.y*.25,.38,OIL)
			if core or bar:
				part(x,s.y*.58,side*(s.z*.51+.21),.66,s.y*.13,.1,"ffb64b" if bar else "8bdd54","lamp")
	if kind in ["crucible","fev_furnace"]:
		for x in [-2,2]:
			part(x,s.y,0,1.9,14,1.9,OIL,"drum")
			part(x,s.y+6,0,2.,.45,2.,"ff7925","lamp")
	if kind in ["crucible","iron_rampart","fev_furnace","calix_core"]:
		preload("res://world/cities/blast_furnace.gd").new().dress(k,kind,s)
