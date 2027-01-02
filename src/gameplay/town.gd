class_name Town
extends Node3D

# Temple: the small town the yard belongs to, laid along the road between the yard gate and I-35.
# Shells come from res://archive/temple. Without them every lot is still a solid, plain block.
const ART := "res://archive/temple/"
const OwnerYard := preload("res://private_preview/owner_derived_yard.gd")
const TEMPLE_PIECES := ["hotel","shop_a","shop_b","shop_c","shop_d","hall","warehouse","compress","machine_shop","depot_store","house"]
# Half width, height and half depth of what a prop blocks; the rest is only scenery.
const SOLID := {"covered_car":Vector3(.88,1.4,2.15),"barrier":Vector3(.76,.8,.3),"barrier_tall":Vector3(.78,1.1,.22),"street_lamp":Vector3(.12,3.8,.12),"power_pole":Vector3(.12,6,.12),"utility_box":Vector3(.26,1.1,.21),"hydrant":Vector3(.15,.8,.15),"bench":Vector3(.58,.5,.25)}
const NEAR := 42.0
const BOARDS := ["7b2f24","2f5358","3f4a31","8a6a2c","2e2c2b"]
# Real existing Temple storefronts, not new props or fictitious services.
const SERVICE_LINES := {
	"WILDFLOWER DINER":"MEALS / SUPPLIES",
	"RAILHEAD HOTEL":"REST / RECOVERY",
	"RADIO REPAIR":"HOLLIS PIKE",
	"TEMPLE CITY HALL":"MARSHAL RUSK",
	"FREIGHT DEPOT":"FREIGHT RECORDS",
	"BUS STATION":"NO BUS SERVICE"
}
# Direction arrows are read facing each existing board, not world north.
# All four are on the authored access-walk/Main/Second Street junction path.
const WAYFINDING_LINES := {
	"BLACKLAND COLD STORAGE":"← MAIN ST / RADIO",
	"TEMPLE HARDWARE":"← DINER / HOTEL",
	"FEED AND SEED":"RADIO REPAIR →",
	"ROAD HOUSE":"← SECOND ST / MAIN"
}
const SERVICE_NOTICES := {
	"WILDFLOWER DINER":"Mabel Tran serves meals and water. Ask Cass Wheelock about supplies nearby.",
	"RAILHEAD HOTEL":"Ask Lottie Greer about a short rest or recovery.",
	"RADIO REPAIR":"Hollis Pike handles radio repairs and convoy radio leads.",
	"TEMPLE CITY HALL":"Marshal Rusk handles local concerns. Report threats to Temple.",
	"FREIGHT DEPOT":"Freight orders and records. Ask Cass Wheelock at the Wildflower.",
	"BUS STATION":"No scheduled service."
}
var game
var plan := {}
var streets: TownStreets
var tones := {}
var service_signs := {}
var industry = preload("res://world/south/temple.gd").new()


func setup(session, town: Dictionary) -> void:
	game = session
	plan = town
	name = "Temple"
	streets = TownStreets.new(game.corridor.relief,-game.corridor.position,plan)
	streets.build(self)
	var shells := pieces("temple")
	if OwnerYard.handles(ART+"temple.gltf"):
		# Explicit original owner art may not silently become the former plain lots.
		if shells.size()!=22 or plan.lots.size()!=18:
			OwnerYard.fail("exact original Temple shell/lot roster")
			get_tree().quit(2)
			return
		for row in plan.lots:
			if not shells.has(row.design) or not shells.has(row.design+"_far"):
				OwnerYard.fail("exact original Temple near/far role "+String(row.design))
				get_tree().quit(2)
				return
	for i in plan.lots.size():
		lot(plan.lots[i],shells,i)
	# Existing story restore/quest event updates the actual diner sign.
	# Nothing polls on the rendering or physics frame.
	var story = game.get("story")
	if is_instance_valid(story) and service_signs.has("WILDFLOWER DINER"):
		story.fired.connect(func(event: String):
			if event in ["quest:special_deal","restored"]:
				refresh_service_signs())
		refresh_service_signs()
	freight()
	boards()
	industry.prepare(self,plan)
	for id in plan.props:
		var rows: Array = plan.props[id]
		if id=="covered_car":
			rows = rows.filter(industry.retain)
		if not rows.is_empty():
			props(id,rows)


