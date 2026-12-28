extends RefCounted

const Stock = preload("res://world/model_stock.gd")
const Cast = preload("res://world/population/cast.gd")
# Only named, placed characters. Other instances of the same tag (including
# the yard crew and hostile encounter spawns) retain their own appearance.
const LEADS := {
	"capitol_marshal_pike_15":"lon_star-1", "mission_mother_superia_07":"halo",
	"poseidon_odessa_57":"oracle", "eden_scarlet_16":"ribbon",
	"stockyards_mireles_07":"marshal", "stockyards_harkins_13":"pecos-1",
	"stockyards_navarro_19":"coalition-2", "nukees_cutter_rawls_130":"desperados-1",
	"fort_hood_bos_paladin_08":"t51", "waco_bridge_bos_paladin_11":"recon",
	"belton_demolitionist_09":"ironmongers-1", "dealey_hephaestus_22":"foundry",
	"dealey_ironhide_23":"shale-1", "dealey_ironhide_24":"mohawk",
	"dealey_ironhide_25":"tubeheads-2", "dealey_ironhide_26":"shale-1",
	"dealey_ironhide_27":"ironmongers-1",
}
# Slot, yaw in degrees, size in metres, vertical offset. Keep actor IDs, quests,
# prompts and save ownership on the original sector body.
const BIND := {
	"npc.bos_paladin":[23,0.,2.13,0.],
	"npc.robobrain_dave":[36,0.,1.57,0.],
	"npc.securitron_wattz":[37,0.,1.95,.021],
	"npc.protectron":[35,0.,1.85,.021],
	"npc.ironhide":[21,0.,1.92,0.],
	"prop.t51_pool":[24,0.,2.16,0.],
	"prop.patrol_car":[44,0.,5.04,-.045],
	"prop.bike":[45,90.,2.37,0.],
	"prop.atomic_v8":[44,0.,4.91,-.024],
	"npc.cutter_rawls":[21,0.,1.86,0.],
	"prop.war_rig":[38,0.,11.65,-.13],
	"prop.vertibird_wreck":[43,0.,13.65,-1.04],
	"prop.military_crate":[71,0.,.92,0.],
	"prop.freight_crate":[71,0.,.87,0.],
	"prop.workshop":[71,0.,1.126,0.],
	"prop.fuel_pump_row":[50,0.,1.8,0.],
	"prop.food":[68,0.,.58,0.],
	"prop.clinic":[52,-90.,4.6,.011],
	"landmark.vault25_door":[59,0.,9.35,0.]}


static func apply(visual: Node3D,item: Dictionary) -> String:
	var actor: String = item.get("instance_id","")
	if LEADS.has(actor):
		var key: String = LEADS[actor]
		var person := Cast.person(visual,key,actor.hash())
		if person:
			visual.rotation.y = 0.
			if key=="foundry":
				person.scale *= 1.24
			elif actor.begins_with("dealey_"):
				person.scale *= 1.073
			return Cast.ROOT+"models/"+key+".glb"
	if not BIND.has(item.asset_tag):
		return ""
	var row: Array = BIND[item.asset_tag]
	var slot: int = row[0]
	if not Stock.available(slot):
		return ""
	var path: String = Stock.records[slot].path
	if item.get("stock_batch",false):
		return path
	var yaw := deg_to_rad(float(row[1]))
	var dist := 490. if float(row[2])>6. else 162.
	var part := Stock.place(visual,slot,Vector3.UP*float(row[3]),yaw,row[2],dist)
	if not part:
		return ""
	if item.asset_tag.begins_with("npc."):
		visual.rotation.y = 0.
	if slot==43:
		part.rotation.z = -.315
	elif slot==24:
		Stock.place(visual,56,Vector3(0.,0.,-.27),0.,2.71)
	return path


# At Nuk-ee's, batch all 120 pumps while leaving the collision bodies in their
# existing sector data. If the pack is unavailable the original fallback runs.
static func islands(root: Node3D,entries: Array) -> void:
	if not Stock.available(50):
		return
	var pumps: Array[Dictionary] = []
	for entry: Dictionary in entries:
		if entry.asset_tag=="prop.fuel_pump_row" and entry.has("position_in_sector"):
			pumps.append(entry)
	if pumps.is_empty():
		return
	var prototype := Node3D.new()
	var pump := Stock.place(prototype,50,Vector3.ZERO,0.,1.8)
	if not pump:
		prototype.free()
		return
	var batches := 0
	for part: MeshInstance3D in pump.find_children("*","MeshInstance3D",true,false):
		if not part.mesh:
			continue
		var pose := part.transform
		var ancestor := part.get_parent()
		while ancestor and ancestor!=prototype:
			if ancestor is Node3D:
				pose = ancestor.transform*pose
			ancestor = ancestor.get_parent()
		var meshes := MultiMesh.new()
		meshes.transform_format = MultiMesh.TRANSFORM_3D
		meshes.mesh = part.mesh
		meshes.instance_count = pumps.size()
		for i: int in pumps.size():
			var row: Dictionary = pumps[i]
			var yaw := deg_to_rad(float(row.transform.get("rot_y",0.)))
			var placement := Transform3D(Basis(Vector3.UP,yaw),row.position_in_sector)
			meshes.set_instance_transform(i,placement*pose)
		var strip := MultiMeshInstance3D.new()
		strip.multimesh = meshes
		strip.set_meta("model_slot",50)
		strip.material_override = part.material_override
		strip.visibility_range_end = 324.
		strip.visibility_range_end_margin = 18.
		root.add_child(strip)
		batches += 1
	if batches:
		for entry: Dictionary in pumps:
			entry.stock_batch = true
	prototype.free()
