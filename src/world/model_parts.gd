extends RefCounted

# A few downloads are turntables containing multiple variants. Select pieces
# on a scene instance. The same filter runs on the original and the export.
const BOUNDS := {
	17:[-215.8626,-123.0273,-45.51863,443.7119,244.9527,93.30],
	39:[-63.99292,-5.57326,-181.59685,127.98584,73.68456,346.31929],
	42:[-3.67563,-.09396,-2.52188,7.06342,1.66986,6.39979]}


static func primary(slot: int,bounds: Array) -> Array:
	return BOUNDS.get(slot,bounds)


static func keep(slot: int,mesh: MeshInstance3D,which: String) -> bool:
	var node := String(mesh.name)
	match slot:
		17:
			# A loose round sits off to one side of the turntable.
			return not node.to_lower().begins_with("bullet_lp")
		39:
			return node.begins_with("Object001") or node.begins_with("Object002")
		42:
			return not node.begins_with("Plane001")
		43:
			# The downed airframe has stationary blades, with the landing gear down.
			if node.begins_with("Blades"):
				return node in ["BladesRight_0","BladesLeft_0"]
			return not node.begins_with("LandingGearDoorsClosed")
		48:
			var index := int(node.get_slice("_",1))
			return index>9 if which=="east" else index<=9
		54:
			var key := "Shed1" if which=="" else which
			return node.begins_with(key+"_") or String(mesh.get_parent().name)==key
		77:
			# Variants of the same turret are spaced along the local Z axis.
			var index := int(node.get_slice("_",1))
			if which=="wreck":
				return index==19 or index>=26
			if which=="clean":
				return index>=4 and index<=11
			return index<=25 and index!=19 and (index<4 or index>11)
	return true


static func select(asset: Node3D,slot: int,which: String) -> Array:
	if slot not in [17,39,42,43,48,54,77]:
		return []
	var parts := 0
	var box := AABB()
	for mesh: MeshInstance3D in asset.find_children("*","MeshInstance3D",true,false):
		if not keep(slot,mesh,which):
			mesh.free()
			continue
		if slot in [48,54,77] and mesh.mesh:
			var pose := mesh.transform
			var ancestor := mesh.get_parent()
			while ancestor:
				if ancestor is Node3D:
					pose = ancestor.transform*pose
				ancestor = ancestor.get_parent()
			var bounds := pose*mesh.get_aabb()
			box = bounds if parts==0 else box.merge(bounds)
		parts += 1
	if parts==0:
		push_warning("No matching part in local model %02d "%slot+which)
		return [0.,0.,0.,0.,0.,0.]
	if slot not in [48,54,77]:
		return []
	return [box.position.x,box.position.y,box.position.z,box.size.x,box.size.y,box.size.z]
