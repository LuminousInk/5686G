class_name TownMarks
extends Node3D

# What two centuries put into Temple's surfaces: oil under the cars, patched and
# broken tar, dried puddles in the gutters, rust below fixings, smoke over boarded
# windows. Each mark carries colour, relief and shine, placed by rule from the plan.
# tools/mark_materials.py makes the pictures.
#
# The desktop renderer projects them as decals, which cost no draw calls. The phone
# renderer has no decals, so there the ground marks are draped sheets, a draw for
# each kind in a cell, and the walls go without.
const PICTURES := "res://world/marks/%s_%s.png"
const GROUND := ["oil","crack","patch","silt"]
const CELL := 36.0
const SHEET := 4
var town: Town
var dice := RandomNumberGenerator.new()
# Each row is [kind, pose, size, strength]. A pose's Y points out of the surface.
var rows := []


static func spread(owner_town: Town) -> void:
	var marks := TownMarks.new()
	marks.name = "Marks"
	owner_town.add_child(marks)
	marks.lay(owner_town,Picture.simple(),int(GameSettings.value("quality"))==0)


func lay(owner_town: Town, sheets: bool, near: bool) -> void:
	town = owner_town
	dice.seed = 1913
	for street in town.plan.streets:
		if not street.get("walk_only",false):
			carriageway(street)
	# An installation without the car models has no cars to leak.
	if town.has_node("CoveredCar"):
		for row in town.plan.props.covered_car.filter(town.industry.retain):
			parked(row)
	for i in town.plan.lots.size():
		walls(i)
	if sheets:
		drape()
	else:
		project(near)


func carriageway(street: Dictionary) -> void:
	var along := 1 if street.from[0]==street.to[0] else 0
	var low: float = minf(street.from[along],street.to[along])+2
	var high: float = maxf(street.from[along],street.to[along])-2
	# Patches lie square to the road, where a pipe was dug up.
	var at := low+dice.randf()*6
	while at<high:
		ground("patch",place(street,at,dice.randf_range(-2.9,2.9)),along*PI*.5+(PI*.5 if dice.randf()<.4 else 0.0),dice.randf_range(1.5,2.9),.9)
		at += dice.randf_range(10,19)
	at = low+dice.randf()*4
	while at<high:
		ground("crack",place(street,at,dice.randf_range(-3.6,3.6)),dice.randf()*TAU,dice.randf_range(1.6,3.4),.95)
		at += dice.randf_range(4.5,9)
	# Water ran to the gutter and dried there. Engines idled by the kerb.
	for side in [-1.0,1.0]:
		at = low+dice.randf()*9
		while at<high:
			ground("silt",place(street,at,side*(street.half-dice.randf_range(.6,1.1))),dice.randf()*TAU,dice.randf_range(1.3,2.4),dice.randf_range(.6,.9))
			at += dice.randf_range(9,18)
		at = low+dice.randf()*8
		while at<high:
			ground("oil",place(street,at,side*(street.half-dice.randf_range(1.3,2.2))),dice.randf()*TAU,dice.randf_range(.7,1.5),dice.randf_range(.6,1))
			at += dice.randf_range(8,20)


func place(street: Dictionary, at: float, out: float) -> Vector2:
	return Vector2(street.from[0]+out,at) if street.from[0]==street.to[0] else Vector2(at,street.from[1]+out)


# A car that has not moved since the war has emptied itself on the road.
func parked(row: Array) -> void:
	var nose := Vector2.from_angle(-deg_to_rad(row[2])+PI*.5)
	for end in [[1.25,1.9],[-1.1,1.1]]:
		ground("oil",Vector2(row[0],row[1])+nose*end[0],dice.randf()*TAU,end[1]*dice.randf_range(.85,1.15),1)


func ground(kind: String, p: Vector2, turn: float, size: float, strength: float) -> void:
	# A mark that would lie over a kerb or an edge is left out.
	var level := town.lift([p.x,p.y])
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var q: Vector2 = p+(corner*size*.36).rotated(-turn)
		if absf(town.lift([q.x,q.y])-level)>.01:
			return
	var land := town.streets
	var up := Vector3(land.height(p.x-.5,p.y)-land.height(p.x+.5,p.y),1,land.height(p.x,p.y-.5)-land.height(p.x,p.y+.5)).normalized()
	rows.append([kind,Transform3D(Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,turn),Vector3(p.x,land.height(p.x,p.y)+level,p.y)),Vector2(size,size),strength])


