extends RefCounted

# The wire in hand: what the reticle says about it and the preview strung from the chosen source.
var yard
var grid
var line: MeshInstance3D


func _init(owner) -> void:
	yard = owner
	grid = owner.grid


# What the reticle says while wiring.
func describe() -> String:
	var body: StaticBody3D = grid.aimed()
	if not body:
		return "Aim at a generator or pylon" if grid.selected==Vector3.INF else "Aim at what it feeds"
	var point: Vector3 = body.get_meta("at")
	var id: String = body.get_meta("piece")
	var text: String = yard.specs[id].name
	var types: Dictionary = grid.types_now()
	var top: Vector3 = grid.root_of(point,grid.links)
	if grid.feeds(types[top]):
		text += "   %d/%d power used" % [grid.draw_of(top,types,grid.links),yard.specs[types[top]].power_produced]
	else:
		text += "   No power"
	if grid.selected!=Vector3.INF and grid.selected!=point:
		text += "\n"+("Cut this wire" if grid.links.get(point,Vector3.INF)==grid.selected else grid.fault(grid.selected,point,types,grid.links))
	elif grid.links.has(point) and id!="pylon":
		text += "\nCut this wire"
	return text.strip_edges()


# A live wire from the chosen source to wherever the player looks.
func trace() -> void:
	if grid.selected==Vector3.INF or not yard.placed.has(grid.selected):
		rest()
		return
	if not line:
		line = MeshInstance3D.new()
		line.mesh = ImmediateMesh.new()
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		line.material_override = StandardMaterial3D.new()
		line.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		line.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		yard.defense.add_child(line)
	var eye: Camera3D = yard.game.player.camera
	var from: Vector3 = yard.placed[grid.selected].get_node("Socket").global_position
	var body: StaticBody3D = grid.aimed()
	var to := eye.global_position-eye.global_basis.z*3
	var good: bool = grid.selected.distance_to(to)<=grid.LIMIT
	if body and body.get_meta("at")!=grid.selected:
		to = body.get_node("Socket").global_position
		good = grid.can_link(grid.selected,body.get_meta("at"),grid.types_now(),grid.links)
	line.material_override.albedo_color = grid.LIVE if good else grid.DEAD
	line.show()
	var mesh: ImmediateMesh = line.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 17:
		var x := i/16.0
		var at := from.lerp(to,x)+Vector3.DOWN*from.distance_to(to)*.18*x*(1-x)
		var side := (to-from).cross(eye.global_position-at).normalized()*.018
		mesh.surface_add_vertex(at-side)
		mesh.surface_add_vertex(at+side)
	mesh.surface_end()


func rest() -> void:
	if line:
		line.hide()
