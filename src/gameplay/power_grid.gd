extends RefCounted

# Wires run from a generator to consumers, straight or through pylons. Each piece takes one feed.
const LIMIT := 14.0
const MAST := {"generator":Vector3(0,1.12,0),"auto_turret":Vector3(0,.55,.3),"light":Vector3(0,2.42,0),"pylon":Vector3(0,3.36,0),"water_pump":Vector3(0,1.35,0)}
const LIVE := Color("8dffb0")
const DEAD := Color("ff5138")
var yard
var links := {}
var selected := Vector3.INF
var beads := {}
var dark: StandardMaterial3D


func _init(owner) -> void:
	yard = owner


func attach(body: StaticBody3D, id: String) -> void:
	if not MAST.has(id):
		return
	body.set_meta("powered",feeds(id))
	var mount := Visuals.pivot(body,"Socket",MAST[id])
	# A small lamp at every terminal tells fed from dead at a glance.
	var bead := MeshInstance3D.new()
	bead.name = "Bead"
	bead.mesh = SphereMesh.new()
	bead.mesh.radius = .045
	bead.mesh.height = .09
	bead.mesh.radial_segments = 8
	bead.mesh.rings = 4
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(bead)
	if id=="light":
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.position = Vector3(0,2.2,.24)
		lamp.light_color = Color("ffcc86")
		lamp.omni_range = 10
		lamp.light_energy = 4
		lamp.hide()
		body.add_child(lamp)
	show_state(body)


func feeds(id: String) -> bool:
	return yard.specs[id].power_produced>0


func bead_paint(live: bool) -> StandardMaterial3D:
	if not beads.has(live):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = LIVE if live else DEAD
		beads[live] = mat
	return beads[live]


func show_state(body: StaticBody3D) -> void:
	var live: bool = body.get_meta("powered",false)
	body.get_node("Socket/Bead").material_override = bead_paint(live)
	if body.has_node("Lamp"):
		body.get_node("Lamp").visible = live
	var lens = body.get_node("VisualRoot").find_child("Lens",true,false)
	if lens is MeshInstance3D:
		lens.material_override = null if live else dull()


# Cold lamp glass.
func dull() -> StandardMaterial3D:
	if not dark:
		dark = StandardMaterial3D.new()
		dark.albedo_color = Color("26231e")
		dark.roughness = .25
	return dark


static func root_of(point: Vector3, current: Dictionary) -> Vector3:
	for i in current.size():
		if not current.has(point):
			break
		point = current[point]
	return point


# Units drawn by a piece and everything fed through it.
func draw_of(point: Vector3, types: Dictionary, current: Dictionary) -> int:
	var total := int(yard.specs[types[point]].power_used)
	for end in current:
		if current[end]==point:
			total += draw_of(end,types,current)
	return total


# Why this wire cannot run, or an empty string.
func fault(source: Vector3, target: Vector3, types: Dictionary, current: Dictionary) -> String:
	var a = types.get(source)
	var b = types.get(target)
	if not a or not b or not MAST.has(a) or not MAST.has(b) or source==target:
		return "Nothing to power there"
	if not feeds(a) and a!="pylon":
		return "Start from a generator or pylon"
	if feeds(b):
		return "Generators only give power"
	if current.has(target):
		return "Already wired"
	if source.distance_to(target)>LIMIT:
		return "Too far   ·   Use a pylon"
	var top := root_of(source,current)
	if top==target:
		return "That would loop"
	if feeds(types[top]) and draw_of(top,types,current)+draw_of(target,types,current)>yard.specs[types[top]].power_produced:
		return "Not enough power"
	return ""


func piece_types() -> Dictionary:
	return types_now()


func types_now() -> Dictionary:
	var types := {}
	for point in yard.placed:
		types[point] = yard.placed[point].get_meta("piece")
	return types


func can_link(source: Vector3, target: Vector3, types: Dictionary, current: Dictionary) -> bool:
	return fault(source,target,types,current).is_empty()


func connect_wire(source: Vector3, target: Vector3) -> bool:
	if not can_link(source,target,types_now(),links):
		return false
	attach_wire(source,target)
	return true


# Transfer only after validating the complete proposed grid. No failed move cuts power.
func transfer_wire(source: Vector3, target: Vector3) -> bool:
	if not links.has(target) or links[target]==source:
		return false
	var proposed := links.duplicate()
	proposed.erase(target)
	if not can_link(source,target,piece_types(),proposed):
		return false
	disconnect_wire(target)
	attach_wire(source,target)
	return true


