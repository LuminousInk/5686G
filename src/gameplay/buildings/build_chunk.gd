class_name BuildChunk
extends RefCounted

# The corners of one merged mesh while a building is being put together.
var pos := PackedVector3Array()
var nor := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var col := PackedColorArray()
var order := PackedInt32Array()
# Width and height in metres of the flat face a corner belongs to, or 0 on
# anything round. With UV in metres it tells the paint how far the edge is.
var rim := PackedFloat32Array()


# The four corners just added are one flat face.
func edge(wide: float, high: float) -> void:
	pad(pos.size()-4)
	for i in 4:
		rim.append(wide)
		rim.append(high)


# Parts that never call edge() leave gaps, which count as round.
func pad(corners := pos.size()) -> PackedFloat32Array:
	var gap := PackedFloat32Array()
	gap.resize(corners*2-rim.size())
	gap.fill(0)
	rim.append_array(gap)
	return rim
