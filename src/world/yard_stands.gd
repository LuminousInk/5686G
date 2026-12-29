class_name YardStands
extends RefCounted

# Real walls for the three plain blocks near the Boneyard: the vehicle bay, the radio mast and its screens.
# Only what is seen changes; the blocks' own collision stays.


static func dress(sector: String, body: Node3D) -> void:
	var visual := body.get_node_or_null("VisualRoot") as Node3D
	if sector!="boneyard" or not visual or not body.get_meta("placeholder_pending",false):
		return
	var made: Array = []
	match String(body.get_meta("asset_tag","")):
		"landmark.vehicle_bay": made = bay()
		"prop.radar": made = mast()
		"prop.welded_gate": made = screen()
		"prop.reactor_core": made = cell()
	if made.is_empty():
		return
	# What it is comes up under the sights; nothing in the yard floats its own name.
	for sign in body.find_children("*","Label3D",true,false):
		sign.hide()
	for old in visual.find_children("*","GeometryInstance3D",true,false):
		old.hide()
	for part in made:
		var view := MeshInstance3D.new()
		view.mesh = part[0]
		view.transform = part[1]
		view.material_override = part[2]
		view.layers |= Visuals.BOUNCED
		visual.add_child(view)


# Two of Temple's freight sheds back to back, filling 30 by 9 by 24 metres.
static func bay() -> Array:
	var stock := YardWilds.parts("res://archive/temple/temple.gltf","compress")
	if stock.is_empty():
		return []
	var rows := []
	for turn in [0.0,PI]:
		var spot := Transform3D(Basis(Vector3.UP,turn),Vector3.ZERO)*Transform3D(Basis.from_scale(Vector3(1.22,1.22,.78)),Vector3(0,0,11.9))
		rows.append([stock[0][0],spot,null])
	return rows


# Seventeen metres of angle iron with a drum on top.
static func mast() -> Array:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("6d4a36")
	steel.roughness = .85
	var rows := []
	var corner := func(k: int, y: float) -> Vector3:
		var wide := lerpf(1.45,.42,y/17.0)
		return Vector3([-1,1,1,-1][k%4]*wide,y,[-1,-1,1,1][k%4]*wide)
	for k in 4:
		for n in 6:
			var low := n*17.0/6
			var high := (n+1)*17.0/6
			for pair in [[corner.call(k,low),corner.call(k,high),.09],[corner.call(k,low),corner.call(k+1,high),.05],[corner.call(k+1,low),corner.call(k,high),.05],[corner.call(k,high),corner.call(k+1,high),.06]]:
				rows.append(bar(pair[0],pair[1],pair[2],steel))
	var drum := CylinderMesh.new()
	drum.top_radius = 1.25
	drum.bottom_radius = 1.05
	drum.height = .5
	rows.append([drum,Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,15.4,.9)),steel])
	return rows


static func bar(a: Vector3, b: Vector3, wide: float, steel: Material) -> Array:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(wide,wide,a.distance_to(b))
	return [mesh,Transform3D(Basis.looking_at(b-a,Vector3.UP if absf((b-a).normalized().y)<.9 else Vector3.RIGHT),(a+b)*.5),steel]


# A fence of roofing sheets on edge, each a little out of line with the last.
static func screen() -> Array:
	var sheet: Array = YardWilds.sheet()[0]
	var rows := []
	for i in 11:
		for up in 2:
			var stand := Basis(Vector3.RIGHT,PI*.5)
			stand = Basis(Vector3.BACK,.03*sin(i*2.3+up))*Basis(Vector3.UP,.10*sin(i*4.1+up*2))*stand
			rows.append([sheet[0],Transform3D(stand,Vector3((i-5)*.92,.85+up*1.35+.06*sin(i*1.7),.05*(i%2)-.06*up)),sheet[2]])
	return rows


# The core out of No. 6 on its cradle: a lead flask with cooling fins, inside its own metre by metre and a half.
static func cell() -> Array:
	var paint := {"main":"#4f6a5c","trim":"#c08a35"}
	var kit := BuildWorks.new(paint,"reactor_core",1)
	kit.box("slab",0,0,0,1.2,.14,1.0)
	for x: float in [-.5,.5]:
		for z: float in [-.4,.4]:
			kit.box("iron",x,.14,z,.09,1.4,.09)
	for y: float in [.3,1.42]:
		for z: float in [-.4,.4]:
			kit.box("iron",0,y,z,1.08,.08,.08)
		for x: float in [-.5,.5]:
			kit.box("iron",x,y,0,.08,.08,.88)
	kit.rod("steel",0,.2,0,.34,1.16,-1.0,20)
	for n in 6:
		kit.rod("rust",0,.3+n*.16,0,.39,.05,-1.0,20)
	kit.rod("glow",0,1.36,0,.2,.05,-1.0,16)
	kit.rod("iron",0,1.41,0,.24,.12,.14,16)
	kit.pipe([Vector3(.3,.5,.2),Vector3(.44,.5,.34),Vector3(.44,1.5,.34)],.04,"rust")
	var made := kit.meshes("yard",paint)
	return made.values().map(func(mesh): return [mesh,Transform3D.IDENTITY,null])
