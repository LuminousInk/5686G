extends RefCounted
# Private explicit visual-only adaptation. No source GLB/resource writes.
const SOURCE_SHA="c0f52965a2de5918aff2acccea8edabf3a099864c63a899f72d073d396e772bc"
const PROOF_SHA="24ea43bcdba779989dce2c449363fbe2677e9a400f5fc5cc9622d03a5ce9f940"
const CLIPS=["stand0","walk0","shoot_melee","death2","dead2"]
static func install(source_model: Node3D, animator: AnimationPlayer, proof_path: String) -> bool:
	if source_model==null or animator==null or animator.get_node_or_null(animator.root_node)!=source_model:
		return false
	if source_model.position!=Vector3.ZERO or source_model.rotation!=Vector3.ZERO or source_model.scale!=Vector3.ONE:
		return false
	if FileAccess.get_sha256(proof_path)!=PROOF_SHA:
		return false
	var proof=JSON.parse_string(FileAccess.get_file_as_string(proof_path))
	if not proof is Dictionary or proof.get("source_glb_sha256")!=SOURCE_SHA or proof.get("source_keys",[]).size()!=31:
		return false
	var libs=animator.get_animation_library_list()
	if libs.size()!=1 or String(libs[0])!="":
		return false
	var original=animator.get_animation_library("")
	if original==null or original.get_animation_list().size()!=5:
		return false
	# Fresh AnimationLibrary and fresh copies; never mutate shared imported resources.
	var private_lib=AnimationLibrary.new()
	for name in CLIPS:
		if not original.has_animation(name):
			return false
		var a=original.get_animation(name)
		if a.get_track_count()!=106:
			return false
		for i in a.get_track_count():
			if a.track_get_type(i)!=Animation.TYPE_BLEND_SHAPE:
				return false
		var copy=a.duplicate(true) as Animation
		if copy==null or copy.get_track_count()!=106 or copy.length!=a.length:
			return false
		if name in ["death2","dead2"]:
			var track=copy.add_track(Animation.TYPE_POSITION_3D)
			if track!=106:
				return false
			copy.track_set_path(track,NodePath("."))
			copy.track_set_interpolation_type(track,Animation.INTERPOLATION_LINEAR)
			if name=="death2":
				for i in 31:
					var row=proof.source_keys[i]
					var t=float(row.time_s)
					var y=float(row.offset_y_m)
					if int(row.frame)!=i+31 or int(row.relative_key)!=i or absf(t-float(i)/18.0)>.000001 or y<0.0 or y>.35 or t>copy.length+.000001:
						return false
					copy.position_track_insert_key(track,t,Vector3(0,y,0))
				if copy.track_get_key_count(track)!=31:
					return false
			else:
				var terminal=float(proof.terminal_dead2_offset_y_m)
				if terminal<0.0 or terminal>.35:
					return false
				copy.position_track_insert_key(track,0.0,Vector3(0,terminal,0))
				copy.position_track_insert_key(track,copy.length,Vector3(0,terminal,0))
		if private_lib.add_animation(name,copy)!=OK:
			return false
	# Only swap library after every source track and derived key has passed.
	animator.stop(true)
	animator.remove_animation_library("")
	if animator.add_animation_library("",private_lib)!=OK:
		animator.add_animation_library("",original)
		return false
	return true
