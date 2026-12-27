extends SceneTree
const V=preload("res://gameplay/visuals.gd")
const SCRIPT="res://gameplay/visuals.gd"
const ORIGINAL_SHA="3ac563b02df0a2ad433fba9b2e807a3de1e425b4272f28219cc6f471fa7912fd"
const PANEL="res://assets/orphan_probe_existing_panel.tscn"
const VALID="res://assets/characters/quaternius/Zombie_Basic.glb"
const EMPTY="res://assets/empty_optional.tscn"
const MISSING="res://assets/absent.glb"
var bad=0
func _initialize():
	call_deferred("run")
func need(ok:bool,why:String):
	if not ok:
		bad+=1
		push_error("HOLD "+why)
func orphan_set()->Dictionary:
	var d={}
	for id in Node.get_orphan_node_ids():d[id]=true
	return d
func delta(before:Dictionary,after:Dictionary)->Dictionary:
	var d={}
	for id in after:
		if not before.has(id):d[id]=true
	return d
func subtree(n:Node)->Dictionary:
	var ids={n.get_instance_id():true}
	for c in n.get_children():
		ids.merge(subtree(c))
	return ids
func valid_state(n:Node3D)->Dictionary:
	var meshes=n.find_children("*","MeshInstance3D",true,false)
	var players=n.find_children("*","AnimationPlayer",true,false)
	var rows={}
	for m in meshes:
		if m.mesh==null or m.mesh.get_surface_count()==0:
			continue
		var surface_arrays=[]
		var materials=[]
		for i in m.mesh.get_surface_count():
			surface_arrays.append(m.mesh.surface_get_arrays(i))
			var mat=m.get_active_material(i)
			materials.append([mat.get_class(),mat.resource_name] if mat!=null else [])
		rows[String(n.get_path_to(m))]={"all_arrays_sha256":var_to_bytes(surface_arrays).hex_encode().sha256_text(),"transform":m.transform,"material_roles":materials}
	return {"meshes":rows,"animation_players":players.size(),"clips":Array(players[0].get_animation_list()) if players.size()==1 else []}
func cleanup_panel_roots(captured:Dictionary)->Dictionary:
	var roots=[]
	var cleared={}
	# Only exact captured IDs, only expected fixture root, no foreign cleanup.
	for id in captured:
		var obj=instance_from_id(id)
		if obj is MarginContainer and obj.name==&"AdvancedOptionsPanel" and obj.get_parent()==null and not obj.is_inside_tree():
			var tree=subtree(obj)
			var safe=tree.size()==9
			for child_id in tree:
				if not captured.has(child_id):safe=false
			if safe:
				roots.append(obj)
				cleared.merge(tree)
	for r in roots:r.free()
	for id in cleared:
		need(not is_instance_id_valid(id),"captured orphan cleanup failed")
	return {"root_count":roots.size(),"node_count":cleared.size()}
