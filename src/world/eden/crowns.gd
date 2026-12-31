extends RefCounted

# Group by source and projected size. A nearby tree should never cause a
# distant grove to draw every leaf at full detail.
const Stand = preload("res://world/eden/stand.gd")
const Sight = preload("res://world/eden/sight.gd")
var patches: Array[MultiMeshInstance3D] = []
var sight := Sight.new()
var task := -1
var elapsed := 0
var cost := 0
var displayed := 0
var triangles := 0
var counts := PackedInt32Array()
var hidden := {}


func setup(parent: Node3D, grove: Stand, sources: Array[ArrayMesh]) -> void:
	for source in sources:
		var models: Array = [source]
		models.append_array(source.get_meta("levels"))
		var sizes: PackedInt32Array = source.get_meta("faces").duplicate()
		var distant := QuadMesh.new()
		distant.size = Vector2.ONE*float(source.get_meta("extent"))
		distant.center_offset = Vector3.UP*.5
		var canopy := ShaderMaterial.new()
		canopy.shader = preload("res://world/eden/canopy.gdshader")
		canopy.set_shader_parameter("foliage",source.get_meta("views"))
		canopy.set_shader_parameter("direction",source.get_meta("normals"))
		distant.material = canopy
		models.append_array([distant,distant])
		sizes.append_array(PackedInt32Array([2,2]))
		for i in Sight.LEVELS:
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = models[i]
			var part := MultiMeshInstance3D.new()
			part.name = String(source.get_meta("source")).get_basename()+"_lod"+str(i)
			part.set_meta("canopy_file",source.get_meta("source"))
			part.set_meta("mesh_path",source.resource_path)
			part.multimesh = batch
			part.layers |= Visuals.BOUNCED
			if i==1:
				var near := ShaderMaterial.new()
				near.shader = preload("res://world/eden/boughs.gdshader")
				var pbr := source.surface_get_material(0) as StandardMaterial3D
				near.set_shader_parameter("pigment",pbr.albedo_texture)
				part.material_override = near
			if i>=3:
				part.extra_cull_margin = 14.
			if i>=4:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.visible = false
			parent.add_child(part)
			patches.append(part)
			counts.append(sizes[i])
	sight.setup(grove,counts,hidden)


func schedule(eye: Vector3) -> void:
	task = WorkerThreadPool.add_task(sight.collect.bind(eye))


func publish() -> bool:
	if task==-1:
		return true
	if not WorkerThreadPool.is_task_completed(task):
		return false
	finish()
	upload()
	return true


func finish() -> void:
	if task!=-1:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


# Immediate first visibility for a load, teleport or native probe.
func update(eye: Vector3) -> void:
	# The next dirty list is relative to the interrupted result.
	if task!=-1:
		finish()
		upload()
	sight.collect(eye)
	upload()


func upload() -> void:
	var start := Time.get_ticks_usec()
	displayed = sight.displayed
	triangles = sight.triangles
	elapsed = sight.elapsed
	for index: int in sight.dirty:
		var part := patches[index]
		# Instance i belongs to stand.ids[canopy_indices[i]]. Keep the last
		# published order while the worker prepares a different eye position.
		part.set_meta("canopy_indices",sight.members[index])
		var count := sight.members[index].size()
		part.visible = count>0
		if count==0:
			continue
		var batch := part.multimesh
		var data := sight.uploads[index]
		var capacity := data.size()/Sight.STRIDE
		if batch.instance_count!=capacity:
			batch.instance_count = capacity
		batch.buffer = data
		batch.visible_instance_count = count
	cost = Time.get_ticks_usec()-start
