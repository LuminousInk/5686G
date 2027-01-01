extends RefCounted

# Follow the same title, cache gate, travel queue and landing as a player.
# Never load or attach a district here. The corridor owns its lifetime.
const Iron = preload("../../../waco_exchange/iron_roles.gd")
var host


func scene_mesh(scene: PackedScene) -> Mesh:
	# Inspect the one mesh already held by the sector's prefetched scene.
	var state := scene.get_state()
	var result: Mesh
	for node in state.get_node_count():
		if state.get_node_type(node)!=&"MeshInstance3D":
			continue
		if result:
			return null
		for prop in state.get_node_property_count(node):
			if state.get_node_property_name(node,prop)==&"mesh":
				result = state.get_node_property_value(node,prop) as Mesh
		if not result:
			return null
	return result


func reviewed(entry: Variant, row: PackedStringArray, shared: bool) -> bool:
	if row.size()!=13 or not entry is Dictionary or shared!=entry.has("images") \
			or (shared and not entry.images is Dictionary) or not entry.get("spec") is Array or entry.spec.size()<3:
		return false
	return entry.get("ls_tag")==row[2] and entry.get("source_sha256")==row[5] and entry.get("sha256")==row[8] \
		and entry.spec[0]==row[4].get_file().to_int() and entry.spec[1]==row[6].to_int() and entry.spec[2]==row[7].to_float() \
		and entry.get("triangles")==row[9].to_int() and entry.get("surfaces")==row[10].to_int() \
		and entry.get("texture_edge")==row[11].to_int()


func generation(records: Dictionary, kit: String) -> String:
	# Both historical receipts remain usable. Never label an embedded or
	# mixed install as the current shared-map generation.
	if records.is_empty():
		return ""
	var first: Variant = records.values().front()
	var shared: bool = first is Dictionary and first.has("images")
	var name := "sources_shared.csv" if shared else "sources.csv"
	var folder: String = get_script().resource_path.get_base_dir()
	var file := FileAccess.open(folder.path_join("../"+name),FileAccess.READ)
	if not file:
		return ""
	var header := file.get_csv_line()
	var seen := {}
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size()==1 and row[0].is_empty():
			continue
		if row.size()!=header.size() or row.size()!=13:
			return ""
		var role := row[1]
		if role.begins_with("poster_"):
			continue
		if seen.has(role) or not reviewed(records.get(role),row,shared) \
				or FileAccess.get_sha256(kit+role+".glb")!=row[8]:
			print("Unverified district source ",role)
			return ""
		seen[role] = true
	if seen.size()!=records.size():
		return ""
	return "shared" if shared else "embedded"


func open(tree: SceneTree) -> bool:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	if not scene:
		return false
	host = scene.instantiate()
	tree.root.add_child(host)
	await tree.process_frame
	if host.startup:
		host.startup.title.command.emit("travel")
	else:
		var front = host.menu.front_page
		front.at = front.rows().find_custom(func(row): return row[1]=="explore")
		if front.at<0:
			return false
		front.act()
	return host.menu.opened and host.menu.exploring


func close() -> void:
	if not host:
		return
	# With --fixed-fps the desk's shutdown timer can finish before the
	# audio mixer processes even one stop request. Pace only those final ticks.
	var tree: SceneTree = host.get_tree()
	var pace := func(): OS.delay_usec(ceili(1_000_000.0/Engine.physics_ticks_per_second))
	tree.process_frame.connect(pace)
	await host.shutdown()
	tree.process_frame.disconnect(pace)


func arrive(key: String) -> bool:
	if not await land(key):
		return false
	return Iron.verify(key,host.game.corridor.sectors.loaded[key])


func land(key: String) -> bool:
	var stop: int = host.IDS.find(key)
	if stop<1:
		return false
	if host.game:
		host.pause()
	host.menu.pointer_activate(stop)
	if not host.menu.loading:
		return false
	# The graphics survey disables continuous drawing. The travel desk still
	# awaits frame_post_draw to present the loading screen before publishing.
	if DisplayServer.get_name()!="headless" and not RenderingServer.render_loop_enabled:
		RenderingServer.force_draw(false)
	# The real travel desk handles timeout, cancellation and rollback.
	while host.menu.loading:
		await host.get_tree().process_frame
	if host.current!=stop or not host.game or host.get_tree().paused:
		return false
	var world = host.game.corridor
	if host.loading_world(world) or world.sectors.failed or not world.sectors.loaded.has(key):
		return false
	return true
