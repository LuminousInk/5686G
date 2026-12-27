extends Node3D
# Explicit private optional original visual; no gameplay/physics effects.
const F=preload("res://actors/ortnok_source_visual_tag_follower.gd")
const GLB="res://assets/characters/ortnok-ranged/Ortnok-Ranged-OriginalHeldVisual.glb"
const TAG="res://assets/characters/ortnok-ranged/visual-tag-data.json"
const MOTIONS={
	"idle": &"stand1", "walk": &"walk1", "run": &"walk1", "aim": &"stand1",
	"shoot": &"shoot_rifle", "death": &"death2", "dead": &"dead2",
}
const LENGTHS={&"stand1":2.0,&"walk1":16.0/22.0,&"shoot_rifle":.4,&"death2":30.0/18.0,&"dead2":1.0/18.0}
var tag_data:Dictionary={}
var animator:AnimationPlayer
var prop:MeshInstance3D
var sync_count:=0
var sync_ok:=false
func configure(spec:Dictionary)->bool:
	if spec.get("archetype")!="raider" or get_meta("ortnok_ranged_contract",0)!=1 or FileAccess.get_sha256(GLB)!=F.GLB_SHA:
		return false
	tag_data=F.load_data(TAG)
	if tag_data.is_empty() or not find_children("*","CollisionObject3D",true,false).is_empty() or not find_children("*","CollisionShape3D",true,false).is_empty() or not find_children("*","Skeleton3D",true,false).is_empty():
		return false
	var source=get_node_or_null("SourceModel")
	var players=find_children("*","AnimationPlayer",true,false)
	var meshes=find_children("*","MeshInstance3D",true,false)
	if source==null or players.size()!=1 or meshes.size()!=3:
		return false
	animator=players[0]
	prop=source.get_node_or_null("OriginalHeldVisualTag") as MeshInstance3D
	if prop==null or prop.skin!=null or animator.get_animation_list().size()!=5:
		return false
	for mi in meshes:
		var m=mi.mesh as ArrayMesh
		if m==null or m.get_surface_count()!=1 or mi.skin!=null or mi.get_parent()!=source:
			return false
		var tri=m.surface_get_array_len(0)
		var expected=int(m.surface_get_array_index_len(0)/3)
		if mi==prop:
			if m.get_blend_shape_count()!=0 or tri!=248 or expected!=248:return false
		elif mi.name in [&"body",&"head"]:
			if m.get_blend_shape_count()!=53 or expected!=(1028 if mi.name==&"body" else 194):return false
		else:return false
	for clip in LENGTHS:
		if not animator.has_animation(clip):return false
		var a=animator.get_animation(clip)
		if absf(a.length-LENGTHS[clip])>.001 or a.get_track_count()!=106:return false
		for ti in a.get_track_count():
			var track_path=String(a.track_get_path(ti))
			if a.track_get_type(ti)!=Animation.TYPE_BLEND_SHAPE or not (track_path.begins_with("body:source_f") or track_path.begins_with("head:source_f")):return false
		if clip in [&"shoot_rifle",&"death2",&"dead2"] and a.loop_mode!=Animation.LOOP_NONE:return false
	process_priority=100
	set_process(true)
	prop.hide()
	return true
func _ready()->void:
	set_process(false)
func _process(_delta:float)->void:
	sync_ok=F.sync(prop,animator,tag_data)
	if sync_ok:sync_count+=1
