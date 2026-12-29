extends SceneTree

# A beacon precedes the random lot draws. Deleting even one candidate
# silently changes many surviving structures. Compare both generations,
# including shells, heights, damage, precinct labels and rotations.
const BEACONS = preload("res://world/north/approaches.gd").CLEARINGS
const Layout = preload("res://world/cities/plan.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	for frame in 16:
		await physics_frame
	var world = scene.get_node("Game").corridor
	var prior := []
	for sector in world.plan.sectors:
		if not sector.id in BEACONS:
			prior.append(sector)
	if world.plan.sectors.size()-prior.size()!=BEACONS.size():
		printerr("Missing north sector")
		quit(1)
		return
	var original := Layout.new()
	original.setup({"plan":{"sectors":prior},"relief":world.relief,"roads":world.roads,"stops":world.stops})
	for district: String in ["dfw","waco"]:
		var before := {}
		var now := {}
		original.generate(district,before,Vector2.ZERO)
		world.cities.layout.generate(district,now,Vector2.ZERO)
		if before.total==0 or before.total!=now.total or before.tiles!=now.tiles:
			printerr("Map beacon changed unrelated parcels in ",district)
			quit(1)
			return
		print("PASS ",district," all ",now.total," lots preserved")
	quit(0)