func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0] not in ["A","B"] or args[1].length()!=64 or FileAccess.get_sha256(SCRIPT)!=args[1] or DisplayServer.get_name()!="headless" or not OS.is_debug_build():
		push_error("HOLD exact A/B source or debug backend")
		quit(2)
		return
	var mode=args[0]
	need((args[1]==ORIGINAL_SHA) if mode=="A" else (args[1]!=ORIGINAL_SHA),"variant pin")
	need(FileAccess.get_sha256(PANEL)=="832756e864747d25556a4396d994a2687ceaf6722e159f9b29fe01d17c851f62","exact owner existing nine-node UI")
	need(FileAccess.get_sha256(VALID)=="866a178edf09d7b0e3eb36ee8401f999839e241449184db7842ad2ec0e514739","exact valid CC0 source")
	need(FileAccess.get_sha256(EMPTY)=="c24c8f97712b9b5874a6d83c54bbeca7a2001c06f51681334d4b4ff323e5e5fd","exact original empty Node3D")
	var host=Node3D.new()
	root.add_child(host)
	# Debug orphan ID API sensitivity with exact source—not synthetic nodes.
	var before_cal=orphan_set()
	var packed=load(PANEL) as PackedScene
	if packed==null:
		push_error("HOLD existing panel PackedScene")
		quit(2)
		return
	var calibration=packed.instantiate()
	need(calibration is MarginContainer and subtree(calibration).size()==9,"source panel inventory")
	var cal_delta=delta(before_cal,orphan_set())
	need(cal_delta==subtree(calibration),"debug orphan ID sensitivity exact nine nodes")
	calibration.free()
	need(orphan_set()==before_cal,"calibration freed")
	if bad:quit(2);return
	var baseline=orphan_set()
	var perf_before=Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var returns_null=0
	for i in 8:
		var result=V.mount(host,{"mesh_path":PANEL})
		if result==null:returns_null+=1
	need(returns_null==8 and host.get_child_count()==0,"wrong-root source rejected, no parented nodes")
	var after=orphan_set()
	var captured=delta(baseline,after)
	var perf_after=Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var clean=cleanup_panel_roots(captured)
	need(captured.size()==(72 if mode=="A" else 0),"expected actual non-3D scene orphan count")
	need(clean.root_count==(8 if mode=="A" else 0) and clean.node_count==(72 if mode=="A" else 0),"captured expected orphan forest only")
	need(orphan_set()==baseline,"exact cleanup restored baseline")
	# Normal source controls, valid authored GLB and original empty Node3D.
	var valid=V.mount(host,{"mesh_path":VALID})
	if valid==null:
		push_error("HOLD actual valid model mount")
		quit(2)
		return
	var vm=valid_state(valid)
	need(vm.meshes.size()==2 and vm.animation_players==1 and host.get_child_count()==1,"existing legitimate model two meshes and animator")
	valid.free()
	need(orphan_set()==baseline and host.get_child_count()==0,"valid mount lifecycle")
	var required_fail=V.mount(host,{"mesh_path":VALID},["nonexistent_required_owner_probe"])
	need(required_fail==null and host.get_child_count()==0 and orphan_set()==baseline,"original required-child failure frees")
	var empty=V.mount(host,{"mesh_path":EMPTY})
	need(empty!=null and host.get_child_count()==1,"original empty Node3D still mountable; independent guard not changed")
	if empty!=null:empty.free()
	need(V.mount(host,{"mesh_path":MISSING})==null and host.get_child_count()==0 and orphan_set()==baseline,"missing path unchanged")
	need(FileAccess.get_sha256(SCRIPT)==args[1] and FileAccess.get_sha256(PANEL)=="832756e864747d25556a4396d994a2687ceaf6722e159f9b29fe01d17c851f62","source unchanged")
	host.free()
	print("VISUAL_MOUNT_ORPHAN ",JSON.stringify({"status":"PASS_VISUAL_MOUNT_ORPHAN_"+mode if bad==0 else "HOLD_VISUAL_MOUNT_ORPHAN_"+mode,"mode":mode,"source_sha256":args[1],"debug_orphan_ids_calibrated":cal_delta.size(),"wrong_root_mount_calls":8,"null_returns":returns_null,"new_orphan_node_ids":captured.keys(),"new_orphan_count":captured.size(),"cleaned_fixture_roots":clean.root_count,"cleaned_fixture_nodes":clean.node_count,"orphan_baseline_restored":orphan_set()==baseline,"performance_monitor_before":perf_before,"performance_monitor_after":perf_after,"valid_model_state_sha256":var_to_bytes(vm).hex_encode().sha256_text(),"valid_mesh_count":vm.meshes.size(),"valid_animator_count":vm.animation_players,"original_empty_node_guard_unchanged":true,"no_gameplay_or_device_claim":true,"failures":bad}))
	quit(0 if bad==0 else 2)
