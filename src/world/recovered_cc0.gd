extends RefCounted

# Detached owner review only. No global archive fallback or current-art override.
const SWITCH := "LONESTAR_RECOVERED_CC0_REVIEW"
const SLOTS := {
	"boneyard_generator_06":{"slot":"prop/generator","path":"res://archive/cc0/portable_generator.glb","sha":"7ffec8f85344a84c8f0b63498af70465f76ba72359baf18ce5b1ea16f8d5b199","source":"https://polyhaven.com/a/portable_generator"},
	"boneyard_cutout_dynamo":{"slot":"prop/generator","path":"res://archive/cc0/portable_generator.glb","sha":"7ffec8f85344a84c8f0b63498af70465f76ba72359baf18ce5b1ea16f8d5b199","source":"https://polyhaven.com/a/portable_generator"},
	"boneyard_freight_crate_07":{"slot":"prop/freight_crate","path":"res://archive/cc0/wooden_crate_02.glb","sha":"36cb50770079b143b1a30011af1e1d96abec68def99a0cf8d9831c1edf93ec4d","source":"https://polyhaven.com/a/wooden_crate_02"},
	"boneyard_welded_gate_08":{"slot":"prop/welded_gate","path":"res://archive/cc0/large_iron_gate.glb","sha":"5481cfdf0a7057bbc29210ce4db4fba89350adbd770ae6a2280c0bd6b72229f3","source":"https://polyhaven.com/a/large_iron_gate"},
	"boneyard_cutout_screen":{"slot":"prop/welded_gate","path":"res://archive/cc0/large_iron_gate.glb","sha":"5481cfdf0a7057bbc29210ce4db4fba89350adbd770ae6a2280c0bd6b72229f3","source":"https://polyhaven.com/a/large_iron_gate"},
	"boneyard_cutout_set":{"slot":"prop/circuitry","path":"res://archive/cc0/LS-7E904C6F73.glb","sha":"04cb258b39fc54457529114831f1a723e28438ff23efb25c31f0467d4200873d","source":"https://polyhaven.com/a/circuit_board"},
	"boneyard_tow_desk":{"slot":"prop/counter","path":"res://archive/cc0/metal_office_desk.glb","sha":"afc591a17be49bb928ba42738ab2d7a2951fa9c8849653d6d21599f426e648dd","source":"https://polyhaven.com/a/metal_office_desk"},
	"boneyard_tow_spare":{"slot":"prop/rubber","path":"res://archive/cc0/LS-4B89632273.glb","sha":"c389217d855d68fb7d4cddb2952492aa9a4dde2530b9539c5c73087d5b8e2495","source":"https://polyhaven.com/a/old_tyre"}
}
# All axes must remain close to the existing collider's envelope. Do not stretch
# individual axes or shrink the authored collision to accommodate a visual.
const MIN_COVERAGE := .65
const MAX_OVERHANG := .001
const MAX_TEX := 2048
var verified: Dictionary[String,bool] = {}


func _init() -> void:
	if OS.get_environment(SWITCH)!="1":
		return
	for id in SLOTS:
		var row: Dictionary = SLOTS[id]
		var path: String = row.path
		if not verified.has(path):
			verified[path] = FileAccess.file_exists(path) and FileAccess.get_sha256(path)==row.sha and ResourceLoader.exists(path,"PackedScene")


func record(item: Dictionary) -> Dictionary:
	var row: Dictionary = SLOTS.get(item.get("instance_id",""),{})
	if row.is_empty() or item.get("archive_key","")!=row.slot or not verified.get(row.path,false):
		return {}
	return row


func path_for(item: Dictionary) -> String:
	return record(item).get("path","")


func is_selected(item: Dictionary, path: String) -> bool:
	return not path.is_empty() and path_for(item)==path


# Original source hierarchy/materials stay untouched; measure the actual imported
# instance in holder-local space before deciding whether it can fit this collider.
func mount(pivot: Node3D, model: PackedScene, size: Vector3) -> bool:
	var instance := model.instantiate()
	if not instance is Node3D:
		instance.free()
		return false
	var holder := Node3D.new()
	holder.name = "RecoveredCC0Fit"
	holder.add_child(instance)
	var parts := holder.find_children("*","MeshInstance3D",true,false)
	var bounds := AABB()
	var found := false
	var surface_count := 0
	var textured_count := 0
	var texture_max := 0
	for mesh: MeshInstance3D in parts:
		if not mesh.mesh:
			continue
		var local := mesh.transform
		var node := mesh.get_parent()
		while node!=holder:
			if node is Node3D:
				local = node.transform*local
			node = node.get_parent()
		var box: AABB = local*mesh.get_aabb()
		if not box.position.is_finite() or not box.size.is_finite():
			holder.free()
			return false
		bounds = bounds.merge(box) if found else box
		found = true
		for surface in mesh.mesh.get_surface_count():
			surface_count += 1
			var mat := mesh.get_active_material(surface)
			if mat is BaseMaterial3D and mat.albedo_texture:
				textured_count += 1
				texture_max = maxi(texture_max,maxi(mat.albedo_texture.get_width(),mat.albedo_texture.get_height()))
	if not found or not bounds.size.is_finite() or bounds.size[bounds.size.min_axis_index()]<=.00001 or textured_count==0 or texture_max>MAX_TEX:
		holder.free()
		return false
	var ratio := size/bounds.size
	var factor := minf(ratio.x,minf(ratio.y,ratio.z))
	var fitted := bounds.size*factor
	var coverage := fitted/size
	if not is_finite(factor) or factor<=0. or coverage[coverage.min_axis_index()]<MIN_COVERAGE or fitted.x>size.x+MAX_OVERHANG or fitted.y>size.y+MAX_OVERHANG or fitted.z>size.z+MAX_OVERHANG:
		holder.free()
		return false
	holder.scale = Vector3.ONE*factor
	holder.position = -Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*factor
	pivot.add_child(holder)
	pivot.set_meta("recovered_cc0_fit",{"source_size":bounds.size,"fitted_size":fitted,"coverage":coverage,"minimum_y":bounds.position.y*factor+holder.position.y,"scale":factor,"surfaces":surface_count,"textured_surfaces":textured_count,"texture_max":texture_max})
	return true
