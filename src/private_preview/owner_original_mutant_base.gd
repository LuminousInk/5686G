extends RefCounted
# Owner-only exact selected original model; source checkout and disposable review only.
const Contract = preload("res://private_preview/owner_original_mutant_contract.gd")
const SOURCE_SHA := Contract.SOURCE_SHA
const FLAG := "LONESTAR_OWNER_ORIGINAL_MUTANT_BASE"
const MANIFEST := "LONESTAR_OWNER_ORIGINAL_MUTANT_MANIFEST"
const MANIFEST_SHA := "LONESTAR_OWNER_ORIGINAL_MUTANT_MANIFEST_SHA256"
# Exact existing public loader source pins, not external private media identities.
const SHA_CAST := "6428ba4c7c243185fd4745c5838e690e5f057102c35699f9d37d6ceb1f11dd63"
const SHA_PATHS := "2bce6f41ed588010e9b68b1f7eaf582f216a12fdd26324b1b5b6aa719ce78c1b"
const SHA_TAKES := "2f71d31a7624d9285f3c0a19b4a553c7d29d5d4761ae7447146fe3f90cd2e36f"
const LIBRARY := "owner_original_mutant"
const ACTIONS := Contract.ACTIONS
static var template:Node3D
static var source_actor
static var stride_mps:=0.0
static var display_scale:=0.0
static var manifest_pin:=""
static var manifest_path:=""
static var model_path:=""
static var problem:=""

static func requested()->bool:
	return OS.get_environment(FLAG)=="1"

static func reject(why:String)->bool:
	problem=why
	push_error("OWNER_ORIGINAL_MUTANT_HOLD: "+why)
	return false

static func cleanup()->void:
	if is_instance_valid(template):template.free()
	template=null
	source_actor=null
	stride_mps=0.0
	display_scale=0.0
	manifest_pin=""
	manifest_path=""
	model_path=""

static func valid_tracks(clip: Animation, player: AnimationPlayer, rig: Skeleton3D, action: String) -> bool:
	if not clip or clip.length<=0.0 or clip.get_track_count()!=201*3:
		return false
	var expected_loop := Animation.LOOP_LINEAR if action in ["idle","run"] else Animation.LOOP_NONE
	if clip.loop_mode != expected_loop:
		return false
	var animation_root := player.get_node_or_null(player.root_node)
	if not animation_root:
		return false
	var seen := {}
	for i in clip.get_track_count():
		var kind := clip.track_get_type(i)
		if not kind in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D,Animation.TYPE_SCALE_3D]:
			return false
		var path := clip.track_get_path(i)
		if path.get_subname_count()!=1 or animation_root.get_node_or_null(NodePath(path.get_concatenated_names()))!=rig:
			return false
		var bone := rig.find_bone(path.get_subname(0))
		var key := str(bone)+":"+str(kind)
		if bone<0 or seen.has(key) or clip.track_get_key_count(i)<1:
			return false
		seen[key]=true
	return seen.size()==201*3

