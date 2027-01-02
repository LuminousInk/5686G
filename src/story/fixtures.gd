class_name Fixtures
extends Node3D

const Stock = preload("res://world/south/stock.gd")

# Things in the world that belong to the story: boards, crates, call boxes and the papers people left behind.
var game
var rows := []
var here := {}
# The same authored one-use radio box remains visible after the crystal
# fits. It is not an interaction target unless its original conditions hold.
var radio_display: StaticBody3D
var radio_labels: Array[Label3D] = []


func _init(session) -> void:
	game = session
	name = "Fixtures"
	rows = game.data("story/fixtures").fixtures


func _ready() -> void:
	game.story.fired.connect(func(_event): refresh.call_deferred())
	refresh()


func refresh() -> void:
	for row in rows:
		var due: bool = row.get("if",[]).all(game.story.has) and not row.get("unless",[]).any(game.story.has)
		if row.id=="radio_mast":
			refresh_radio_display(row,due)
			continue
		if row.get("hidden",false) or due==here.has(row.id):
			continue
		if due:
			here[row.id] = raise(row)
		else:
			here[row.id].queue_free()
			here.erase(row.id)


# The real existing Dead Air box is present when the actual job is underway,
# remains visible once the accepted mast repair commits, and disappears
# again if an earlier checkpoint is restored. No new interactive fixture.
func refresh_radio_display(row: Dictionary, due: bool) -> void:
	var live: bool = game.story.has("mast_live")
	var waiting: bool = game.story.at("side_dead_air","parts")
	if row.get("hidden",false) or not (due or live or waiting):
		here.erase(row.id)
		if is_instance_valid(radio_display):
			radio_display.collision_layer = 0
			radio_display.hide()
			radio_display.queue_free()
		radio_display = null
		radio_labels.clear()
		return
	if not is_instance_valid(radio_display):
		radio_display = raise(row)
		# Mount read-only status text onto both faces of this same original
		# utility-box envelope. Existing model/paint/collision shape stay intact.
		for side: float in [-1.0,1.0]:
			var label := Label3D.new()
			label.name = "RadioStatusRear" if side<0.0 else "RadioStatusFront"
			label.position = Vector3(0,float(row.size[1])*.76,side*(float(row.size[2])*.5+.014))
			label.rotation.y = PI if side<0.0 else 0.0
			label.font_size = 32
			label.pixel_size = .0018
			label.outline_size = 3
			label.double_sided = false
			label.shaded = false
			label.visibility_range_end = 12.0
			radio_display.add_child(label)
			radio_labels.append(label)
	# The original use-box is interactive only when originally due. A
	# powered/unpowered scenery box never blocks movement or reticle rays.
	if due:
		radio_display.collision_layer = 1
		radio_display.set_meta("fixture",row.id)
		here[row.id] = radio_display
	else:
		radio_display.collision_layer = 0
		if radio_display.has_meta("fixture"):
			radio_display.remove_meta("fixture")
		here.erase(row.id)
	for label: Label3D in radio_labels:
		label.text = "RADIO MAST\nRELAY LIVE" if live else "RADIO MAST\nFIT CRYSTAL" if due else "RADIO MAST\nNO CRYSTAL"
		label.modulate = Color("8dffb0") if live else Color("ffca80") if due else Color("c1a58d")


# Lets go of a thing that is about to move by itself.
func release(id: String) -> StaticBody3D:
	var body: StaticBody3D = here.get(id)
	here.erase(id)
	return body


