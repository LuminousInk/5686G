extends RefCounted

const Library = preload("res://world/north/library.gd")
# Atlas metres east and north. Leave the adjoining ditch wild.
const ABBOTT := [
	Rect2(595,10375,11,16), # carrier ramp and clerk
	Rect2(562,10346,8,9), # resupply truck
	Rect2(595,10336,10,12), # south apron
]


static func keep_clear(p: Vector3, spread: float) -> bool:
	var at := Vector2(p.x,-p.z)
	for patch: Rect2 in ABBOTT:
		if patch.grow(spread).has_point(at):
			return Library.mount() and Library.inspection_sites
	return false
