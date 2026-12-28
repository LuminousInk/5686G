extends AnimatableBody3D

# Routes are short polylines in the local coordinates of the actual stall,
# loading bay or field. Walkers take the return trip after pausing at each end.
const Cast = preload("res://world/population/cast.gd")
const Stock = preload("res://world/model_stock.gd")
const Crew = preload("res://world/rangers/crew.gd")
const TRADES := {
	"canteen":["Buy 2 water for 5 caps",{"caps":-5,"water":2},"Two full canteens. Mind the seals."],
	"lunch":["Buy 2 food for 8 caps",{"caps":-8,"food":2},"Corn cakes. Still warm from the iron."],
	"wire":["Trade 3 metal scrap for circuitry",{"metal_scrap":-3,"circuitry":1},"One relay. Keep it dry."],
	"tire":["Sell 2 rubber for 8 caps",{"rubber":-2,"caps":8},"That'll patch the right front."],
	"planks":["Sell 3 wood scrap for 5 caps",{"wood_scrap":-3,"caps":5},"Enough for another crate."],
	"rounds":["Buy 6 ammo for 9 caps",{"caps":-9,"ammo":6},"Six rounds from the sealed tins."],
	"parts":["Sell 2 circuitry for 12 caps",{"circuitry":-2,"caps":12},"Just enough for the old set."]}

var job: String
var speaker: String
var words: PackedStringArray
# Earlier entries take priority when more than one story flag is active.
var reports: Dictionary = {}
var turn := 0
var role: String
var model: Node3D
var path := PackedVector2Array()
var distances := PackedFloat32Array([0.])
var length := 0.
var progress := 0.
var dir := 1.
var velocity_mps := 1.1
var rest := 0.
var talk := 0.
var moving := false
var facing := 0.
var offset := .029
var shadow: Vector3
var tick := 0.
var path_yaw := 0.


func setup(world,art: String,who: String,route: Array,yaw: float,speech: String,
		offer: String,parcel: String,lift: float) -> bool:
	sync_to_physics = false
	speaker = who
	name = who.replace(" ","_").replace(".","")
	role = art
	job = offer
	words = speech.split("|")
	var variant := (who+str(get_parent().name)).hash()
	offset += lift
	for mark: Vector2 in route:
		if not path.is_empty():
			length += path[-1].distance_to(mark)
			distances.append(length)
		path.append(mark)
	progress = length*posmod(variant,131)/131.
	velocity_mps = .97+.035*posmod(variant,9)
	dir = 1. if posmod(variant,2) else -1.
	facing = yaw
	var height := 1.77
	var radius := .313
	match art:
		"dog":
			model = Stock.place(self,80,Vector3.ZERO,0.,.644+.035*posmod(variant,4),105.)
			if not model:
				model = Stock.place(self,29,Vector3.ZERO,0.,.712,105.)
				length = 0.
			else:
				Stock.cycle(model,"Idle",.94)
			height = .68
			radius = .258
			velocity_mps = .876
		"eye","medic","guardbot","courier","brain":
			var index: int = {"eye":33,"medic":34,"guardbot":35,"courier":37,"brain":36}[art]
			model = Stock.place(self,index,Vector3.ZERO,0.,0.,165.)
			height = Stock.SIZE[index]
			radius = .448
			velocity_mps = 1.31
			if art in ["medic","guardbot"]:
				length = 0.
		_:
			model = Cast.person(self,art,variant,false,parcel)
			if not model:
				length = 0.
				Crew.worker(self,posmod(variant,4),not art.begins_with("porter-"))
	if not model and art in ["dog","eye","medic","guardbot","courier","brain"]:
		return false
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	hit.position.y = height*.5
	hit.shape = capsule
	add_child(hit)
	set_meta("local_contact",who)
	add_to_group(&"settlers")
	tick = posmod(variant,397)*.1
	path_yaw = facing
	advance(world,0.,Vector3.INF)
	rotation.y = path_yaw
	reset_physics_interpolation()
	return true


func stride(walk: bool) -> void:
	if moving==walk:
		return
	moving = walk
	if role=="dog":
		Stock.cycle(model,"Sneaky Walk Cycle" if walk else "Idle",1.03 if walk else .94,.22)
	else:
		Cast.pace(model,walk,velocity_mps*.91 if walk else 1.)


func travel(dt: float) -> Vector2:
	if moving:
		progress += dir*velocity_mps*dt
		if progress<0. or progress>length:
			progress = clampf(progress,0.,length)
			dir = -dir
			rest = 2.11+fposmod(tick,.94)*3.
			stride(false)
	if length==0.:
		path_yaw = facing
		return path[0]
	var j := 1
	while j+1<path.size() and distances[j]<progress:
		j += 1
	var v := (path[j]-path[j-1]).normalized()
	if rest<=1.2:
		path_yaw = atan2(v.x*dir,v.y*dir)
	return path[j-1]+v*(progress-distances[j-1])


func advance(world,dt: float,visitor: Vector3) -> void:
	tick += dt
	rest = maxf(rest-dt,0.)
	talk = maxf(talk-dt,0.)
	var near := visitor.distance_squared_to(global_position)
	var listening := (near<2.37*2.37 or talk>0.) and near<5.*5.
	stride(length>.1 and not listening and rest<=0.)
	var at := travel(dt)
	if moving or dt==0.:
		var p := get_parent_node_3d().to_global(Vector3(at.x,0.,at.y))-Vector3(world.position)
		p.y = world.relief.grade(p.x,p.z)+offset
		shadow = p+Vector3(world.position)
	if role=="eye":
		global_position = shadow+Vector3.UP*(.634+.069*sin(tick*2.1))
	else:
		global_position = shadow
	var heading := path_yaw
	if listening:
		var v := get_parent_node_3d().to_local(visitor)-position
		if v.x*v.x+v.z*v.z>.04:
			heading = atan2(v.x,v.z)
	rotation.y = lerp_angle(rotation.y,heading,1.-exp(-dt*6.3))


func prompt() -> String:
	if TRADES.has(job):
		return speaker+"   ·   "+TRADES[job][0]
	return ("Greet " if role=="dog" else "Talk to ")+speaker


func respond(game) -> bool:
	talk = 4.3
	var note := words[turn%words.size()]
	turn += 1
	for flag: String in reports:
		if game.story.has(flag):
			note = reports[flag]
			break
	if TRADES.has(job):
		var order: Dictionary = TRADES[job][1]
		if game.bag.exchange(order):
			note = TRADES[job][2]
		else:
			note = "Make space in your pack first."
			for item: String in order:
				if order[item]<0 and game.bag.count(item)<-order[item]:
					note = "Bring %d %s and we'll trade."%[-order[item],item.replace("_"," ")]
	game.notify(speaker+"   ·   "+note)
	return true
