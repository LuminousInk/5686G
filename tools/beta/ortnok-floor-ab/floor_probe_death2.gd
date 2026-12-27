extends SceneTree
# Actual native source morph + adaptation comparison; no gameplay or graphics proof.
const Adapt=preload("res://floor_adapt_death2.gd")
const SOURCE="res://Ortnok-Medium-Source-CombatSamples-Death2.glb"
const PROOF="res://floor-offset-proof-death2.json"
var original: Node3D
var adapted: Node3D
var ap0: AnimationPlayer
var ap1: AnimationPlayer
var rows: Array
var source_meshes={}
var adapted_meshes={}
var minimum0:=INF
var minimum1:=INF
var peak_offset_error:=0.0
var peak_weight_error:=0.0
var peak_local_error:=0.0
var peak_world_delta_error:=0.0
var sample_count:=0
func _initialize():
	call_deferred("run")
func fail(message: String):
	push_error("ORTNOK_FLOOR_HOLD "+message)
	quit(2)
func mesh_records(root_node: Node3D) -> Dictionary:
	var out:={}
	for mi in root_node.find_children("*","MeshInstance3D",true,false):
		var mesh=mi.mesh as ArrayMesh
		if mesh==null or mesh.get_surface_count()!=1 or mesh.get_blend_shape_count()!=53:
			return {}
		var ar=mesh.surface_get_arrays(0)
		var shapes=mesh.surface_get_blend_shape_arrays(0)
		out[String(mi.name)]={"node":mi,"mesh":mesh,"points":ar[Mesh.ARRAY_VERTEX],"shapes":shapes}
	return out
func track_parity() -> bool:
	for name in Adapt.CLIPS:
		var a=ap0.get_animation(name)
		var b=ap1.get_animation(name)
		if a==null or b==null or a==b or a.get_track_count()!=106 or a.length!=b.length or a.loop_mode!=b.loop_mode:
			return false
		if b.get_track_count()!=(107 if name in ["death2","dead2"] else 106):
			return false
		for i in 106:
			if a.track_get_type(i)!=b.track_get_type(i) or a.track_get_path(i)!=b.track_get_path(i) or a.track_get_interpolation_type(i)!=b.track_get_interpolation_type(i) or a.track_get_key_count(i)!=b.track_get_key_count(i):
				return false
			for k in a.track_get_key_count(i):
				if a.track_get_key_time(i,k)!=b.track_get_key_time(i,k) or a.track_get_key_value(i,k)!=b.track_get_key_value(i,k):
					return false
		if name in ["death2","dead2"]:
			if b.track_get_type(106)!=Animation.TYPE_POSITION_3D or b.track_get_path(106)!=NodePath(".") or b.track_get_interpolation_type(106)!=Animation.INTERPOLATION_LINEAR:
				return false
	return true
func compare_sample(clip: String,t: float,offset: float,expected_source_min: float=INF) -> bool:
	ap0.seek(t,true)
	ap1.seek(t,true)
	ap0.advance(0)
	ap1.advance(0)
	original.force_update_transform()
	adapted.force_update_transform()
	if original.position!=Vector3.ZERO or absf(adapted.position.x)>.000001 or absf(adapted.position.z)>.000001 or adapted.rotation!=Vector3.ZERO or adapted.scale!=Vector3.ONE:
		return false
	peak_offset_error=maxf(peak_offset_error,absf(adapted.position.y-offset))
	if absf(adapted.position.y-offset)>.000002:
		return false
	var min0=INF
	var min1=INF
	for key in source_meshes:
		var a=source_meshes[key]
		var b=adapted_meshes[key]
		var mi0: MeshInstance3D=a.node
		var mi1: MeshInstance3D=b.node
		mi0.force_update_transform()
		mi1.force_update_transform()
		if mi0.mesh!=mi1.mesh or a.points.size()!=b.points.size():
			return false
		var active=[]
		for k in 53:
			var w0=mi0.get_blend_shape_value(k)
			var w1=mi1.get_blend_shape_value(k)
			peak_weight_error=maxf(peak_weight_error,absf(w0-w1))
			if absf(w0-w1)>.000001:
				return false
			if absf(w0)>0.0000001 or absf(w1)>0.0000001:
				active.append([k,w0,w1])
		for i in a.points.size():
			var p0: Vector3=a.points[i]
			var p1: Vector3=b.points[i]
			for row in active:
				var k: int=row[0]
				# Native R002 actual verified ArrayMesh arrays are absolute positions, normalized morph mode.
				p0+=(a.shapes[k][Mesh.ARRAY_VERTEX][i]-a.points[i])*float(row[1])
				p1+=(b.shapes[k][Mesh.ARRAY_VERTEX][i]-b.points[i])*float(row[2])
			peak_local_error=maxf(peak_local_error,p0.distance_to(p1))
			if p0.distance_to(p1)>.000002:
				return false
			var g0=mi0.global_transform*p0
			var g1=mi1.global_transform*p1
			var err=(g1-g0-Vector3(0,offset,0)).length()
			peak_world_delta_error=maxf(peak_world_delta_error,err)
			if err>.000003:
				return false
			min0=minf(min0,g0.y)
			min1=minf(min1,g1.y)
	if is_finite(expected_source_min) and absf(min0-expected_source_min)>.000003:
		return false
	if min1<-.000003:
		return false
	minimum0=minf(minimum0,min0)
	minimum1=minf(minimum1,min1)
	sample_count+=1
	print("FLOOR_KEY ",JSON.stringify({"clip":clip,"time":t,"source_min_y":min0,"adapted_min_y":min1,"offset_y":adapted.position.y}))
	return true
