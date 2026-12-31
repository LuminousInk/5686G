extends RefCounted

# Follow the same title, cache gate, travel queue and landing as a player.
# Never load or attach a district here. The corridor owns its lifetime.
const Content = preload("res://content_path.gd")
const Iron = preload("../../../waco_exchange/model_audit.gd")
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
	return iron_bindings(key,world.sectors.loaded[key])


static func iron_bindings(key: String, sector: Node) -> bool:
	var zone: Variant = JSON.parse_string(FileAccess.get_file_as_string(Content.file("zones/"+key+".json")))
	if not zone is Dictionary or zone.get("id","")!=key or not Iron.BASELINE.has(key):
		return false
	var bodies := {}
	for part in sector.get_children():
		var id: String = part.get_meta("instance_id","")
		if id.is_empty():
			continue
		if bodies.has(id):
			print("Duplicate zone body ",id)
			return false
		bodies[id] = part
	var checked := 0
	var bound := 0
	for row in zone.objects:
		if not Iron.selected(row.instance_id):
			continue
		var body := bodies.get(row.instance_id) as StaticBody3D
		if not body or body.get_meta("ls_tag","")!=row.ls_tag or body.get_meta("mesh_path","")!=row.mesh_path:
			print("Missing or reassigned Iron body ",row.instance_id)
			return false
		checked += 1
		var path: String = body.get_meta("resolved_path","")
		if path.is_empty() and body.get_meta("placeholder_pending",false):
			continue
		var visual := body.get_node_or_null("VisualRoot")
		if path!=row.mesh_path or body.get_meta("placeholder_pending",true) or not visual \
				or visual.get_child_count()!=1 or visual.get_child(0).scene_file_path!=path \
				or not visual.find_children("*","MeshInstance3D",true,false).any(visible_mesh):
			print("Wrong Iron source ",row.instance_id)
			return false
		bound += 1
	print("IRON ",key," bodies=",checked," source_bound=",bound," pending=",checked-bound)
	return checked==Iron.BASELINE[key] and (OS.get_environment("NORTH_MODELS")!="1" or bound==checked)


static func visible_mesh(node: MeshInstance3D) -> bool:
	return node.is_visible_in_tree() and node.mesh!=null and node.mesh.get_surface_count()>0
