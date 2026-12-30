class_name PlotGround
extends RefCounted

# The ground a plot stands on: worked dirt and gravel that feathers into the yard, pegs and string once it is cleared,
# a number board, and before clearing whatever was dumped there.
const BARE := {"main":"#3a2c1e","trim":"#e0a13c"}
static var plans := {}


static func lay(body: StaticBody3D, plot: Dictionary, site: Dictionary, index: int, camp := false) -> void:
	if plot.get("yard_layout")=="canonical_legacy":
		preload("res://gameplay/plot_ground_legacy.gd").lay(body,plot,site,index,camp)
		return
	var size := PlotBuild.size_of(plot)
	var state: String = "wall" if plot.size=="wall" else "built" if site.building else "pegged" if site.clear else "rough"
	var key := "%d_%s_%s" % [index,state,camp]
	if not plans.has(key):
		plans[key] = dress(plot,size,index,state,camp)
	for spot in plans[key].meshes:
		var view := MeshInstance3D.new()
		view.mesh = plans[key].meshes[spot]
		view.layers |= Visuals.BOUNCED
		body.add_child(view)
	for row in plans[key].solids:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = row[1]
		shape.transform = row[0]
		body.add_child(shape)
	if plot.size=="wall":
		if not site.building:
			PlotWall.found(body,plot)
		return
	bed(body,size,index,state)
	if state=="rough" and plot.size=="large" and not camp:
		var can := Visuals.mount(body,{"mesh_path":YardSet.FREIGHT % ("container_"+["oxide","teal","ochre","bone"][index%4])})
		if can:
			can.position = Vector3(.4,-.5,-.9)
			can.rotation = Vector3(.16,.35-.2*(index%4),-.12)


static func dress(plot: Dictionary, size: Vector3, index: int, state: String, camp := false) -> Dictionary:
	var k := BuildWorks.new(BARE,"ground%d" % index,1)
	# The board stands at the front left, on the walk side.
	var spot := Vector3(-2.6,0,1.5) if state=="wall" else Vector3(-size.x*.5+.95,0,size.z*.5-.12)
	k.push(spot.x,0,spot.z,0,-3)
	for x: float in [-.34,.34]:
		k.box("tie",x,-.1,-.03,.08,1.65,.07)
	k.box("main",0,.98,.03,.92,.56,.035)
	for y: float in [.98,1.51]:
		k.box("trim",0,y,.035,.92,.03,.04)
	k.words("trim",{"wall":"WALL","power":"POWER"}.get(plot.size,"PLOT %d" % PlotDesk.number(index)),0,1.27,.05,.25)
	k.solid(0,0,0,.95,1.6,.16)
	k.pop()
	if state=="pegged":
		pegs(k,size)
	elif state=="rough" and not camp:
		dumped(k,size)
	if state!="wall":
		# Stones the blade pushed to the edge, and some it missed.
		for i in 90:
			var side := i%4
			var along := k.roll(-.5,.5)
			var x := along*size.x if side<2 else (side*2-5)*(size.x*.5-k.roll(-.05,.45))
			var z := along*size.z if side>1 else (side*2-1)*(size.z*.5-k.roll(-.05,.45))
			if side==1 and absf(x)<1.6:
				continue
			var r := k.roll(.03,.1)*(1.6 if i%11==0 else 1.0)
			k.ball("slab" if i%3 else "stone",Vector3(x,r*.25,z),Vector3(r*2.2,r*1.3,r*1.8),.16,3,6)
	return {"meshes":k.meshes("",BARE),"solids":k.solids}


# Laths driven at the corners, with a mason's line and a rag tied where people would trip.
static func pegs(k: BuildWorks, size: Vector3) -> void:
	var x := size.x*.5-.4
	var z := size.z*.5-.5
	var tops := []
	for spot in [Vector2(-x,z),Vector2(-x,0),Vector2(-x,-z),Vector2(0,-z),Vector2(x,-z),Vector2(x,0),Vector2(x,z)]:
		var lean := Vector3(k.roll(-.05,.05),k.roll(.5,.62),k.roll(-.05,.05))
		var foot := Vector3(spot.x,-.05,spot.y)
		k.beam("pale",foot,foot+lean,.05,.03)
		k.beam("trim",foot+lean*.78,foot+lean*1.01,.055,.035)
		tops.append(foot+lean*.86)
	for i in tops.size()-1:
		k.wire(tops[i],tops[i+1],.05,.006,"bone")
		var tie: Vector3 = tops[i].lerp(tops[i+1],.5)+Vector3.DOWN*.05
		k.leaf("trim_cloth",[tie,tie+Vector3(.03,-.2,.05),tie+Vector3(.09,-.17,.02)])
	# A stack of footing blocks and two planks, ready for whoever decides.
	for i in 7:
		k.box("slab",size.x*.5-1.25+(i%3)*.42,(i/3)*.2,-size.z*.5+1.2,.4,.19,.2,k.roll(-4,4))
	for i in 2:
		k.box("grey",size.x*.5-2.6+i*.3,.02,-size.z*.5+1.9,.22,.045,2.4,k.roll(-7,7))