func begin_clip(name: String):
	ap0.play(name)
	ap1.play(name)
	ap0.pause()
	ap1.pause()
func run():
	if FileAccess.get_sha256(SOURCE)!=Adapt.SOURCE_SHA or FileAccess.get_sha256(PROOF)!=Adapt.PROOF_SHA:
		fail("source/offset proof pin"); return
	var packed=load(SOURCE) as PackedScene
	if packed==null:
		fail("source import");return
	original=packed.instantiate() as Node3D
	adapted=packed.instantiate() as Node3D
	root.add_child(original)
	root.add_child(adapted)
	await process_frame
	var p0=original.find_children("*","AnimationPlayer",true,false)
	var p1=adapted.find_children("*","AnimationPlayer",true,false)
	if p0.size()!=1 or p1.size()!=1:
		fail("source players");return
	ap0=p0[0]
	ap1=p1[0]
	var original_library=ap0.get_animation_library("")
	if not Adapt.install(adapted,ap1,PROOF):
		fail("adapted visual track install");return
	if ap0.get_animation_library("")!=original_library or ap1.get_animation_library("")==original_library or not track_parity():
		fail("resource isolation / source track parity");return
	source_meshes=mesh_records(original)
	adapted_meshes=mesh_records(adapted)
	if source_meshes.size()!=2 or adapted_meshes.size()!=2 or source_meshes.body.points.size()!=807 or source_meshes.head.points.size()!=172:
		fail("source geometry inventory");return
	for key in source_meshes:
		if source_meshes[key].mesh.get_blend_shape_mode()!=Mesh.BLEND_SHAPE_MODE_NORMALIZED:
			fail("unexpected native morph mode");return
	rows=JSON.parse_string(FileAccess.get_file_as_string(PROOF)).source_keys
	begin_clip("death2")
	for i in 31:
		var row=rows[i]
		if not compare_sample("death2",float(row.time_s),float(row.offset_y_m),float(row.source_min_y_m)):
			fail("death source key %d"%i);return
		if i<30:
			var next=rows[i+1]
			var t=(float(row.time_s)+float(next.time_s))*.5
			var y=(float(row.offset_y_m)+float(next.offset_y_m))*.5
			if not compare_sample("death2",t,y):
				fail("death midpoint %d"%i);return
	begin_clip("dead2")
	var length=ap0.get_animation("dead2").length
	for t in [0.0,length*.5,length]:
		if not compare_sample("dead2",t,float(rows[30].offset_y_m),float(rows[30].source_min_y_m)):
			fail("terminal dead2 source key/hold");return
	if sample_count!=64 or minimum0>-.30 or minimum1<-.000003:
		fail("unexpected source crossing/coverage");return
	print("ORTNOK_FLOOR_NATIVE_PASS ",JSON.stringify({"samples":sample_count,"source_death_key_count":31,"source_death_midpoint_count":30,"terminal_samples":3,"all106_source_tracks_exact":true,"private_library_isolated":true,"source_original_min_y":minimum0,"adapted_native_min_y":minimum1,"max_offset_difference_m":peak_offset_error,"max_morph_weight_difference":peak_weight_error,"max_source_local_vertex_difference_m":peak_local_error,"max_world_translation_difference_m":peak_world_delta_error,"source_animation_duration_unchanged":true,"whole_art_verified":false,"ground_collision_verified":false}))
	quit(0)
