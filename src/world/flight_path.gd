extends Camera3D

# The native title-screen tour and the offline recorder share these arcs.
# Sample height at the six marks once, so the camera never bobs over gullies.
const FPS := 24
const GUIDE_LAYER := 9
# Label, frame count, vertical field of view, three eye and three target marks.
const SHOTS := {
	"road": ["I-35 North",96,52.,
		[-334.2,2.83,1699.6],[-329.,2.45,1688.],[-327.,8.3,1669.],
		[-329.,1.17,1683.],[-327.,2.65,1662.],[-330.,5.7,1617.]],
	"ridge": ["Canyon Dam",96,54.,
		[-496.,212.,5654.],[-551.,162.,5563.],[-645.,105.,5504.],
		[-706.,5.,5380.],[-709.,3.,5378.],[-718.,12.,5370.]],
	"river": ["Guadalupe River",84,52.,
		[-248.,12.,5893.],[-204.,24.,5886.],[-170.,29.,5866.],
		[-133.,6.,5855.],[-131.,7.,5851.],[-126.,7.,5830.]],
	"scorch": ["Poseidon Refinery",92,52.,
		[1512.,7.,6914.],[1487.,10.,6910.],[1464.,17.,6912.],
		[1405.,16.,6959.],[1400.,19.,6950.],[1397.,21.,6946.]],
	"capitol": ["New Austin",84,51.,
		[-112.,55.,3400.],[-76.,48.,3413.],[-50.,47.,3420.],
		[4.,22.,3315.],[7.,25.,3311.],[9.,26.,3310.]],
	"fault": ["Comanche Peak",96,52.,
		[-2700.,61.,-3797.],[-2770.,41.,-3778.],[-2824.,27.,-3762.],
		[-3109.,12.,-3714.],[-3106.,13.,-3718.],[-3095.,16.,-3722.]],
	"span": ["Paluxy Canyon",96,54.,
		[-3140.,24.,-3450.],[-3144.,30.,-3458.],[-3150.,39.,-3465.],
		[-3192.,23.,-3472.],[-3194.,24.,-3474.],[-3195.,24.,-3480.]],
	"metro": ["Dallas",80,53.,
		[-773.,72.,-6709.],[-810.,104.,-6763.],[-875.,129.,-6766.],
		[-932.,64.,-6610.],[-950.,56.,-6602.],[-990.,39.,-6570.]]
}

const REGIONS := {
	"road":"Central Iron Belt", "ridge":"Crimson Hollow", "river":"Crimson Hollow",
	"scorch":"Brazos Scorch", "capitol":"Balcones Blacktop", "fault":"Chalk Basin",
	"span":"Chalk Basin", "metro":"Glowing Metroplex",
	"mission":"San Antone",
	"goods":"New Austin",
	"lookout":"New Austin",
	"grain":"Waco",
	"lift":"Paluxy Canyon",
	"packing":"Fort Worth",
	"hotel":"Dallas",
	"dealey":"Glowing Metroplex",
	"brushy":"Ranger farms",
	"elgin":"Grain exchange",
	"radio":"Ranger dispatch",
	"tower":"Supply post",
	"pike":"Texas Capitol",
	"terraces":"Ranger farms",
	"clinic":"Caravan clinic",
	"maize":"Ranger farms",
}

const STREETS := {
	"mission": ["Mission Road",84,51.,
		[-852.664,21.99,7363.327],[-851.382,20.911,7339.575],[-849.336,32.962,7318.673],
		[-921.987,4.39,7195.778],[-921.0,5.0,7192.0],[-920.013,5.651,7188.222]],
	"goods": ["Dry Goods",72,57.,
		[-138.94,1.348,3294.658],[-135.002,2.228,3292.425],[-131.2,8.104,3289.602],
		[-117.088,3.638,3298.271],[-117.0,4.4,3298.0],[-116.912,5.162,3297.729]],
	"lookout": ["East Watch",72,58.,
		[245.443,5.729,3372.56],[248.996,1.964,3369.267],[252.117,1.655,3366.44],
		[243.374,9.012,3347.133],[244.0,8.0,3347.0],[244.626,6.988,3346.867]],
	"grain": ["Brazos Co-op",72,57.,
		[-29.583,4.563,-2047.967],[-25.855,3.24,-2046.972],[-22.557,5.762,-2046.313],
		[-7.14,8.218,-2060.207],[-7.0,7.6,-2060.0],[-6.86,6.982,-2059.793]],
	"lift": ["Quarry Road",72,59.,
		[-2963.833,1.944,-3661.904],[-2965.279,0.332,-3656.089],[-2966.167,8.957,-3650.096],
		[-2993.414,9.191,-3629.0],[-2992.0,8.696,-3629.0],[-2990.586,8.076,-3629.0]],
	"packing": ["Packing Company",72,54.,
		[-2603.799,4.63,-5822.36],[-2607.707,1.717,-5819.757],[-2611.121,1.696,-5817.54],
		[-2605.401,4.513,-5799.042],[-2606.0,4.1,-5799.0],[-2606.599,3.687,-5798.958]],
	"hotel": ["Old Hotel",72,56.,
		[-1444.015,3.513,-6206.044],[-1442.534,2.213,-6209.295],[-1441.385,6.991,-6213.016],
		[-1422.931,4.825,-6212.606],[-1423.0,5.7,-6213.0],[-1423.069,6.575,-6213.394]],
	"dealey": ["Dealey Crater",84,59.,
		[-1014.017,61.948,-6576.78],[-998.044,66.621,-6543.138],[-975.983,98.571,-6525.22],
		[-1075.354,28.525,-6339.355],[-1070.0,20.0,-6338.0],[-1064.646,11.474,-6336.645]],
}

