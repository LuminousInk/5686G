extends RefCounted

# The broad terrain shadow cascades are for cliffs. This short-range decal
# gives the wheel wells, paws and equipment a soft contact at ground level.
static var mask: GradientTexture2D


static func add(parent: Node3D,slot: int,bounds: Vector3) -> void:
	if slot not in [19,21,22,23,24,27,28,29,30,31,32,34,35,36,37,38,39,40,
			41,42,43,44,45,46,47,49,52,53,58,65,71,77,78,79,80]:
		return
	if not mask:
		mask = GradientTexture2D.new()
		mask.width = 96
		mask.height = 96
		mask.fill = GradientTexture2D.FILL_RADIAL
		mask.fill_from = Vector2(.5,.5)
		mask.fill_to = Vector2(1.,.5)
		mask.gradient = Gradient.new()
		mask.gradient.colors = PackedColorArray([
			Color("241510c4"),Color("2c201a78"),Color("32272324"),Color("3a272000")])
		mask.gradient.offsets = PackedFloat32Array([0.,.43,.81,1.])
	var mark := Decal.new()
	mark.texture_albedo = mask
	mark.size = Vector3(clampf(bounds.x*1.36,.37,10.),clampf(bounds.y*.53,.23,1.56),
		clampf(bounds.z*1.37,.42,14.))
	if slot in [19,21,22,23,24,28,31,34,35,37]:
		mark.size.x = clampf(bounds.x,.87,1.55)
		mark.size.z = clampf(bounds.z*1.3,.85,1.36)
	elif slot==80:
		mark.size = Vector3(1.49,.42,1.84)
	elif slot in [40,43]:
		mark.size.x = 4.6
	mark.normal_fade = .64
	mark.distance_fade_enabled = true
	mark.distance_fade_begin = 48.
	mark.distance_fade_length = 18.
	parent.add_child(mark)