func pieces(file: String) -> Dictionary:
	var found := {}
	var path := ART+file+".gltf"
	var selected: bool = file=="temple" and OwnerYard.handles(path)
	var scene: Node
	if selected:
		scene = OwnerYard.make(path)
		if scene==null:
			return found
	else:
		if not ResourceLoader.exists(path,"PackedScene"):
			return found
		scene = (load(path) as PackedScene).instantiate()
	for part in scene.find_children("*","MeshInstance3D",true,false):
		var key:=String(part.name)
		if selected and (found.has(key) or part.mesh==null or part.mesh.get_surface_count()==0 or not part.transform.is_equal_approx(Transform3D.IDENTITY) or (key.trim_suffix("_far") not in TEMPLE_PIECES)):
			scene.free()
			OwnerYard.fail("original Temple named mesh/identity transform "+key)
			return {}
		found[key] = part.mesh
	scene.free()
	return found


# Brick and render share one set of maps; a handful of tints keep neighbours apart.
func tone(mesh: Mesh, surface: int, tint: int) -> Material:
	var source := mesh.surface_get_material(surface)
	if tint==0 or source==null or not (source.resource_name.ends_with("brick") or source.resource_name.ends_with("plaster")):
		return null
	var key := "%s%d" % [source.resource_name,tint]
	if not tones.has(key):
		var copy: StandardMaterial3D = source.duplicate()
		copy.albedo_color = Color(plan.tints[tint])
		tones[key] = copy
	return tones[key]


func lot(row: Dictionary, shells: Dictionary, index: int) -> void:
	var design: Dictionary = plan.designs[row.design]
	var size := Vector3(design.bays*plan.bay,design.front.size()*plan.floor,design.deep*plan.bay)
	var body := StaticBody3D.new()
	body.name = row.id
	body.position = Vector3(row.at[0],streets.height(row.at[0],row.at[1])+TownStreets.KERB,row.at[1])
	body.rotation_degrees.y = row.turn
	add_child(body)
	var hit := CollisionShape3D.new()
	hit.shape = BoxShape3D.new()
	hit.shape.size = size+Vector3(.3,plan.skirt+.6,.3)
	hit.position = Vector3(0,(size.y+.6-plan.skirt)*.5,-size.z*.5)
	body.add_child(hit)
	var shell := MeshInstance3D.new()
	shell.layers |= Visuals.BOUNCED
	if shells.has(row.design):
		shell.mesh = shells[row.design]
		if OwnerYard.handles(ART+"temple.gltf"):
			shell.set_meta("owner_original_temple_mesh_role",String(row.design))
			shell.set_meta("owner_original_temple_source_sha256",OwnerYard.records[ART+"temple.gltf"].source_gltf_sha256)
		for surface in shell.mesh.get_surface_count():
			shell.set_surface_override_material(surface,tone(shell.mesh,surface,row.tint))
	else:
		shell.mesh = BoxMesh.new()
		shell.mesh.size = hit.shape.size
		shell.position = hit.position
		shell.material_override = PlotBuild.paint("clay" if design.kit=="works" else "sand",{})
	body.add_child(shell)
	# Past a street's width the trim is smaller than a pixel, so a plain-walled twin takes over.
	if shells.has(row.design+"_far"):
		shell.visibility_range_end = NEAR
		var far := MeshInstance3D.new()
		far.mesh = shells[row.design+"_far"]
		if OwnerYard.handles(ART+"temple.gltf"):
			far.set_meta("owner_original_temple_mesh_role",String(row.design)+"_far")
			far.set_meta("owner_original_temple_source_sha256",OwnerYard.records[ART+"temple.gltf"].source_gltf_sha256)
		for surface in far.mesh.get_surface_count():
			far.set_surface_override_material(surface,tone(far.mesh,surface,row.tint))
		far.layers |= Visuals.BOUNCED
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far.visibility_range_begin = NEAR
		body.add_child(far)
	# A plain block throws the same shadow as a hundred windowsills.
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade := MeshInstance3D.new()
	shade.mesh = BoxMesh.new()
	shade.mesh.size = size+Vector3(-.1,.66,-.1)
	shade.position = Vector3(0,size.y*.5+.33,-size.z*.5)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	body.add_child(shade)
	if row.sign:
		# Additional service lettering only belongs to the actual original
		# Temple shell, never the fallback box.
		body.set_meta("temple_original_sign_shell",shells.has(row.design))
		board(body,row.sign,size,index,design.kit=="works")


