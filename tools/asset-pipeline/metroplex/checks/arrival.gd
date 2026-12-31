extends RefCounted

# Follow the same title, cache gate, travel queue and landing as a player.
# Never load or attach a district here. The corridor owns its lifetime.
const Iron = preload("../../../waco_exchange/iron_roles.gd")
var host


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
		if row.size()!=header.size() or row.size()<9:
			return ""
		var role := row[1]
		if role.begins_with("poster_"):
			continue
		var entry: Variant = records.get(role)
		if seen.has(role) or not entry is Dictionary or shared!=entry.has("images") \
				or (shared and not entry.images is Dictionary) or entry.get("ls_tag")!=row[2] \
				or entry.get("source_sha256")!=row[5] or entry.get("sha256")!=row[8] \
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


func arrive(key: String) -> bool:
	var stop: int = host.IDS.find(key)
	if stop<1:
		return false
	if host.game:
		host.pause()
	host.menu.pointer_activate(stop)
	if not host.menu.loading:
		return false
	# The real travel desk handles timeout, cancellation and rollback.
	while host.menu.loading:
		await host.get_tree().process_frame
	if host.current!=stop or not host.game or host.get_tree().paused:
		return false
	var world = host.game.corridor
	if host.loading_world(world) or world.sectors.failed or not world.sectors.loaded.has(key):
		return false
	return Iron.verify(key,world.sectors.loaded[key])
