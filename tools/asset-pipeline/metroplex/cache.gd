extends SceneTree

# Cache the exact imported triangle sets, with no edits to the model. Keep
# resource creation in threaded sector prefetch, out of the placement loop.
const KIT := "res://archive/metroplex/"
const VISUAL_ONLY := ["rotary","daily","daily_roll","beans","bank_lamp","bottled_water","papers","radio","mug","bedroll","debris","refuse","autoparts","hotelblade","travel"]


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var saved := {}
	if DirAccess.make_dir_absolute(KIT+"hulls")!=OK:
		quit(1)
		return
	for area in OS.get_cmdline_user_args():
		var resource := load(KIT+area+".tscn") as PackedScene
		if not resource:
			quit(1)
			return
		var site = resource.instantiate()
		if not site or not site.has_method("schedule"):
			if site:
				site.free()
			push_error("Missing district script for "+area)
			quit(1)
			return
		for role: String in site.models:
			if role in VISUAL_ONLY or saved.has(role):
				continue
			var root_node: Node3D = site.models[role].instantiate()
			var geom: MeshInstance3D = root_node.find_children("*","MeshInstance3D",true,false)[0]
			var shape := Resource.new()
			var faces := geom.mesh.get_faces()
			var chunks: Array[ConcavePolygonShape3D] = []
			# Keep continuous road treads and staircases in one shape. Divide
			# the largest static spans without changing any triangle.
			var divide := faces.size()>3*4700 and role not in ["deck","pier"]
			var step := 3*2048 if divide else faces.size()
			for i in range(0,faces.size(),step):
				var chunk := ConcavePolygonShape3D.new()
				chunk.set_faces(faces.slice(i,mini(i+step,faces.size())))
				chunk.backface_collision = true
				chunks.append(chunk)
			shape.set_meta("chunks",chunks)
			var sun := shadow_model(geom.mesh)
			if sun:
				shape.set_meta("sun",sun)
				print("CAST ",role," ",geom.mesh.get_surface_count()," -> ",sun.get_surface_count())
			root_node.free()
			if ResourceSaver.save(shape,KIT+"hulls/"+role+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
				quit(1)
				return
			saved[role] = true
		# No scene tree entry here. The support is still unattached.
		site.support.free()
		site.free()
	print("CACHED ",saved.size()," triangle meshes")
	quit(0 if saved.size()>0 else 1)


# Shadow-only companion. Batch the opaque faces into one surface while
# retaining the author alpha tests on perforated trusses, fences and signs.
# This never replaces the colour pass or the collision mesh.
func shadow_model(mesh: Mesh) -> ArrayMesh:
	if mesh.get_surface_count()<3:
		return null
	var opaque: Array[int] = []
	var masks: Array[int] = []
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as BaseMaterial3D
		if not mat or mat.cull_mode!=BaseMaterial3D.CULL_DISABLED:
			return null
		if mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
			opaque.append(i)
		elif mat.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
			masks.append(i)
		elif mat.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA:
			return null
	if opaque.size()<3:
		return null
	var shadow := StandardMaterial3D.new()
	shadow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var builder := ImporterMesh.new()
	var data := SurfaceTool.new()
	data.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in opaque:
		var surface := mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
		if ids.is_empty():
			for point in vertices:
				data.add_vertex(point)
		else:
			for j in ids:
				data.add_vertex(vertices[j])
	data.index()
	builder.add_surface(Mesh.PRIMITIVE_TRIANGLES,data.commit_to_arrays(),[],{},shadow)
	for i in masks:
		builder.add_surface(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(i),[],{},mesh.surface_get_material(i))
	builder.generate_lods(25.,60.,[])
	return builder.get_mesh()
