extends SceneTree

# Open the real game in an isolated test profile at a forecourt approach.
# With no display, check spawn, normal streaming and discovery, then quit.
const START := {
	"wattz":[[79,.27,21],-47.0,"TaylorReceiving"],
	"capitol":[[13,.27,50.5],-67.0,"AustinSuperDuper"]
}


func _initialize() -> void:
	start.call_deferred()


func start() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0] in START:
		push_error("Pass -- wattz or -- capitol")
		quit(2)
		return
	var id := args[0]
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	var game = zone.get_node("Game")
	var stream = game.corridor.sectors
	if not stream.forecourts.has(id):
		push_error("Import the private forecourts directory first")
		quit(1)
		return
	var player = game.player
	player.position = stream.location(id,START[id][0])
	player.rotation_degrees.y = START[id][1]
	player.reset_physics_interpolation()
	game.corridor.refresh(player.position)
	if DisplayServer.get_name()!="headless":
		return
	for frame in 6000:
		await physics_frame
		if not stream.busy() and stream.loaded.has(id) and player.is_on_floor():
			var site = stream.loaded[id].get_node_or_null(START[id][2])
			if site and site.done and not site.placements.is_empty() and id in game.progress.beacons:
				print("DISCOVERED ",id," player=",player.position," grounded=true")
				quit(0)
				return
	push_error("Did not reach "+id)
	quit(1)
