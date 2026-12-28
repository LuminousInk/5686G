extends RefCounted

# Local positions are resolved on the same terrain triangles as sector objects.
const SIGNS := {
	"belton":[-11,14,"BELTON    /    KEEP SPILLWAY CLEAR"],
	"waco_bridge":[-6,70,"ORTHODOX BROTHERHOOD    /    HALT"],
	"fort_hood":[51,20,"FORT HOOD    /    RECON COMMAND"],
	"capitol":[-43,-55,"TEXAS RANGERS    /    WARRANTS"],
	"wattz":[105,6,"WATTZ    /    SALES INTAKE"],
	"mart":[45,32,"SUPER-DUPER MART"],
	"cavern":[-9,22,"I-35     /     SURFACE EXIT"],
	"cota":[78,-61,"COTA    /    PIT LANE"],
	"poseidon":[-13,-15,"POSEIDON    /    IGNITION CONTROL"],
	"eden":[17,-29,"25    /    WATER RECLAMATION"],
	"gruene":[-52.412,-13.37,"GRUENE HALL    /    PILGRIM CAMP"],
	"nukees":[41,30,"HILLSBORO    /    FUEL"],
	"comanche_peak":[-28,-24,"COMANCHE PEAK    /    EXCLUSION ZONE"],
	"carswell":[12,-2,"CARSWELL    /    IMPACT ZONE"],
	"paluxy":[5,26,"PALUXY    /    NO SOLO CROSSING"],
	"robco":[5,39,"ROBCO DOME    /    EXECUTIVE FREIGHT"],
	"dealey":[48,14,"THE CRUCIBLE    /    IRONHIDE ONLY"]}
var world
var site: String
var root: Node3D
var kit


func location(x: float,z: float) -> Vector3:
	return world.sectors.location(site,[x,0,z])-root.global_position


func build(id: String,entries: Array,corridor) -> void:
	world = corridor
	site = id
	root = world.sectors.loaded[id]
	if id=="capitol":
		preload("res://world/rangers/barracks.gd").deploy(world,root)
	elif preload("res://world/rangers/range.gd").sites.has(id):
		preload("res://world/rangers/holdings.gd").new().build(world,id)
	if id=="river_walk":
		preload("res://world/cities/river_street.gd").new().deploy(self)
	if id=="nukees":
		preload("res://world/stock_bindings.gd").islands(root,entries)
	if preload("res://world/model_stock.gd").ready():
		preload("res://world/field_collections.gd").new().build(self)
	# Mission San José has a furnished clinic and no roadside sign.
	if not SIGNS.has(id):
		root = null
		world = null
		return
	kit = preload("res://world/civic.gd").new()
	if id=="nukees":
		preload("res://world/towns/travel_plaza.gd").new().islands(self,entries)
	if id in ["mart","cavern","carswell","fort_hood","belton"]:
		preload("res://world/towns/edges.gd").new().build(self)
	var row: Array = SIGNS[id]
	var at := location(row[0],row[1])
	var red := id in ["dealey","poseidon","carswell","comanche_peak"]
	var tint := "8e3020" if red else "295653"
	for x in [-2.6,2.6]:
		kit.place("stone",at+Vector3(x,1.68,0),Vector3(.15,4.8,.17),"695349")
	kit.place("stone",at+Vector3.UP*3.45,Vector3(6.4,1.15,.16),tint)
	kit.labels.append([at+Vector3(0,3.45,.11),.005,51,Color("ffdb9b"),row[2]])
	kit.place("lamp",at+Vector3(0,3.93,.11),Vector3(6.14,.04,.06),"ffa350")
	var light := OmniLight3D.new()
	light.position = at+Vector3(0,4.2,.8)
	light.omni_range = 6.
	light.light_color = Color("ffab61")
	root.add_child(light)
	match id:
		"belton":
			preload("res://world/towns/waterworks.gd").settling_pool(root)
		"wattz":
			preload("res://world/intake_yard.gd").new().build(self)
		"capitol":
			preload("res://world/cities/campus.gd").new().build(self)
			preload("res://world/cities/frontier.gd").new().build(self)
		"poseidon","comanche_peak","paluxy","eden":
			preload("res://world/worksites.gd").new().build(self)
			if id=="comanche_peak":
				preload("res://world/towns/power_station.gd").new().intakes(self)
		"gruene":
			var rng := RandomNumberGenerator.new()
			rng.seed = id.hash()
			for i in 65:
				var theta := rng.randf_range(0.,TAU)
				var r := rng.randf_range(55.,116.)
				var p := location(cos(theta)*r,sin(theta)*r-30.)
				var h := rng.randf_range(6.,17.)
				# The boarded hall, vineyard and lane below it use their own
				# planting. Keep mature trees out of the building and tents.
				if p.x> -78.6 and p.x< -19. and p.z> -50.8 and p.z< -2.:
					continue
				var local: Vector3 = p+root.global_position-world.position
				if world.roads.any(func(lane): return lane.nearby(local,4.)):
					continue
				if absf(local.z-world.relief.channel(local.x,world.relief.crossings[2]))<22.:
					continue
				kit.place("bough",p+Vector3.UP*(h*.39-1),Vector3(1.4,h*.86,1.4),"553e33")
				for j in 10:
					var angle := j*2.4
					var crown := p+Vector3(2*cos(angle),h*(.69+.19*sin(j)),2*sin(angle))
					if j%2==0:
						var foot := p+Vector3.UP*h*.42
						var b := Basis(Quaternion(Vector3.UP,foot.direction_to(crown)))
						kit.place("bough",(foot+crown)*.5,Vector3(.46,foot.distance_to(crown),.46),"61392a",b)
					kit.place("sprig",crown,Vector3(8.,6.,1.),"ae2e38" if i%2 else "7f1a22",Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,.78))
		"cota":
			preload("res://world/towns/speedway.gd").new().course(self,entries)
		"waco_bridge","fort_hood":
			for i in 4:
				var p := location(row[0]-6,row[1]+i*2)
				kit.place("stone",p+Vector3.UP*.47,Vector3(1.3,1.,1.25),"5f674d")
				kit.place("stone",p+Vector3.UP*.75,Vector3(1.36,.1,1.31),"efc172")
		"dealey","robco","carswell":
			if id=="robco":
				preload("res://world/towns/arena.gd").new().yard(self)
			if id=="dealey":
				preload("res://world/cities/highline.gd").new().build(self)
				preload("res://world/cities/frontier.gd").new().build(self)
			if RenderingServer.get_current_rendering_method()=="forward_plus":
				var fog := FogVolume.new()
				fog.size = Vector3(385,78,390)
				fog.position.y = 24
				var storm := FogMaterial.new()
				storm.albedo = Color("51c66c")
				storm.density = .0085
				storm.edge_fade = .8
				fog.material = storm
				root.add_child(fog)
	var detail := Node3D.new()
	root.add_child(detail)
	kit.publish(detail,"wayfinding",Vector3.ONE)
	kit = null
	root = null
	world = null
