extends SceneTree

# Cache the exact imported triangle sets, with no edits to the model. Keep
# resource creation in threaded sector prefetch, out of the placement loop.
const KIT := "res://archive/metroplex/"
const VISUAL_ONLY := ["papers","radio","mug","bedroll","debris","refuse","autoparts","hotelblade","travel"]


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
			var step := 3*1536 if faces.size()>3*16000 else faces.size()
			for i in range(0,faces.size(),step):
				var chunk := ConcavePolygonShape3D.new()
				chunk.set_faces(faces.slice(i,mini(i+step,faces.size())))
				chunk.backface_collision = true
				chunks.append(chunk)
			shape.set_meta("chunks",chunks)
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
