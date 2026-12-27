extends Node3D
const N := 8
const SRC := "res://module/module.gltf"
const HASH := "ecc55b4af74c11168176bce628f0c25ebb5fdf95932464a40e37b1754953f648"

func get_source() -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(SRC,state)!=OK:
		return null
	return doc.generate_scene(state) as Node3D

func _ready() -> void:
	if FileAccess.get_sha256(SRC)!=HASH:
		get_tree().quit(2)
		return
	var start := Time.get_ticks_usec()
	var reuse := "--reuse" in OS.get_cmdline_user_args()
	var roots: Array[Node3D] = []
	var reads := 0
	var packed: PackedScene
	if reuse:
		var sample := get_source()
		reads=1
		if sample == null:
			get_tree().quit(3)
			return
		packed=PackedScene.new()
		if packed.pack(sample)!=OK:
			sample.free()
			get_tree().quit(4)
			return
		sample.free()
	for i in N:
		var item: Node3D
		if reuse:
			item=packed.instantiate() as Node3D
		else:
			item=get_source()
			reads+=1
		if item == null:
			get_tree().quit(5)
			return
		add_child(item)
		item.position=Vector3(i*4,0,0)
		roots.append(item)
	var load_ms := float(Time.get_ticks_usec()-start)/1000.0
	var tris := 0
	var surfaces := 0
	var meshes := 0
	var mesh_ids := {}
	var material_ids := {}
	var texture_ids := {}
	for root in roots:
		for instance: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			if instance.mesh == null: continue
			meshes+=1
			mesh_ids[instance.mesh.get_instance_id()]=true
			for i in instance.mesh.get_surface_count():
				surfaces+=1
				var ar: Array=instance.mesh.surface_get_arrays(i)
				var idx: PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
				if idx.size()>0:tris+=idx.size()/3
				else:tris+=(ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()/3
				var mat := instance.get_active_material(i)
				if mat:
					material_ids[mat.get_instance_id()]=true
					if mat is BaseMaterial3D:
						for tex_slot in BaseMaterial3D.TEXTURE_MAX:
							var tex: Texture2D=mat.get_texture(tex_slot)
							if tex: texture_ids[tex.get_instance_id()]=true
	var ok := tris==2278*N and meshes==2*N and surfaces==3*N
	print(JSON.stringify({"mode":"reuse_PackedScene" if reuse else "separate_GLTFDocument","placements":N,"GLTFDocument_loads":reads,"load_and_place_ms":load_ms,"native_mesh_instances":meshes,"instantiated_triangles":tris,"surface_bindings":surfaces,"unique_mesh_resources":mesh_ids.size(),"unique_material_resources":material_ids.size(),"unique_texture_resources":texture_ids.size(),"static_memory_bytes":OS.get_static_memory_usage(),"source_sha256":HASH,"status":"PASS" if ok else "HOLD","scope":"headless CPU loading only; not FPS, draw calls, render parity or GPU memory."}))
	get_tree().quit(0 if ok else 1)
