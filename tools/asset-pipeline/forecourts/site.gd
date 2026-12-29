extends Marker3D

# Each location has its own origin, visibility bounds and mesh batches.
# The two sector resources explicitly reference every required GLB so the
# corridor's threaded prefetch includes models, materials and imported LODs.
@export var neighbors: Array[PackedScene] = []
@export var models: Dictionary
var stream
var masonry := preload("res://world/civic.gd").new()
var support := StaticBody3D.new()
var meshes := {}
var hulls := {}
var placements := {}
var batches := {}
var done := false


func _ready() -> void:
	stream = get_parent().get_parent()
	support.name = "Structure"
	add_child(support)
	stream.instantiated.connect(on_landmark)
	# Publish one assembly at a time within the normal streaming budget.
	schedule()
	stream.steps.append(finish)
	# Separate siblings share the sector lifetime, independent of the primary
	# site transform and any replacement of the Wattz factory shell.
	for scene in neighbors:
		get_parent().add_child(scene.instantiate())


func schedule() -> void:
	pass


func on_landmark(_id: String, _part: Node3D) -> void:
	pass


func item(key: String, x: float, y: float, z: float, yaw := 0., solid := true) -> void:
	if not meshes.has(key):
		var model: Node3D = models[key].instantiate()
		var surface := model as MeshInstance3D
		if not surface:
			surface = model.find_children("*","MeshInstance3D",true,false)[0]
		meshes[key] = surface.mesh
		model.free()
	var mesh: Mesh = meshes[key]
	var pose := Transform3D(Basis(Vector3.UP,deg_to_rad(yaw)),Vector3(x,y,z))
	placements[key] = placements.get(key,0)+1
	if not batches.has(key):
		batches[key] = []
	batches[key].append(pose)
	if solid:
		if not hulls.has(key):
			# Static concave shapes keep openings and the shelter bench.
			var shape := mesh.create_trimesh_shape()
			shape.backface_collision = true
			hulls[key] = shape
		add_hit(hulls[key],pose,key)


func add_hit(shape: Shape3D, pose: Transform3D, role: String) -> void:
	var hit := CollisionShape3D.new()
	hit.name = role+"_"+str(support.get_child_count())
	hit.transform = pose
	hit.shape = shape
	support.add_child(hit)


func slab(p: Vector3, size: Vector3, color: String, solid := true,
		style := "stone", basis := Basis.IDENTITY) -> void:
	masonry.place(style,p,size,color,basis)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		add_hit(shape,Transform3D(basis,p),"frame")


func trim(p: Vector3, size: Vector3, color: String, style := "stone") -> void:
	slab(p,size,color,false,style)


func ramp(x: float, y: float, z: float, width: float, run: float, fall: float) -> void:
	var slope := Basis(Vector3.RIGHT,atan2(fall,run))
	var p := Vector3(x,y-fall*.5,z+run*.5)
	var length := Vector2(run,fall).length()
	slab(p-slope.y*.18,Vector3(width,.36,length),"a7987f",true,"stone",slope)
	for side in [-1.,1.]:
		var line: Vector3 = p+Vector3.RIGHT*(width*.5-.19)*side
		slab(line+slope.y*.009,Vector3(.12,.014,length),"e9ae40",false,"stone",slope)


func lettering(text: String, p: Vector3, height: float, color: String, yaw := 0.) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = height/72.
	label.position = p
	label.rotation_degrees.y = yaw
	label.modulate = Color(color)
	label.visibility_range_end = clampf(height*290,35,350)
	label.visibility_range_end_margin = 6
	add_child(label)


# Small clumps along neglected drainage edges, on the local relief.
func brush(sector: String, x: float, z: float, height: float) -> void:
	var p := to_local(stream.location(sector,[x,height*.39,z]))
	for j in 3:
		var turn := Basis(Vector3.UP,x+.99*j)
		masonry.place("sprig",p,Vector3(height*1.92,height,1),"b59a62",turn)


# Let the real roof, door frames and sun shadow map shape the scattering.
# Local volumes share the sector lifetime. Low and Mobile skip the pass.
func dust(p: Vector3, extent: Vector3, density: float) -> void:
	if RenderingServer.get_current_rendering_method()!="forward_plus":
		return
	var mist := FogMaterial.new()
	mist.albedo = Color("ffe1b5")
	mist.density = density
	mist.edge_fade = 1.65
	var volume := FogVolume.new()
	volume.name = "SuspendedDust"
	volume.size = extent
	volume.position = p
	volume.material = mist
	add_child(volume)


# Short-range task light. Only the crew benches still have power.
func fixture(p: Vector3, tint: String) -> void:
	trim(p,Vector3(1.53,.105,.28),"4e5650")
	trim(p-Vector3.UP*.067,Vector3(1.43,.045,.21),tint,"lamp")
	var bulb := OmniLight3D.new()
	bulb.position = p-Vector3.UP*.28
	bulb.light_color = Color(tint)
	bulb.light_energy = 3.8
	bulb.light_volumetric_fog_energy = .18
	bulb.omni_range = 4.7
	bulb.distance_fade_enabled = true
	bulb.distance_fade_begin = 20.
	bulb.distance_fade_length = 12.
	add_child(bulb)


func finish() -> void:
	for style: String in masonry.batches:
		# Explicit setters also populate the Compatibility renderer's packed
		# color format. Keep the city's source material and primitive library.
		var data: PackedFloat32Array = masonry.batches[style]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = masonry.template(style)
		batch.instance_count = data.size()/16
		for i in batch.instance_count:
			var k := 16*i
			var axes := Basis(Vector3(data[k],data[k+4],data[k+8]),
				Vector3(data[k+1],data[k+5],data[k+9]),Vector3(data[k+2],data[k+6],data[k+10]))
			batch.set_instance_transform(i,Transform3D(axes,Vector3(data[k+3],data[k+7],data[k+11])))
			batch.set_instance_color(i,Color(data[k+12],data[k+13],data[k+14]))
		var group := MultiMeshInstance3D.new()
		group.name = "Works_"+style
		group.multimesh = batch
		group.material_override = masonry.material(style)
		group.visibility_range_end = 480.
		add_child(group)
	for key: String in batches:
		var group := MultiMeshInstance3D.new()
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = meshes[key]
		batch.instance_count = batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,batches[key][i])
		group.name = key
		group.multimesh = batch
		group.visibility_range_end = clampf(batch.mesh.get_aabb().size.length()*37,44,430)
		group.visibility_range_end_margin = 6
		add_child(group)
	done = true