func board(body: Node3D, text: String, size: Vector3, index: int, works: bool) -> void:
	var panel := MeshInstance3D.new()
	panel.mesh = BoxMesh.new()
	var letter := .62 if works else .5
	var wide := minf(size.x-1.2,text.length()*letter*.72+.9)
	panel.mesh.size = Vector3(wide,letter+.42,.1)
	panel.position = Vector3(0,3.05,.32)
	panel.layers |= Visuals.BOUNCED
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(BOARDS[index%BOARDS.size()])
	paint.roughness = .8
	paint.normal_enabled = true
	paint.normal_texture = preload("res://rendering/materials/iron_normal.png")
	paint.uv1_triplanar = true
	panel.material_override = paint
	body.add_child(panel)
	var original: bool = body.get_meta("temple_original_sign_shell",false)
	var service: String = SERVICE_LINES.get(text,"") if original else ""
	var direction: String = WAYFINDING_LINES.get(text,"") if original else ""
	var caption: String = service if not service.is_empty() else direction
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = (letter if caption.is_empty() else letter*.83)/70.0
	label.outline_size = 0
	label.modulate = Color("d9cba8")
	label.position = panel.position+Vector3(0,0 if caption.is_empty() else .125,.06)
	label.shaded = true
	label.double_sided = false
	label.visibility_range_end = 120
	var room := wide-.4
	var need := ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,96).x*label.pixel_size
	if need>room:
		label.pixel_size *= room/need
	body.add_child(label)
	if not caption.is_empty():
		# Lettering is on the same existing weathered metal signboard,
		# inside its original dimensions. No extra solid or new model.
		var sub := Label3D.new()
		sub.name = "ServiceLettering" if direction.is_empty() else "RouteLettering"
		sub.font_size = 96
		sub.outline_size = 0
		sub.modulate = Color("edcc8e") if direction.is_empty() else Color("ebc477")
		sub.position = panel.position+Vector3(0,-.235,.062)
		sub.shaded = true
		sub.double_sided = false
		sub.visibility_range_end = 55
		body.add_child(sub)
		if not service.is_empty():
			body.set_meta("temple_service_board",{"title":text,"center":panel.position,"size":panel.mesh.size})
			service_signs[text] = {"label":sub,"room":room}
			set_service_lettering(text,service)
		else:
			sub.text = direction
			sub.pixel_size = .23/70.0
			var route_width := ThemeDB.fallback_font.get_string_size(direction,HORIZONTAL_ALIGNMENT_LEFT,-1,96).x*sub.pixel_size
			if route_width>room:
				sub.pixel_size *= room/route_width


func set_service_lettering(id: String, text: String) -> void:
	if not service_signs.has(id):
		return
	var row: Dictionary = service_signs[id]
	var caption: Label3D = row.label
	if not is_instance_valid(caption):
		return
	caption.text = text
	caption.pixel_size = .21/70.0
	var need := ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,96).x*caption.pixel_size
	if need>float(row.room):
		caption.pixel_size *= float(row.room)/need


func refresh_service_signs() -> void:
	var story = game.get("story")
	if is_instance_valid(story):
		set_service_lettering("WILDFLOWER DINER","BLACKLAND PROVISIONS" if story.has("abernathy_partner") else SERVICE_LINES["WILDFLOWER DINER"])


# A real aim hit on this lot is still required by Interact. Only the existing
# signboard front rectangle, not a whole building wall, offers this reading.
func service_sign_title(body) -> String:
	if not is_instance_valid(body) or not body is StaticBody3D or body.get_parent()!=self or not body.has_meta("temple_service_board"):
		return ""
	if game.car.driving or game.hp<=0 or game.modal or game.yard.selected>=0 or game.yard.defense.active:
		return ""
	var row: Dictionary = body.get_meta("temple_service_board")
	var title: String = row.title
	if not SERVICE_NOTICES.has(title):
		return ""
	var camera: Camera3D = game.player.camera
	var eye: Vector3 = body.to_local(camera.global_position)
	var delta: Vector3 = body.to_local(camera.global_position-camera.global_basis.z*3.5)-eye
	var center: Vector3 = row.center
	var size: Vector3 = row.size
	var plane := center.z+size.z*.5
	if eye.z<=plane or delta.z>=-.0001:
		return ""
	var fraction := (plane-eye.z)/delta.z
	if fraction<0.0 or fraction>1.0:
		return ""
	var point := eye+delta*fraction
	if absf(point.x-center.x)>size.x*.5 or absf(point.y-center.y)>size.y*.5:
		return ""
	return title


func read_service_notice(body) -> bool:
	if game.aim(3.5)!=body:
		return false
	var title := service_sign_title(body)
	if title.is_empty():
		return false
	var notice: String = SERVICE_NOTICES[title]
	if title=="WILDFLOWER DINER" and game.story.has("abernathy_partner"):
		notice += " Blackland provisions are available here."
	game.modal = title+"\n"+notice
	return true


# Containers sit on dirt outside the raised road ribbon. Fit both collision
# and mesh to the same ground plane. Upper tiers share the base orientation.
func container_base(row: Array) -> Transform3D:
	var p := Vector3(row[1],0,row[2])
	var spin := Basis(Vector3.UP,deg_to_rad(row[3]))
	var along := spin.x*3.03
	var across := spin.z*1.22
	var slope := Vector3.ZERO
	var height := 0.
	for tip: Vector3 in [along,-along,across,-across]:
		var point: Vector3 = p+streets.origin+tip
		var h: float = streets.relief.grade(point.x,point.z)
		height += h*.25
		slope += tip*(.5*h/tip.length_squared())
	var up := (Vector3.UP-slope).normalized()
	p.y = height-.029
	return Transform3D(Basis(Quaternion(Vector3.UP,up))*spin,p+up*(row[4]*2.58))


