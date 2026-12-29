extends SceneTree

# Open the real game in an isolated test profile at a forecourt approach.
# With no display, check spawn, normal streaming and discovery, then quit.
const START := {
	"wattz":["wattz",[79,.27,21],-47.0],
	"capitol":["capitol",[13,.27,50.5],-67.0],
	"recovery":["wattz",[96,.27,20],144.0],
	"poseidon":["capitol",[23,.27,14],-117.27],
	"seed":["wattz",[62,.27,98],-101.4,"BlacklandSeed"],
	"drumlin":["capitol",[-9.2,.27,-59.4],71.3,"DrumlinCounter"],
	"relay":["wattz",[-58,.27,-34],-163.5,"RelayHill"]
}
const ROOT := {"wattz":"TaylorReceiving","capitol":"AustinSuperDuper"}


func _initialize() -> void:
	start.call_deferred()


func start() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0] in START:
		push_error("Pass one stop after -- %s" % str(START.keys()))
		quit(2)
		return
	var stop: Array = START[args[0]]
	var id: String = stop[0]
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	var game = zone.get_node("Game")
	var stream = game.corridor.sectors
	if not stream.forecourts.has(id):
		push_error("Import the private forecourts directory first")
		quit(1)
		return
	var player = game.player
	player.position = stream.location(id,stop[1])
	player.rotation_degrees.y = stop[2]
	player.reset_physics_interpolation()
	game.corridor.refresh(player.position)
	var folder := OS.get_environment("FORECOURT_HUD")
	var headless := DisplayServer.get_name()=="headless"
	if not headless and folder.is_empty():
		return
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	for frame in 6000:
		await physics_frame
		if frame<39 or stream.busy() or game.corridor.cities.busy():
			continue
		if stream.loaded.has(id) and player.is_on_floor():
			var site = stream.loaded[id].get_node_or_null(stop[3] if stop.size()>3 else ROOT[id])
			if site and site.done and not site.placements.is_empty() and id in game.progress.beacons:
				print("DISCOVERED ",id," stop=",args[0]," player=",player.position," grounded=true")
				if headless:
					quit(0)
				else:
					await capture(game,folder.path_join(args[0]+"-hud.png"))
				return
	push_error("Did not reach "+id)
	quit(1)


func capture(game, path: String) -> void:
	root.disable_3d = false
	var player = game.player
	for i in 5:
		RenderingServer.force_draw(true,1./60.)
		await process_frame
	var live: bool = player.camera.current and player.is_physics_processing() and game.hud.visible
	var result := root.get_texture().get_image().save_png(path)
	print("PLAY ",path," active=",live," eye=",player.camera.global_position," saved=",result==OK)
	quit(int(not live or result!=OK))