# Rail timber, broken slab, bent sheet and a tyre or two, lying where they fell.
static func dumped(k: BuildWorks, size: Vector3) -> void:
	var w := size.x
	var d := size.z
	k.heap(-w*.27,-d*.16,w*.32,.75,d*.38,34,["slab","brick","tie","oldzinc"],"soil")
	k.heap(w*.3,d*.12,w*.24,.5,d*.3,24,["rust","tie","oldzinc","wood"],"soil")
	k.heap(w*.18,-d*.33,w*.3,.55,d*.22,20,["slab","rust","grey"],"soil")
	for i in 9:
		k.push(k.roll(-.4,.4)*w,k.roll(.05,.12),k.roll(-.38,.3)*d,k.roll(0,360),k.roll(-6,6),k.roll(-5,5))
		if i%3==0:
			k.box("tie",0,-.05,0,2.2,.18,.24)
		elif i%3==1:
			k.sheet("oldzinc",Vector3(-.4,.02,.8),Vector3(.86,0,0),Vector3(0,.12,-1.7))
		else:
			k.box("slab",0,-.08,0,k.roll(.5,1.0),.16,k.roll(.4,.8))
		k.pop()
	k.tyre(-w*.1,.0,d*.3,.42)
	k.tyre(-w*.1+.3,.12,d*.3+.2,.42,true)
	for i in 8:
		k.plant(k.roll(-.45,.45)*w,0,k.roll(-.45,.42)*d,k.roll(.25,.5),"straw",7)


# Lies on the yard with no edge to it. Raised a hand's breadth at most, so nothing has to step up.
static func bed(body: StaticBody3D, size: Vector3, index: int, state: String) -> void:
	var soil := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(size.x+.7,size.z+.7)
	sheet.subdivide_width = 23
	sheet.subdivide_depth = 19
	soil.mesh = sheet
	soil.position.y = .012
	soil.material_override = worked(size,index,state)
	soil.layers |= Visuals.BOUNCED
	soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(soil)
	if state=="rough":
		return
	# Flush with the yard; there so that looking at the plot finds it.
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = BoxShape3D.new()
	floor_shape.shape.size = Vector3(size.x,.3,size.z)
	floor_shape.position.y = -.135
	body.add_child(floor_shape)


static func worked(size: Vector3, index: int, state: String) -> ShaderMaterial:
	var key := "worked%d%s" % [index,state]
	if not PlotBuild.paints.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://gameplay/plot_soil.gdshader")
		mat.set_shader_parameter("soil_c",load("res://rendering/materials/soil_color.png"))
		mat.set_shader_parameter("soil_n",load("res://rendering/materials/soil_normal.png"))
		mat.set_shader_parameter("grit_c",load("res://rendering/materials/concrete_color.png"))
		mat.set_shader_parameter("half_size",Vector2(size.x,size.z)*.5+Vector2.ONE*.35)
		mat.set_shader_parameter("own",float(index)*3.7)
		mat.set_shader_parameter("worn",{"rough":0.0,"pegged":.7}.get(state,1.0))
		PlotBuild.paints[key] = mat
	return PlotBuild.paints[key]


# The bed under the old sidings.
static func gravel() -> StandardMaterial3D:
	if not PlotBuild.paints.has("gravel"):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://rendering/materials/soil_color.png")
		mat.albedo_color = Color("d9c3a4")
		mat.normal_enabled = true
		mat.normal_texture = load("res://rendering/materials/soil_normal.png")
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE*.34
		mat.roughness = .96
		PlotBuild.paints.gravel = mat
	return PlotBuild.paints.gravel
