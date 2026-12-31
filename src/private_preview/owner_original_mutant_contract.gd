extends RefCounted
# Explicit owner-source review trust anchor: an independently supplied exact
# manifest digest, not embedded private resource identities. Never auto-discover.
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const SOURCE_SHA := "1f3986606d243648b76fc0c598a5b3bb87d93fd55f7ac4bc3a64e8814403c1fe"
const SOURCE_BYTES := 14929896
const FORMAT := "lonestar-original-mutant-external-review-v2"
const ACTIONS := ["idle","run","attack","attack2","stagger","die"]
const PROOFS := ["idle_generated","run_contact","real_actor_motion","attack_generated","attack2_generated","stagger_generated","die_generated"]
const MAX_MANIFEST := 131072
const MAX_MEMBER := 33554432

static func digest_ok(pin:Variant)->bool:
	return pin is String and pin.length()==64 and pin==pin.to_lower() and pin.is_valid_hex_number(false)

static func size_ok(value:Variant,limit:int)->bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value)) and value==floorf(float(value)) and value>0 and value<=limit

static func exact_keys(value:Variant,keys:Array)->bool:
	if not value is Dictionary or value.size()!=keys.size():return false
	for key in keys:
		if not value.has(key):return false
	return true

static func member(row:Variant,extension:String)->bool:
	if not row is Dictionary or not row.get("path") is String or not digest_ok(row.get("sha256")) or not size_ok(row.get("bytes"),MAX_MEMBER):return false
	var path:String=row.path
	if not Paths.external(path) or path.get_extension().to_lower()!=extension:return false
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()!=int(row.bytes):return false
	f.close()
	return FileAccess.get_sha256(path)==row.sha256

static func read_json(row:Variant)->Variant:
	if not member(row,"json"):return null
	var bytes:=FileAccess.get_file_as_bytes(row.path)
	var ctx:=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256);ctx.update(bytes)
	if bytes.size()!=int(row.bytes) or ctx.finish().hex_encode()!=row.sha256:return null
	return JSON.parse_string(bytes.get_string_from_utf8())

static func verify(path:String,pin:String,model_path:String,model_pin:String)->Dictionary:
	if not Paths.external(path) or path.get_extension().to_lower()!="json" or not digest_ok(pin):return {}
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or not size_ok(f.get_length(),MAX_MANIFEST):return {}
	var row:Dictionary={"path":path,"sha256":pin,"bytes":f.get_length()}
	f.close()
	var doc:Variant=read_json(row)
	if not exact_keys(doc,["format","source","role","display_scale","gait_stride_mps","campaign_activation","combat_actions_approved","prop_actions_loaded","clips","proofs"]):return {}
	if doc.format!=FORMAT or doc.role!="gandy" or doc.campaign_activation!=false or doc.combat_actions_approved!=false or doc.prop_actions_loaded!=false:return {}
	if not exact_keys(doc.source,["path","sha256","bytes"]) or doc.source.path!=model_path or doc.source.sha256!=SOURCE_SHA or model_pin!=SOURCE_SHA or doc.source.bytes!=SOURCE_BYTES or not member(doc.source,"glb"):return {}
	if not typeof(doc.display_scale) in [TYPE_INT,TYPE_FLOAT] or not typeof(doc.gait_stride_mps) in [TYPE_INT,TYPE_FLOAT]:return {}
	var scale:float=doc.display_scale
	var gait:float=doc.gait_stride_mps
	if not is_finite(scale) or not is_finite(gait) or scale<=0. or scale>1. or gait<=0. or gait>10.:return {}
	if not exact_keys(doc.clips,ACTIONS) or not exact_keys(doc.proofs,PROOFS):return {}
	var seen:Dictionary={path.to_lower():true,model_path.to_lower():true}
	for action in ACTIONS:
		var clip:Variant=doc.clips[action]
		if not exact_keys(clip,["path","sha256","bytes"]) or not member(clip,"res") or seen.has(clip.path.to_lower()):return {}
		seen[clip.path.to_lower()]=true
	var reports:Dictionary={}
	for key in PROOFS:
		var proof:Variant=doc.proofs[key]
		if not exact_keys(proof,["path","sha256","bytes","passed"]) or proof.passed!=true or not member(proof,"json") or seen.has(proof.path.to_lower()):return {}
		seen[proof.path.to_lower()]=true
		var data:Variant=read_json(proof)
		if not data is Dictionary:return {}
		reports[key]=data
	# All proof links derive from the owner-pinned manifest, not other files.
	# The exact idle/run/finite semantics from the historical witness remain held
	# out of production; all six clips must also pass native rig/track validation.
	var idle:Dictionary=reports.idle_generated
	if idle.get("source_sha")!=SOURCE_SHA or idle.get("animation_sha")!=doc.clips.idle.sha256 or idle.get("game_clip")!="idle" or idle.get("source_original_motion_preserved")!=true or idle.get("display_scale")!=scale:return {}
	var run:Dictionary=reports.run_contact
	if run.get("source_sha")!=SOURCE_SHA or run.get("animation_sha")!=doc.clips.run.sha256 or run.get("game_clip")!="run" or run.get("source_original_motion_preserved")!=true or run.get("display_scale")!=scale or run.get("actual_source_stride_mps")!=gait or run.get("actual_local_full_same_vertex_contact_verified")!=true or run.get("strict_runtime_foot_contact_verified")!=false:return {}
	var motion:Dictionary=reports.real_actor_motion
	if motion.get("original_source_sha256")!=SOURCE_SHA or motion.get("actual_runtime_run_contact_pass")!=true or motion.get("actual_mixer_physics_mode")!=true or motion.get("actual_combat_actions_loaded")!=false or motion.get("actual_campaign_release")!=false or motion.get("actual_actor_collider_initial_unchanged")!=true:return {}
	for action:String in ["attack","attack2","stagger","die"]:
		var report:Dictionary=reports[action+"_generated"]
		if report.get("source_sha")!=SOURCE_SHA or report.get("animation_sha")!=doc.clips[action].sha256 or report.get("game_clip")!=action or report.get("source_original_motion_preserved")!=true or report.get("display_scale")!=scale or report.get("finite_nonloop")!=true or report.get("event_timing_verified")!=false:return {}
	return doc