func walls(index: int) -> void:
	var lot: Dictionary = town.plan.lots[index]
	var design: Dictionary = town.plan.designs[lot.design]
	var pose: Transform3D = town.get_node(String(lot.id)).transform
	var bay: float = town.plan.bay
	var storey: float = town.plan.floor
	var half: float = design.bays*bay*.5
	var high: float = design.front.size()*storey
	# Smoke got out over the boards of some of the shut windows.
	for pair in town.plan.boarded:
		if int(pair[0])==index and dice.randf()<.55:
			hang("soot",pose,Vector3((int(pair[1])+.5)*bay-half,storey*.72,0),Vector3.BACK,Vector2(2.5,2.9),dice.randf_range(.55,.85),.48)
	# Iron bleeds from the cornice and from under the sills.
	for k in int(design.bays):
		if dice.randf()<.42:
			hang("rust",pose,Vector3((k+.5)*bay-half+dice.randf_range(-1,1),high-.12,0),Vector3.BACK,Vector2(dice.randf_range(.9,1.7),dice.randf_range(1.3,2.3)),dice.randf_range(.6,1),-.48)
	for side in [-1.0,1.0]:
		for k in int(design.deep):
			if dice.randf()<.5:
				hang("rust",pose,Vector3(side*half,high*dice.randf_range(.55,.97),-(k+dice.randf_range(.2,.8))*bay),Vector3.RIGHT*side,Vector2(dice.randf_range(1,2.2),dice.randf_range(1.6,3.2)),dice.randf_range(.6,1),-.48)


# Hangs a picture on a wall of a lot. from is how far up its own height the point sits.
func hang(kind: String, pose: Transform3D, at: Vector3, out: Vector3, size: Vector2, strength: float, from: float) -> void:
	var down := Vector3.DOWN
	var middle := at-down*size.y*from
	rows.append([kind,pose*Transform3D(Basis(out.cross(down),out,down),middle),size,strength])


func project(near: bool) -> void:
	for row in rows:
		var mark := Decal.new()
		var wall: bool = not row[0] in GROUND
		# Deep enough for trim and uneven tar, too shallow to climb a boot or a wheel.
		mark.size = Vector3(row[2].x,.7 if wall else .26,row[2].y)
		mark.transform = row[1]
		mark.texture_albedo = load(PICTURES % [row[0],"color"])
		if not wall:
			mark.texture_normal = load(PICTURES % [row[0],"normal"])
			mark.texture_orm = load(PICTURES % [row[0],"orm"])
		mark.modulate = Color(1,1,1,row[3])
		mark.normal_fade = .6
		mark.upper_fade = .05
		mark.lower_fade = .05
		# The town and its roads are on the bounce layer, people are not.
		mark.cull_mask = Visuals.BOUNCED
		mark.distance_fade_enabled = true
		mark.distance_fade_begin = (16.0 if near else 30.0)+(12.0 if wall else 0.0)
		mark.distance_fade_length = 8
		add_child(mark)


# Every other ground mark, cut from the road's own shape so nothing floats on a slope.
func drape() -> void:
	var cells := {}
	for i in rows.size():
		if i%2 or not rows[i][0] in GROUND:
			continue
		var at: Vector3 = rows[i][1].origin
		var key := [rows[i][0],floori(at.x/CELL),floori(at.z/CELL)]
		if not cells.has(key):
			cells[key] = []
		cells[key].append(rows[i])
	var paint := {}
	for key in cells:
		if not paint.has(key[0]):
			paint[key[0]] = sheet_paint(key[0])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var middle: Vector3 = cells[key][0][1].origin
		for n in cells[key].size():
			sheet(st,cells[key][n],middle,n*(SHEET+1)*(SHEET+1))
		st.generate_tangents()
		var view := MeshInstance3D.new()
		view.mesh = st.commit()
		view.material_override = paint[key[0]]
		view.position = middle
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.visibility_range_end = 40
		add_child(view)


func sheet(st: SurfaceTool, row: Array, middle: Vector3, first: int) -> void:
	var pose: Transform3D = row[1]
	var level := town.lift([pose.origin.x,pose.origin.z])
	for j in SHEET+1:
		for i in SHEET+1:
			var uv := Vector2(i,j)/SHEET
			var p := pose*Vector3((uv.x-.5)*row[2].x,0,(uv.y-.5)*row[2].y)
			p.y = town.streets.height(p.x,p.z)+level+.012
			st.set_color(Color(1,1,1,row[3]))
			st.set_normal(pose.basis.y)
			st.set_uv(uv)
			st.add_vertex(p-middle)
	for j in SHEET:
		for i in SHEET:
			var a := first+j*(SHEET+1)+i
			for k in [a,a+1,a+SHEET+1,a+1,a+SHEET+2,a+SHEET+1]:
				st.add_index(k)


func sheet_paint(kind: String) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.albedo_texture = load(PICTURES % [kind,"color"])
	paint.normal_enabled = true
	paint.normal_texture = load(PICTURES % [kind,"normal"])
	paint.roughness_texture = load(PICTURES % [kind,"orm"])
	paint.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	# The road's own shine is faint. At the usual strength a dark stain in the
	# shade picks up so much sky that it turns paler than the tar.
	paint.metallic_specular = .12
	return paint
