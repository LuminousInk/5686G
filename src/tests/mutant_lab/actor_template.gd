extends RefCounted
## Read the approved source once. Duplicate only the unposed tree and bind
## resources. The immutable geometry, maps and source clips stay shared.

const Cast = preload("res://tests/mutant_lab/cast.gd")
const Preview = preload("res://tests/mutant_lab/surface_review.gd")
const Packet = preload("res://tests/mutant_lab/detail_packet.gd")

var original := Cast.new()
var preview := Preview.new()
var packet := Packet.new()
var clips := Cast.Clips.new()
var template: Node3D


func prepare(display: Dictionary) -> bool:
	if is_instance_valid(template):
		return false
	template = original.load_actor(preview)
	if not template:
		return false
	if preview.available and not preview.select(true):
		return false
	if not packet.load_packet(original, display.path, display.sha256):
		return false
	return packet.triangles > original.triangles and packet.resolve(original).size() == original.meshes.size()


func _copy_skin(duplicate: Cast) -> bool:
	var skins := {}
	for i in original.meshes.size():
		var first: MeshInstance3D = original.meshes[i]
		var second: MeshInstance3D = duplicate.meshes[i]
		if second == first or second.mesh != first.mesh or second.transform != first.transform:
			return false
		if not skins.has(first.skin):
			skins[first.skin] = first.skin.duplicate()
		second.skin = skins[first.skin]
		if not second.skin or second.skin == first.skin or second.skin.get_bind_count() != original.binds:
			return false
		for k in original.binds:
			if first.skin.get_bind_bone(k) != second.skin.get_bind_bone(k) or \
					first.skin.get_bind_pose(k) != second.skin.get_bind_pose(k):
				return false
		second.set_surface_override_material(0, first.get_surface_override_material(0))
	return true


func instance(actor: Cast) -> Node3D:
	if not is_instance_valid(template) or template.is_inside_tree() or actor.animator or \
			packet.digest.is_empty() or original.animator.is_playing():
		return null
	var visual := template.duplicate(0) as Node3D
	if not visual:
		return null
	actor.clips = clips
	actor.document = original.document
	actor.source_digest = original.source_digest
	actor.texture_count = original.texture_count
	if not actor._validate(visual) or actor.skeleton == original.skeleton or actor.animator == original.animator or \
			actor.meshes.size() != original.meshes.size() or not _copy_skin(actor):
		visual.free()
		return null
	var player := actor.animator
	for key in original.animator.get_animation_list():
		if not player.has_animation(key) or player.get_animation(key) != original.animator.get_animation(key):
			visual.free()
			return null
	return visual


func close() -> void:
	clips = Cast.Clips.new()
	if is_instance_valid(template):
		template.free()
	template = null