const RANGERS := {
	"brushy": ["Brushy Wells",72,58.,
		[-96.884,2.045,2347.431],[-98.743,0.858,2343.839],[-101.186,6.326,2340.297],
		[-88.293,3.368,2319.89],[-88.986,3.0,2319.55],[-89.679,2.632,2319.21]],
	"elgin": ["Elgin Switch",72,55.,
		[717.909,4.179,2485.997],[722.909,2.042,2488.829],[727.817,2.292,2491.135],
		[759.532,5.385,2490.559],[759.019,5.0,2490.753],[758.506,4.615,2490.947]],
	"radio": ["Congress Radio",72,59.,
		[-98.884,5.712,3368.356],[-100.906,4.935,3370.049],[-102.866,3.559,3372.27],
		[-117.909,4.05,3368.374],[-117.947,3.34,3368.797],[-117.985,2.629,3369.22]],
	"tower": ["UT Tower",72,73.,
		[-78.,13.,3389.],[-65.,11.65,3388.],[-50.,9.6,3388.],
		[-49.,23.6,3345.],[-48.,22.7,3345.],[-47.35,22.5,3345.]],
	"pike": ["Ranger Headquarters",84,52.,
		[15.11,3.018,3341.8],[8.26,1.361,3339.393],[0.89,10.949,3338.2],
		[8.395,11.4,3293.8],[8.0,10.8,3294.0],[7.605,10.2,3294.2]],
	"terraces": ["Bee Cave Terraces",72,49.,
		[-857.001,30.295,3446.948],[-842.183,18.801,3451.604],[-829.571,8.133,3456.57],
		[-787.582,3.479,3429.013],[-788.0,3.0,3430.0],[-788.418,2.522,3430.987]],
	"clinic": ["Buda Crossing",72,51.,
		[-7.881,3.103,4400.979],[-12.401,1.389,4402.88],[-16.811,4.665,4405.329],
		[-48.517,4.73,4396.236],[-48.029,5.0,4396.93],[-47.541,5.27,4397.624]],
	"maize": ["Creedmoor Fields",84,58.,
		[417.009,2.147,4306.021],[417.095,-0.736,4309.384],[417.667,8.933,4313.033],
		[396.673,2.598,4324.156],[396.316,3.0,4325.345],[395.959,3.403,4326.534]],
}

const ITINERARIES := [SHOTS,STREETS,RANGERS]
const TITLES := ["Terrain","Cities","Rangers"]

var world
var marks: Array[Vector3] = []
var shot: Array
var region: String


func select(corridor,key: String) -> void:
	world = corridor
	for route: Dictionary in ITINERARIES:
		if route.has(key):
			shot = route[key]
			break
	region = REGIONS[key]
	far = 5500.
	set_cull_mask_value(GUIDE_LAYER,false)
	marks.clear()
	for i in range(3,9):
		var v: Array = shot[i]
		var h: float = world.relief.grade(v[0]-world.position.x,v[2]-world.position.z)
		marks.append(Vector3(v[0],v[1]+h,v[2]))


func arc(i: int,t: float) -> Vector3:
	return marks[i].lerp(marks[i+1],t).lerp(marks[i+1].lerp(marks[i+2],t),t)


func frame(t: float,pan := Vector2.ZERO,zoom := 0.) -> void:
	position = arc(0,t)
	look_at(arc(3,t))
	rotate_y(pan.x)
	rotate_object_local(Vector3.RIGHT,pan.y)
	fov = clampf(shot[2]+zoom,24.,85.)


func stage(focus := Vector3.INF) -> void:
	get_viewport().disable_3d = true
	if not focus.is_finite():
		focus = arc(0,.5)
	world.game.player.position = focus
	make_current()
	world.refresh(focus,true)
	world.director.update(focus,4.,true)


func busy() -> bool:
	var sectors = world.sectors
	return not world.uplands.queue.is_empty() or world.cities.busy() or not sectors.jobs.is_empty() or not sectors.building.is_empty() or sectors.pending != null


# The simulator is paused. Let only geometry advance between camera cuts.
func pump() -> void:
	if world.uplands.queue:
		world.uplands._process(1./FPS)
	world.sectors._process(1./FPS)
	world.cities._process(1./FPS)


func reveal() -> void:
	# A short hop may remain in an already-streamed sector. Its approach
	# markers normally listen for the player during physics ticks.
	for entry in get_tree().get_nodes_in_group(&"room_approach"):
		if not entry.room and not entry.is_queued_for_deletion():
			entry.check()
	world.terrain.set_camera(self)
	world.terrain.process_mode = Node.PROCESS_MODE_ALWAYS
	world.terrain.set_clipmap_target(self)
	world.terrain.snap()
	reset_physics_interpolation()
	get_viewport().disable_3d = false


# Move only the imported ambient animation clips while the title screen keeps
# NPC logic, quest timers, enemies, the player and physics paused.
func scenery(dt: float) -> void:
	world.population.advance(dt,global_position,true)
	for clip: AnimationPlayer in get_tree().get_nodes_in_group(&"local_ambient"):
		if not clip.is_playing() or clip.can_process():
			continue
		var pivot := clip.get_parent()
		if pivot is Node3D and pivot.global_position.distance_squared_to(global_position)<600.*600.:
			clip.advance(dt)
