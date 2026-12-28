extends RefCounted

const Kit = preload("res://world/civic.gd")
const Stock = preload("res://world/model_stock.gd")
const Service = preload("res://world/rangers/commissary.gd")
const Cast = preload("res://world/population/cast.gd")
const DUTY := {
	"Sgt. Vela":["ranger",""],"Ada Cruz":["porter-baggers-1","power"],"Cal Finch":["lon_star-2",""],
	"Alma Ruiz":["porter-choctaw-2","food"],"Doc Renée Moss":["porter-eden-2","aid"],
	"Inez Reed":["porter-bayou-1","power"],"Nico León":["porter-pecos-1","case"],
	"June Bell":["porter-carthage-1","food"],"Kit Brooks":["porter-baggers-1","parts"],
	"Red Neal":["porter-pecos-2","case"],"Sam Reeve":["lon_star-1",""],
	"Mae Nolan":["ranger",""],"Ranger Clay":["patrolmen-2",""],"Ranger Lark":["flint",""],
	"Ranger Ash":["lon_star-2",""],"Watchman":["patrolmen-1",""]}
const BOOT := "413127"
const TROUSERS := "454943"
const HATS := ["8d693f","493729","a97840","4a3931"]
const SKIN := ["a86a44","724230","c98e6b","a66640"]
const COATS := ["5f6553","784533","495968","8e743f"]


static func worker(parent: Node3D,variant: int,on_duty: bool) -> void:
	var art := Kit.new()
	var shirt: String = "5c503d" if on_duty else COATS[variant]
	var face: String = SKIN[variant]
	var hat: String = HATS[variant]
	art.place("round",Vector3(0,.93,0),Vector3(.415,.37,.318),TROUSERS)
	art.place("round",Vector3(0,1.218,0),Vector3(.514,.68,.347),shirt)
	art.place("drum",Vector3(0,1.005,0),Vector3(.419,.112,.334),BOOT)
	art.place("steel",Vector3(0,1.01,.178),Vector3(.085,.075,.023),"be945e")
	art.place("drum",Vector3(0,1.45,0),Vector3(.257,.149,.236),"8e3621")
	art.place("round",Vector3(0,1.613,.031),Vector3(.275,.35,.302),face)
	art.place("round",Vector3(0,1.591,.17),Vector3(.057,.085,.061),face)
	art.place("round",Vector3(0,1.603,-.021),Vector3(.299,.377,.253),BOOT)
	art.place("round",Vector3(0,1.546,.152),Vector3(.108,.015,.023),"5e3025")
	art.place("round",Vector3(0,1.762,.028),Vector3(.536,.064,.537),hat,Basis(Vector3.RIGHT,.094))
	art.place("drum",Vector3(0,1.831,0),Vector3(.316,.151,.33),hat)
	art.place("drum",Vector3(0,1.808,0),Vector3(.322,.045,.335),BOOT)
	for d: float in [-1.,1.]:
		art.place("round",Vector3(.058*d,1.643,.161),Vector3(.045,.017,.019),BOOT)
		art.place("round",Vector3(.118*d,.682,0),Vector3(.208,.56,.238),TROUSERS)
		art.place("round",Vector3(.122*d,.342,.024),Vector3(.165,.481,.206),TROUSERS)
		art.place("round",Vector3(.124*d,.112,.072),Vector3(.179,.22,.331),BOOT)
		art.place("round",Vector3(.264*d,1.256,.014),Vector3(.174,.404,.22),shirt,
			Basis(Vector3.BACK,d*.28))
		var angle := Basis(Vector3.RIGHT,-.816)
		art.place("round",Vector3(.289*d,.995,.137),Vector3(.145,.381,.169),shirt,angle)
		art.place("round",Vector3(.284*d,.88,.267),Vector3(.128,.18,.136),face)
	if on_duty:
		art.place("steel",Vector3(.128,1.34,.157),Vector3(.086,.091,.028),"dca03e")
		art.place("steel",Vector3(.03,1.249,.184),Vector3(.076,.693,.036),BOOT,Basis(Vector3.BACK,.63))
	else:
		art.place("board",Vector3(0,.814,.374),Vector3(.619,.229,.34),"8a6141")
		for j in 5:
			art.place("round",Vector3((j-2)*.1,.942,.37),Vector3(.123,.154,.131),"b5842f")
	var root := Node3D.new()
	parent.add_child(root)
	art.publish(root,"worker",Vector3.ONE)


static func add(lot,p: Vector3,id: String,who: String,role: String,yaw := 0.,ranger := true,
		line := "",interactive := true) -> void:
	var actor := StaticBody3D.new()
	actor.name = who.replace(" ","_").replace(".","")
	actor.position = p
	actor.rotation.y = yaw
	lot.body.add_child(actor)
	var variant := posmod(who.hash(),4)
	var outfit: Array = DUTY.get(who,["lon_star-2" if id=="elgin_switch" else "patrolmen-2",""])
	var model := Cast.person(actor,outfit[0],(who+id).hash(),false,outfit[1])
	if model==null and ranger:
		model = Stock.place(actor,22,Vector3.ZERO,.0,1.81+.021*variant,145.)
	elif model==null and who in ["Inez Reed","June Bell","Kit Brooks"]:
		model = Stock.place(actor,20,Vector3.ZERO,.0,1.71,93.)
	if model==null:
		worker(actor,variant,ranger)
	if not interactive:
		return
	var capsule := CapsuleShape3D.new()
	capsule.radius = .361
	capsule.height = 1.816
	var collision := CollisionShape3D.new()
	collision.position.y = .908
	collision.shape = capsule
	actor.add_child(collision)
	Service.tag(actor,id,who,role)
	actor.set_meta("line",line)
	var tag := Label3D.new()
	tag.text = who+"   /   "+("Texas Rangers" if ranger else lot.body.name.replace("_"," "))
	tag.layers = 1<<(preload("res://world/flight_path.gd").GUIDE_LAYER-1)
	tag.position.y = 2.146
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = .0056
	tag.visibility_range_end = 5.5
	actor.add_child(tag)