static func prepare()->bool:
	if not requested():
		cleanup()
		return true
	if OS.get_environment("LONESTAR_OWNER_ORIGINAL_MUTANT_NONPROP_WITNESS_ONLY")!="1" or not OS.get_cmdline_user_args().has("--original-mutant-nonprop-witness"):
		cleanup()
		return reject("disposable non-prop witness only; production forbidden")
	if OS.has_feature("template") and not OS.has_feature("editor"):
		cleanup()
		return reject("source checkout only")
	var mpath:=OS.get_environment(MANIFEST)
	var want:=OS.get_environment(MANIFEST_SHA).strip_edges().to_lower()
	var source:=OS.get_environment("MUTANT_LAB_SOURCE")
	var spin:=OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower()
	if is_instance_valid(template):
		if manifest_pin==want and manifest_path==mpath and model_path==source and spin==SOURCE_SHA:return true
		cleanup()
		return reject("owner profile identity changed after mount")
	cleanup()
	var cast_path:="res://tests/mutant_lab/cast.gd"
	var paths_path:="res://tests/mutant_lab/private_paths.gd"
	var takes_path:="res://tests/mutant_lab/take_store.gd"
	if FileAccess.get_sha256(cast_path)!=SHA_CAST or FileAccess.get_sha256(paths_path)!=SHA_PATHS or FileAccess.get_sha256(takes_path)!=SHA_TAKES:return reject("exact public source loader unavailable")
	var data:=Contract.verify(mpath,want,source,spin)
	if data.is_empty():return reject("exact owner private manifest/member contract unavailable")
	var cast_script=load(cast_path)
	if not cast_script is GDScript:return reject("source loader could not compile")
	source_actor=cast_script.new()
	template=source_actor.load_actor()
	if not is_instance_valid(template):
		cleanup()
		return reject("source native import failed")
	if source_actor.skeleton.get_bone_count()!=201 or source_actor.binds!=102 or source_actor.meshes.size()!=3 or source_actor.vertices!=4032 or source_actor.triangles!=7042 or source_actor.texture_count!=9:
		cleanup()
		return reject("original rig/skin/mesh/material invariant")
	var player:AnimationPlayer=source_actor.animator
	var rig:Skeleton3D=source_actor.skeleton
	if not player.has_animation("Motion") or player.get_animation("Motion").get_track_count()!=404:
		cleanup()
		return reject("original source motion unavailable")
	var library:=AnimationLibrary.new()
	for action:String in ACTIONS:
		var row:Dictionary=data.clips[action]
		if not Contract.member(row,"res") or not ResourceLoader.get_dependencies(row.path).is_empty():
			cleanup()
			return reject("private clip unavailable or externally dependent")
		var incoming:=ResourceLoader.load(row.path,"AnimationLibrary",ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
		if not incoming or not Contract.member(row,"res") or incoming.get_animation_list().size()!=1 or not incoming.has_animation(action):
			cleanup()
			return reject("exact single private clip missing")
		var clip:=incoming.get_animation(action)
		if not valid_tracks(clip,player,rig,action) or library.add_animation(action,clip)!=OK:
			cleanup()
			return reject("action rig/track/loop invariant")
	if player.add_animation_library(LIBRARY,library)!=OK or player.get_animation_list().size()!=ACTIONS.size()+1:
		cleanup()
		return reject("exact original and six clip roster unavailable")
	template.rotation.y=0.0
	template.name="OwnerOriginalMutant"
	stride_mps=float(data.gait_stride_mps)
	display_scale=float(data.display_scale)
	manifest_pin=want
	manifest_path=mpath
	model_path=source
	print("OWNER_ORIGINAL_MUTANT_BASE_READY public source, six private review clips")
	return true

static func instance_model() -> Node3D:
	if not requested() or not prepare() or not is_instance_valid(template):
		return null
	var model := template.duplicate(0) as Node3D
	if not model:
		return null
	var rigs := model.find_children("*","Skeleton3D",true,false)
	var players := model.find_children("*","AnimationPlayer",true,false)
	var mesh_rows := model.find_children("*","MeshInstance3D",true,false)
	if rigs.size()!=1 or players.size()!=1 or mesh_rows.size()!=3:
		model.free()
		return null
	var rig: Skeleton3D = rigs[0]
	var player: AnimationPlayer = players[0]
	if rig==source_actor.skeleton or player==source_actor.animator or rig.get_bone_count()!=201:
		model.free()
		return null
	for i in 201:
		if rig.get_bone_name(i)!=source_actor.skeleton.get_bone_name(i) or rig.get_bone_parent(i)!=source_actor.skeleton.get_bone_parent(i) or rig.get_bone_rest(i)!=source_actor.skeleton.get_bone_rest(i):
			model.free()
			return null
	var skin_map := {}
	for i in 3:
		var mesh: MeshInstance3D = mesh_rows[i]
		var raw: MeshInstance3D = source_actor.meshes[i]
		if mesh.mesh!=raw.mesh or not raw.skin or mesh.get_node_or_null(mesh.skeleton)!=rig or mesh.transform!=raw.transform:
			model.free()
			return null
		if not skin_map.has(raw.skin):
			skin_map[raw.skin]=raw.skin.duplicate()
		mesh.skin=skin_map[raw.skin]
		if not mesh.skin or mesh.skin==raw.skin or mesh.skin.get_bind_count()!=102:
			model.free()
			return null
		for j in 102:
			if mesh.skin.get_bind_bone(j)!=raw.skin.get_bind_bone(j) or mesh.skin.get_bind_name(j)!=raw.skin.get_bind_name(j) or mesh.skin.get_bind_pose(j)!=raw.skin.get_bind_pose(j):
				model.free()
				return null
	for clip_name in ACTIONS:
		var key: String = LIBRARY+"/"+String(clip_name)
		if not player.has_animation(key) or player.get_animation(key)!=source_actor.animator.get_animation(key):
			model.free()
			return null
	if not player.has_animation("Motion") or player.get_animation("Motion")!=source_actor.animator.get_animation("Motion"):
		model.free()
		return null
	# The original owner visual follows the actual 60 Hz physical actor update.
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	return model
