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
	"span":"Chalk Basin", "metro":"Glowing Metroplex"}
var world
var marks: Array[Vector3] = []
var shot: Array
var region: String


func select(corridor,key: String) -> void:
	world = corridor
	shot = SHOTS[key]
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
	for clip: AnimationPlayer in get_tree().get_nodes_in_group(&"local_ambient"):
		if not clip.is_playing() or clip.can_process():
			continue
		var pivot := clip.get_parent()
		if pivot is Node3D and pivot.global_position.distance_squared_to(global_position)<600.*600.:
			clip.advance(dt)
