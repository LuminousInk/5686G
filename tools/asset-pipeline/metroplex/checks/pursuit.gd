extends SceneTree

# Exercise the two existing Dealey slots through the actual encounter
# director. No actor teleport, nav mesh substitute or encounter added.
const POINTS := {
	"bridge":[-36.,-4.45],
	"coach":[-61.,-6.27],
	"corner":[-96.,-4.42]
}
var game
var w
var player
var origin: Vector3


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.disable_3d = true
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	for i in 14:
		await physics_frame
	game = scene.get_node("Game")
	w = game.corridor
	player = game.player
	# setup() normally rolls a new seed. Keep source/owner paths comparable.
	game.progress.corridor_seed = int(OS.get_environment("DFW_SEED")) if OS.has_environment("DFW_SEED") else 1836
	w.set_physics_process(false)
	for child in player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	var at: Vector3 = w.sectors.location("dealey",[-36.,.1,-4.45])
	player.position = at
	w.refresh(at)
	w.director.update(at,7.)
	for i in 7000:
		await process_frame
		if not w.cities.busy() and not w.sectors.busy():
			break
	var sector = w.sectors.loaded.get("dealey")
	var expect_site := OS.get_environment("DFW_SOURCE_ONLY")!="1"
	if not sector or sector.has_node("District_dealey")!=expect_site or w.sectors.busy() or w.sectors.failed:
		push_error("Missing Dealey district")
		quit(1)
		return
	origin = sector.global_position
	origin.y = 0.
	var count := 0
	var failed := 0
	var args := OS.get_cmdline_user_args()
	for key in POINTS:
		if args.is_empty() or key in args:
			count += 1
			if not await chase(key):
				failed += 1
	scene.queue_free()
	await process_frame
	print("CHASE failures=",failed," cases=",count)
	quit(int(failed!=0 or count==0))


func chase(key: String) -> bool:
	var direct = w.encounters
	if direct.threats.has("dealey"):
		direct.retire("dealey")
	var xz: Array = POINTS[key]
	player.position = w.sectors.location("dealey",[xz[0],.18,xz[1]])
	player.velocity = Vector3.ZERO
	player.move(Vector2.ZERO)
	game.hp = game.progress.max_hp()
	for i in 16:
		await physics_frame
	var start: Vector3 = player.position
	seed(20261229)
	var initial: int = game.hp
	direct.update(start,1.)
	var actors: Array = direct.threats.get("dealey",[])
	if actors.size()!=2:
		print("Wrong actors ",actors.size())
		return false
	var best := [INF,INF]
	var strike := 0
	var spent := 0
	for tick in 2200:
		await physics_frame
		direct.update(player.position,1./60.)
		spent += 1
		if strike==0 and game.hp<initial:
			strike = spent
		for i in 2:
			best[i] = minf(best[i],actors[i].position.distance_to(player.position))
			if OS.has_environment("DFW_TRACE") and tick%90==0:
				trace(tick,i,actors[i])
		if strike and best.max()<6.1:
			break
		if game.hp<=0:
			break
	var ok: bool = best.max()<6.1 and strike>0 and player.position.distance_to(start)<2.
	print("CONTACT ",key," ok=",ok," ticks=",spent," first_hit=",strike," nearest=",best,
		" final=",actors[0].position-origin," ",actors[1].position-origin," player=",player.position-origin)
	return ok



func trace(tick: int, who: int, actor: CharacterBody3D) -> void:
	var contact := ""
	for j in actor.get_slide_collision_count():
		var collision := actor.get_slide_collision(j)
		var hit := collision.get_collider() as Node
		if hit and absf(collision.get_normal().y)<.86:
			var face := collision.get_collider_shape() as Node
			contact += str(hit.name,"/",face.name if face else "?",collision.get_normal())
	print("SAMPLE ",who," ",tick," ",actor.position-origin," ",contact)
