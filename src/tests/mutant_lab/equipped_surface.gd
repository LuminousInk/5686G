extends RefCounted
## On-demand contact for a selected, visible enemy. The caller owns the
## gameplay ray. This query returns a point and normal for presentation.

const SkinQuery = preload("res://tests/mutant_lab/skin_query.gd")
const RigidQuery = preload("res://tests/mutant_lab/rigid_query.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const FORMAT := "mutant-lab-plates-1"

var body := SkinQuery.new()
var clothes: Array[SkinQuery] = []
var parts: Array[Array] = []
var rigid := {}
var actors: Array[Held] = []
var ready := false
var masks: Array[PackedByteArray] = []


static func _metal(mask: PackedByteArray, vertex: int) -> bool:
	return bool(mask[vertex >> 3] & (1 << (vertex & 7)))


static func mask_for(gear: Held, armor: SkinQuery, row: Variant) -> PackedByteArray:
	var none := PackedByteArray()
	if not row is Dictionary or row.size() != 3 or not row.get("metal") is String:
		return none
	if not row.get("kit") is String or not row.get("shape") is String:
		return none
	if row.get("kit") != gear.wearer.fit.settings_pin or row.get("shape") != gear.wearer.shape:
		return none
	var count := armor.original.size()
	var hex: String = row.metal
	if count == 0 or hex.length() != 2 * ((count + 7) >> 3) or not hex.is_valid_hex_number(false):
		return none
	if hex.begins_with("-") or hex.begins_with("+"):
		return none
	var mask := hex.hex_decode()
	if mask.hex_encode() != hex:
		return none
	for i in range(count, mask.size() * 8):
		if _metal(mask, i):
			return none
	# A material boundary splits vertices. This stays valid when the solver
	# reorders whole faces for traversal and across rigid or soft deformation.
	var face := armor.corners
	for i in range(0, face.size(), 3):
		var tag := _metal(mask, face[i])
		if _metal(mask, face[i + 1]) != tag or _metal(mask, face[i + 2]) != tag:
			return none
	return mask


func _bind(gear: Held) -> bool:
	var wearer := gear.wearer
	var display := wearer.display.meshes
	if actors.is_empty():
		if not body.setup(wearer.visual, wearer.actor.skeleton, display):
			return false
	elif not body.reuse(wearer.visual, wearer.actor.skeleton, display):
		return false
	var armor := SkinQuery.new()
	var garment: Array[MeshInstance3D] = [wearer.fit.garment.item]
	if not armor.setup(wearer.visual, wearer.actor.skeleton, garment):
		return false
	var group: Array[MeshInstance3D] = []
	for piece: MeshInstance3D in gear.carrier.find_children("*", "MeshInstance3D", true, false):
		# Exclude hidden imports and geometry used only for shadows.
		if not piece.is_visible_in_tree() or piece.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		if not rigid.has(piece.mesh):
			var part := RigidQuery.new()
			if not part.setup(piece.mesh):
				return false
			rigid[piece.mesh] = part
		group.append(piece)
	if group.is_empty():
		return false
	actors.append(gear)
	parts.append(group)
	clothes.append(armor)
	return true


func open(items: Array[Held], tags: Dictionary) -> bool:
	if ready or items.is_empty() or tags.size() != 2 or tags.get("format") != FORMAT:
		return false
	if not tags.get("wardrobes") is Array or tags.wardrobes.size() != items.size():
		return false
	for gear in items:
		if not gear or not gear.intact() or not _bind(gear):
			close()
			return false
		var mask := mask_for(gear, clothes.back(), tags.wardrobes[masks.size()])
		if mask.is_empty():
			close()
			return false
		masks.append(mask)
	ready = true
	return true


func contact(index: int, origin: Vector3, end: Vector3) -> Dictionary:
	if not ready or index < 0 or index >= actors.size() or not origin.is_finite() or not end.is_finite():
		return {}
	var gear := actors[index]
	if not gear.intact() or not gear.wearer.display.visible_on_rig():
		return {}
	var wearer := gear.wearer
	if not body.reuse(wearer.visual, wearer.actor.skeleton, wearer.display.meshes):
		return {}
	var armor := clothes[index]
	if not body.refresh() or not armor.refresh():
		return {}
	var nearest := origin.distance_squared_to(end)
	var result := {}
	for part: MeshInstance3D in parts[index]:
		if not is_instance_valid(part) or not rigid.has(part.mesh):
			return {}
		var query: RigidQuery = rigid[part.mesh]
		var hit := query.segment(part, origin, end)
		if not hit.is_empty() and origin.distance_squared_to(hit.position) < nearest:
			nearest = origin.distance_squared_to(hit.position)
			hit.surface = &"equipment"
			# Untagged equipment can obscure a plate. An imported material
			# factor alone is insufficient to classify a textured surface.
			hit.metal = false
			result = hit
	# A prop can obscure a plate or both hands. Retain the first actual
	# triangle. Do not treat the capsule entry as the final surface point.
	for shell in [armor, body]:
		var hit: Dictionary = shell.segment(origin, end)
		if not hit.is_empty() and origin.distance_squared_to(hit.position) < nearest:
			nearest = origin.distance_squared_to(hit.position)
			hit.surface = &"armor" if shell == armor else &"body"
			hit.metal = shell == armor and _metal(masks[index], armor.contact_vertex)
			result = hit
	return result


func close() -> void:
	ready = false
	body = SkinQuery.new()
	rigid.clear()
	parts.clear()
	clothes.clear()
	actors.clear()
	masks.clear()
