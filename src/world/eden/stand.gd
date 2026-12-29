extends RefCounted

# The grove file is in metres east and south of Eden's existing sector origin.
# Each tree uses the same uniform scale for the full model and all its LODs.
const MODELS := [1,2,4,5,9,10,12,13,14]
const RADII := [.049,.037,.055,.031,.027,.022,.024,.017,.032]
const BLOCK := 36.
const FILE := "res://world/eden/groves.json"
var poses: Array[Transform3D] = []
var sizes := PackedFloat32Array()
var positions := PackedVector3Array()
var inverse_area := PackedFloat32Array()
var transforms: Array[PackedFloat32Array] = []
var kinds := PackedInt32Array()
var ids := PackedStringArray()
var blocks := {}
var anchors := {}
var valid := false


# Worker owns this data through completion. The terrain sampler takes a private
# lattice so the live corridor's grade cache is never modified from this task.
func prepare(profile, origin: Vector3, pack: String, expected: String) -> void:
	if not pack.is_empty() and FileAccess.get_sha256(pack)!=expected:
		return
	var groves = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not groves is Dictionary:
		return
	var lattice := {}
	for grove: String in groves:
		for row: Array in groves[grove]:
			if row.size()!=7:
				return
			var slot := MODELS.find(int(row[1]))
			if slot<0:
				return
			var id := poses.size()
			var position := Vector3(row[2],0,row[3])
			var ground: float = profile.grade(position.x+origin.x,position.z+origin.z,lattice)
			position.y = ground-origin.y-row[6]
			var height: float = row[4]
			var basis := Basis(Vector3.UP,deg_to_rad(row[5])).scaled(Vector3.ONE*height)
			poses.append(Transform3D(basis,position))
			sizes.append(height)
			positions.append(position)
			var size := clampf(height,1.65,17.)
			inverse_area.append(1./(size*size))
			# MultiMesh uses three rows, including the translation column.
			transforms.append(PackedFloat32Array([
				basis.x.x,basis.y.x,basis.z.x,position.x,
				basis.x.y,basis.y.y,basis.z.y,position.y,
				basis.x.z,basis.y.z,basis.z.z,position.z]))
			kinds.append(slot)
			ids.append(grove+"_"+row[0])
			var cell := Vector2i(floori(position.x/BLOCK),floori(position.z/BLOCK))
			if not blocks.has(cell):
				blocks[cell] = PackedInt32Array()
			blocks[cell].append(id)
			if grove=="sanctuary":
				anchors[row[0]] = id
	valid = not poses.is_empty() and anchors.size()==10


func centre(key: Vector2i) -> Vector2:
	return (Vector2(key)+Vector2(.5,.5))*BLOCK