func attach_wire(source: Vector3, target: Vector3) -> void:
	var consumer: StaticBody3D = yard.placed[target]
	var wire := Catenary.new()
	wire.name = "Wire"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1,.042,.042)
	mesh.subdivide_width = 32
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("231d16")
	mesh.material = rubber
	wire.mesh = mesh
	wire.swing_angle = .03
	wire.track_target = false
	wire.target_node = yard.placed[source].get_node("Socket")
	wire.length = wire.target_node.global_position.distance_to(consumer.get_node("Socket").global_position)+.06
	consumer.get_node("Socket").add_child(wire)
	links[target] = source
	refresh()


func refresh() -> void:
	for point in yard.placed:
		var body: StaticBody3D = yard.placed[point]
		var id: String = body.get_meta("piece")
		if MAST.has(id):
			body.set_meta("powered",feeds(yard.placed[root_of(point,links)].get_meta("piece")))
			show_state(body)


func disconnect_wire(target: Vector3) -> void:
	yard.placed[target].get_node("Socket/Wire").free()
	links.erase(target)
	refresh()


func remove(point: Vector3) -> void:
	for target in links.keys():
		if target==point or links[target]==point:
			disconnect_wire(target)
	if selected==point:
		selected = Vector3.INF


# Rewire to a remembered set of links.
func match_links(wanted: Dictionary) -> void:
	for target in links.keys():
		if wanted.get(target)!=links[target]:
			disconnect_wire(target)
	for target in wanted:
		if not links.has(target) and yard.placed.has(target) and yard.placed.has(wanted[target]):
			connect_wire(wanted[target],target)


func aimed() -> StaticBody3D:
	var body = yard.game.aim(12)
	return body if body is StaticBody3D and MAST.has(body.get_meta("piece","")) else null


func wire_action() -> void:
	var game = yard.game
	var body := aimed()
	if not body:
		selected = Vector3.INF
		game.notify("Aim at generator, then turret or light")
		return
	var point: Vector3 = body.get_meta("at")
	var id: String = body.get_meta("piece")
	if selected!=Vector3.INF and selected!=point and not feeds(id):
		if links.get(point,Vector3.INF)==selected:
			cut(point)
			return
		var proposed := links.duplicate()
		var transfer := proposed.has(point)
		if transfer:
			proposed.erase(point)
		var why := fault(selected,point,types_now(),proposed)
		if why:
			yard.feel.refuse(why if not transfer else "Transfer blocked   ·   Existing wire kept")
			return
		var before: Dictionary = yard.edit.record()
		var ok := transfer_wire(selected,point) if transfer else connect_wire(selected,point)
		if not ok:
			return
		yard.edit.commit(before,("Transferred " if transfer else "Wired ")+yard.specs[id].name)
		yard.feel.lift()
		game.notify("Power transferred" if transfer else ("Powered" if body.get_meta("powered") else "Linked   ·   No generator on this line yet"))
		# A line keeps going from the pylon it just reached.
		if id=="pylon":
			selected = point
	elif selected==point:
		selected = Vector3.INF
	elif feeds(id) or id=="pylon":
		selected = point
		yard.feel.tick()
		game.notify("Power source selected   •   Aim at destination and press Y" if not Front.touch else "Source selected   ·   Aim at what it feeds")
	elif links.has(point):
		cut(point)
	else:
		yard.feel.refuse("Start from a generator or pylon")


func cut(point: Vector3) -> void:
	var before: Dictionary = yard.edit.record()
	disconnect_wire(point)
	yard.edit.commit(before,"Disconnected")
	yard.feel.tick()
	yard.game.notify("Disconnected")


# Saved wires name buildings by their order in the save.
func snapshot() -> Array:
	var order: Array = yard.placed.keys()
	var rows := []
	for end in links:
		rows.append([order.find(links[end]),order.find(end)])
	return rows


func valid(rows, sites: Array) -> bool:
	if not rows is Array:
		return false
	var types := {}
	var temp := {}
	for site in sites:
		types[Vector3(site.x,site.y,site.z)] = site.building_id
	for row in rows:
		if not row is Array or row.size()!=2:
			return false
		var ends := []
		for i in row:
			if not SaveManager.integer(i,0,sites.size()-1):
				return false
			ends.append(Vector3(sites[int(i)].x,sites[int(i)].y,sites[int(i)].z))
		if not can_link(ends[0],ends[1],types,temp):
			return false
		temp[ends[1]] = ends[0]
	return true

