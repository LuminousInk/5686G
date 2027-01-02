extends RefCounted
const Art = preload("res://world/owner_mission/kit.gd")
const Site = preload("res://world/owner_mission/site.gd")
const Ward = preload("res://world/population/votives.gd")
const Well = preload("res://world/population/court_well.gd")

static func bind_site(world) -> void:
	if Art.selected():
		world.sectors.sector_started.connect(dress.bind(world))

static func dress(id: String,_entries: Array,world) -> void:
	if id!="mission":
		return
	var root: Node3D = world.sectors.loaded[id]
	if root.has_node("OriginalMissionCourtyard"):
		return
	var room := preload("res://interiors/infirmary.tscn").instantiate()
	room.name = "OriginalInfirmary"
	room.set_meta("owner_original_mission_geometry",true)
	root.add_child(room)
	room.global_position = world.sectors.location(id,[45,0,-30])
	preload("res://world/garden.gd").probe(room,Vector3(0,2,0),Vector3(7.8,4.,7.8))
	var site := Site.new()
	site.begin(world,root)
	Ward.new().fill(site)
	Well.new().fill(site)
	site.finish()
