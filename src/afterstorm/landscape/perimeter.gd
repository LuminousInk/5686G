extends RefCounted

# When no freight archive supplies the plot wall, replace only the fallback
# unit boxes. Keep their transforms, upgrade animations, collision and tags.
const Fittings = preload("fittings.gd")
const AXIS := Vector3.RIGHT
const UP := Vector3.UP
const SIDE := Vector3.BACK
const STEEL := Color("69645b")
const LABEL := Color("c9bf9c80")
const SEAL := Color("27272780")
const EDGE_LOCK := Color("443a2c")
const SIGNAL := Color("dba24f80")
var skin: ShaderMaterial
var plots: Plots
var changes := {}
var shapes := {}
var active := false


func setup(yard_plots: Plots, finish: ShaderMaterial) -> void:
	plots = yard_plots
	skin = finish
	for i in plots.bodies.size():
		refresh(i)
	plots.child_entered_tree.connect(entered)


func entered(node: Node) -> void:
	# show_site creates the body first and fills it before the frame ends.
	if node.has_meta("plot"):
		refresh.call_deferred(int(node.get_meta("plot")))


func refresh(i: int) -> void:
	if not is_instance_valid(plots) or i < 0 or i >= plots.bodies.size():
		return
	var plot: Dictionary = plots.plan.plots[i]
	if plot.size != "wall" or plot.side != "boxes" or not is_instance_valid(plots.bodies[i]):
		return
	if changes.has(i) and changes[i].is_same_body(plots.bodies[i]):
		return
	var replacements := []
	var size := Vector3(PlotWall.span(plot) - .4, PlotWall.top(plot) - .06, 2.4)
	for item in plots.bodies[i].find_children("*", "MeshInstance3D", true, false):
		var part := item as MeshInstance3D
		if not part.mesh is BoxMesh or not part.scale.is_equal_approx(size):
			continue
		var mat := part.material_override as StandardMaterial3D
		if not mat or mat not in PlotBuild.paints.values():
			continue
		var paint := mat.albedo_color
		if not shapes.has(paint):
			shapes[paint] = container(paint)
		replacements.append([part, part.mesh, mat, shapes[paint]])
	changes[i] = Site.new(plots.bodies[i], replacements)
	changes[i].apply(active, skin)


func toggle(live: bool) -> void:
	active = live
	for site in changes.values():
		site.apply(live, skin)


class Site:
	var body: StaticBody3D
	var pieces: Array

	func _init(node: StaticBody3D, items: Array) -> void:
		body = node
		pieces = items

	func is_same_body(node: StaticBody3D) -> bool:
		return is_instance_valid(body) and body == node

	func apply(live: bool, skin: ShaderMaterial) -> void:
		for row in pieces:
			if not is_instance_valid(row[0]):
				continue
			row[0].mesh = row[3] if live else row[1]
			row[0].material_override = skin if live else row[2]


static func container(paint: Color) -> Mesh:
	var m := Fittings.new()
	var rib := paint.lightened(.043)
	var edge := paint.darkened(.29)
	m.block(edge,Vector3.ZERO,Vector3(.966,.94,.935))
	for side: float in [-1.,1.]:
		# Pressed trapezoidal ribs catch strips of the setting sun.
		var pitch := .952 / 15.
		for i in 15:
			var foot := AXIS * (i * pitch - .476) + SIDE * (.467 * side)
			var a := foot + AXIS * (.25 * pitch)
			var b := a + AXIS * (.14 * pitch) + SIDE * (.028 * side)
			var c := b + AXIS * (.38 * pitch)
			var d := c + AXIS * (.14 * pitch) - SIDE * (.028 * side)
			var h := UP * (.47 * side)
			m.sheet(paint, a - h, b - h, b + h, a + h)
			m.sheet(rib, b - h, c - h, c + h, b + h)
			m.sheet(paint, c - h, d - h, d + h, c + h)
		for end: float in [-1.,1.]:
			m.block(edge, Vector3(.486 * end,0.,.481 * side), Vector3(.026,1.,.038))
			m.block(rib, Vector3(0.,.48 * end,.482 * side), Vector3(.948,.041,.036))
			m.plate(LABEL, Vector3(.438 * end,-.48,.502 * side), AXIS * .022, UP * .0125 * side)
		m.plate(SEAL, Vector3(-.331 * side,.284,.497 * side),AXIS * .1165, UP * .093 * side)
		m.plate(LABEL, Vector3(-.331 * side,.313,.5 * side),AXIS * .1055, UP * .0225 * side)
		m.plate(SIGNAL, Vector3(.37 * side,.325,.497 * side),AXIS * .0445, UP * .056 * side)
		for i in 3:
			m.plate(LABEL,Vector3(-.34 * side,.266 - .024 * i,.5 * side),AXIS * (.0965 - i * .02),UP * .006 * side)
		# Two doors with edge seals, hinge leaves and separate locking rods.
		m.block(paint,Vector3(.488,0.,.223 * side), Vector3(.018,.931,.432))
		for h in [-.364,.0,.364]:
			m.block(STEEL,Vector3(.498,h,.427 * side),Vector3(.009,.047,.137))
		for z in [.111,.312]:
			m.block(STEEL,Vector3(.498,0.,z * side),Vector3(.008,.957,.021))
			m.block(EDGE_LOCK,Vector3(.503,-.19,z * side),Vector3(.011,.043,.126))
		m.block(edge, Vector3(0.,.481,.439 * side), Vector3(.949,.037,.049))
	# Fold the sheet steel on top and on the end opposite the doors. Only
	# the three exposed faces of each ridge contribute to the mesh.
	for i in 13:
		var p := Vector3(i*.072 - .432,.47,0.)
		fold(m,paint,p,SIDE * .415,AXIS * .022,UP * .014)
	for i in 7:
		var p := Vector3(-.483,0.,(i - 3) * .117)
		fold(m,paint,p,-UP * .444,SIDE * .046,-AXIS * .015)
	return m.triangles.commit()


static func fold(m, paint: Color, p: Vector3, length: Vector3, width: Vector3, height: Vector3) -> void:
	var edge := [p - width,p - width * .66 + height,p + width * .66 + height,p + width]
	for i in 3:
		m.sheet(paint,edge[i] - length,edge[i] + length,edge[i+1] + length,edge[i+1] - length)