func raise(row: Dictionary) -> StaticBody3D:
	if row.id=="fev_tanker" and not YardMoves.ready():
		row = row.merged(preload("res://gameplay/yard_layout_legacy.gd").TANKER,true)
	elif row.id=="radio_mast" and not YardMoves.ready() and game.plots.plan.get("yard_layout")==preload("res://gameplay/yard_layout_legacy.gd").LEGACY:
		row = row.merged(preload("res://gameplay/yard_layout_legacy.gd").MAST,true)
	var body := StaticBody3D.new()
	body.name = String(row.id).to_pascal_case()
	body.set_meta("fixture",row.id)
	var at := Vector3(row.at[0],row.at[1],row.at[2])
	if absf(at.x)>60 or absf(at.z)>60:
		at.y += ground(at)
	body.position = at
	body.rotation_degrees.y = row.get("yaw",0)
	add_child(body)
	var size := Vector3(.42,.56,.03)
	if row.has("model"):
		size = Vector3(row.size[0],row.size[1],row.size[2])
		# Keep the original quest body, verb and lifetime. The optional
		# owner mesh and pickup volume disappear together on collection.
		if row.has("drive_piece") and not Stock.read(row.drive_piece).is_empty():
			var kit := Stock.new()
			size = kit.place(row.drive_piece,row.id,Vector3.ZERO,size.x,0.,55.)
			kit.publish(body)
		else:
			var model := Visuals.mount(body,{"mesh_path":"res://archive/%s.gltf" % row.model})
			if model:
				model.scale = Vector3.ONE*float(row.get("scale",1))
				if String(row.model).begins_with("freight/"):
					YardShade.simplify(model,String(row.model).get_file())
			else:
				box(body,size,Color("5b4b38"),size.y*.5)
	else:
		sheet(body,row)
		if row.get("post",false):
			stake(body,at.y)
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	# Paper is easy to miss, so it catches the eye from a hand's width around it.
	hit.shape.size = size if row.has("model") else size+Vector3(.24,.24,.1)
	hit.position.y = size.y*.5 if row.has("model") else 0.0
	body.add_child(hit)
	return body


func ground(at: Vector3) -> float:
	var town: Town = game.town
	if at.x>95 and at.x<212 and at.z>-8 and at.z<122:
		return town.streets.height(at.x,at.z)
	return game.corridor.relief.grade(at.x-game.corridor.position.x,at.z-game.corridor.position.z)


# Two old planks on a post, for paper with no wall to hang on.
func stake(body: Node3D, high: float) -> void:
	for part in [[Vector3(.09,high+.42,.09),Vector3(0,(.42-high)*.5,-.09)],[Vector3(.62,.27,.03),Vector3(0,.145,-.03)],[Vector3(.58,.27,.03),Vector3(.02,-.135,-.03)]]:
		var plank := MeshInstance3D.new()
		plank.mesh = BoxMesh.new()
		plank.mesh.size = part[0]
		plank.position = part[1]
		plank.rotation.z = part[1].y*.09
		plank.material_override = PlotBuild.paint("wood",{"main":Color("6b5238")})
		plank.layers |= Visuals.BOUNCED
		body.add_child(plank)


func sheet(body: Node3D, row: Dictionary) -> void:
	var page := MeshInstance3D.new()
	page.mesh = QuadMesh.new()
	page.mesh.size = Vector2(.3,.4)
	page.rotation.z = (String(row.id).hash()%9-4)*.03
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("c9b98f")
	paper.roughness = 1
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	page.material_override = paper
	page.layers |= Visuals.BOUNCED
	body.add_child(page)
	var words := Label3D.new()
	words.text = String(row.get("text","")).left(130)
	words.font_size = 18
	words.pixel_size = .0011
	words.width = 240
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.modulate = Color("2b2116")
	words.outline_size = 0
	words.position.z = .004
	words.double_sided = false
	words.shaded = true
	words.rotation.z = page.rotation.z
	words.visibility_range_end = 6
	body.add_child(words)


func box(body: Node3D, size: Vector3, tint: Color, high: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	part.mesh.size = size
	part.position.y = high
	part.material_override = PlotBuild.paint("steel",{"main":tint})
	body.add_child(part)


func row_of(id: String) -> Dictionary:
	for row in rows:
		if row.id==id:
			return row
	return {}


func hint(id: String) -> String:
	return row_of(id).get("verb","Read")


func use(id: String) -> bool:
	var row := row_of(id)
	# Preserve the historical hidden paper as data, not a new interaction.
	if id=="no6_tag" or row.get("event","")=="tag_read":
		return false
	if row.has("event"):
		if row.get("keep",true):
			game.story.mark(row.event)
		game.story.fire(row.event)
	if row.has("talk"):
		return game.conversation.start(row.talk,here[id])
	if not game.story.read.has(id):
		game.story.read[id] = true
		game.story.learn(10)
		if row.has("items"):
			game.bag.exchange(row["items"])
	if row.has("text"):
		game.modal = String(row.title).to_upper()+"\n\n"+row.text
	return true