func freight() -> void:
	for row in plan.freight:
		var body := StaticBody3D.new()
		body.transform = container_base(row)
		add_child(body)
		var can := Visuals.mount(body,{"mesh_path":YardSet.FREIGHT % row[0]})
		var hit := CollisionShape3D.new()
		hit.shape = BoxShape3D.new()
		hit.shape.size = Vector3(6.06,2.58,2.44)
		hit.position.y = 1.29
		body.add_child(hit)
		if not can:
			var block := MeshInstance3D.new()
			block.mesh = BoxMesh.new()
			block.mesh.size = hit.shape.size
			block.position = hit.position
			block.material_override = PlotBuild.paint("steel",{})
			body.add_child(block)


# Rough planks across the ground-floor openings nobody is coming back to.
func boards() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 254
	var spots := []
	for pair in plan.boarded:
		var row: Dictionary = plan.lots[pair[0]]
		var bay: float = (pair[1]+.5-plan.designs[row.design].bays*.5)*plan.bay
		for k in 4:
			var tilt := Basis(Vector3.BACK,rng.randf_range(-.16,.16))
			spots.append(get_node(row.id).transform*Transform3D(tilt.scaled_local(Vector3(rng.randf_range(2.0,2.7),.2,.035)),Vector3(bay+rng.randf_range(-.15,.15),.75+k*.52+rng.randf_range(-.08,.08),.13+k%2*.04)))
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = BoxMesh.new()
	crowd.instance_count = spots.size()
	for i in spots.size():
		crowd.set_instance_transform(i,spots[i])
	var view := MultiMeshInstance3D.new()
	view.name = "Boards"
	view.multimesh = crowd
	view.material_override = PlotBuild.paint("wood",{})
	view.layers |= Visuals.BOUNCED
	view.visibility_range_end = 130
	add_child(view)


func props(id: String, rows: Array) -> void:
	var found := pieces(id)
	var mesh: Mesh = found.values()[0] if not found.is_empty() else null
	# Optional street furniture without a usable mesh must not block the lane.
	# This applies whether or not the industrial sites are installed.
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var solid: Vector3 = SOLID[id]
	var body := StaticBody3D.new()
	body.name = id.to_pascal_case()
	add_child(body)
	var crowd: MultiMesh
	if mesh:
		crowd = MultiMesh.new()
		crowd.transform_format = MultiMesh.TRANSFORM_3D
		crowd.mesh = mesh
		crowd.instance_count = rows.size()
	var shape := BoxShape3D.new()
	shape.size = Vector3(solid.x*2,solid.y,solid.z*2)
	for i in rows.size():
		var row: Array = rows[i]
		var at := Transform3D(Basis(Vector3.UP,deg_to_rad(row[2])),Vector3(row[0],streets.height(row[0],row[1])+lift(row),row[1]))
		if crowd:
			crowd.set_instance_transform(i,at)
		var hit := CollisionShape3D.new()
		hit.shape = shape
		hit.transform = at.translated_local(Vector3.UP*solid.y*.5)
		body.add_child(hit)
	if crowd:
		var view := MultiMeshInstance3D.new()
		view.multimesh = crowd
		view.layers |= Visuals.BOUNCED
		body.add_child(view)


# Nothing wild takes root on a street, a pavement or a building's ground.
func covers(at: Vector3, margin: float) -> bool:
	var flat := Vector2(at.x,at.z)
	if not Rect2(90,-10,140,150).has_point(flat):
		return false
	for street in plan.streets:
		if streets.band(street,street.half+street.walk+margin).has_point(flat):
			return true
	for row in plan.lots:
		var design: Dictionary = plan.designs[row.design]
		var local := get_node(row.id).transform.affine_inverse()*Vector3(at.x,0,at.z) as Vector3
		if absf(local.x)<design.bays*plan.bay*.5+margin and local.z<margin and local.z>-design.deep*plan.bay-margin:
			return true
	return false


# Pavement stands a kerb above the carriageway.
func lift(row: Array) -> float:
	for street in plan.streets:
		var flat := Vector2(row[0],row[1])
		if streets.band(street,street.half).has_point(flat):
			return 0
	return TownStreets.KERB if on_walk(row) else -.03


func on_walk(row: Array) -> bool:
	for street in plan.streets:
		if streets.band(street,street.half+street.walk).has_point(Vector2(row[0],row[1])):
			return true
	return false
