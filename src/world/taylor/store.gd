extends RefCounted

# What remains of the company store is an open till, shelf end and abandoned
# cart on the way from the shift bus to the cottages. Forecourts' checked
# extractions already have metric pivots. Never load the store source pack.
const Stock = preload("stock.gd")
const Plat = preload("plat.gd")
const ROOT := "res://archive/forecourts/"
const MART := "LS-46308EAAA3"
# Exact role, archive code, source member and metres per stud in models.json.
const MEMBERS := {
	"checkout":[MART,111,.28], "lane2":[MART,21,.28], "basket":[MART,13,.28],
	"cart":[MART,18,.28], "endcap":[MART,14,.28],
	"bike":["LS-3BE099B105",7,.26], "trike":["LS-4759D7199B",5,.25]
}
# The last rider left a bicycle by the bunkhouse. A tricycle is parked by
# the only standing family cottage opposite the burnt row.
const FEET := {
	"checkout":[90.,45.,0.,2.,2.],
	"cart":[92.67,44.76,-23.,1.,1.],
	"endcap":[87.15,46.84,-153.,1.7,1.7],
	"bike":[109.25,100.,12.,1.,1.],
	"trike":[87.4,77.25,-39.,.65,.65],
}
# Measured attachment offsets from the second till in forecourts/capitol.gd.
const COUNTER := {"lane2":[-.88,.955,1.18,0.],"basket":[-.81,.967,-.30,87.]}


# JSON numbers are floats. Godot compares array element types strictly,
# including a 64-bit asset ID decoded from the private receipt.
static func match_selection(key: String, id: String, selection: Variant) -> bool:
	if not MEMBERS.has(key) or not selection is Array or selection.size()!=3:
		return false
	var expected: Array = MEMBERS[key]
	return selection[0]==int(id.get_slice(":",1)) and selection[1]==expected[1] and selection[2]==expected[2]


static func records(resolver) -> Dictionary:
	var receipt := ROOT+"index.json"
	if not FileAccess.file_exists(receipt):
		return {}
	var index = JSON.parse_string(FileAccess.get_file_as_string(receipt))
	if not index is Dictionary:
		return {}
	var result := {}
	for key: String in MEMBERS:
		var expected: Array = MEMBERS[key]
		var ref: Dictionary = resolver.references.get(expected[0],{})
		var row = index.get(key)
		if not row is Dictionary or row.get("ls_tag")!=expected[0] or not ref.has("provider_id"):
			return {}
		var id: String = ref.provider_id
		if row.get("provider_id")!=id or not match_selection(key,id,row.get("s")):
			return {}
		var path := ROOT+key+".glb"
		if not resolver.mounted.has(path) or not FileAccess.file_exists(path):
			return {}
		if not row.get("sha256") is String or not Plat.current_import(path,row.sha256) or not row.has("triangles"):
			return {}
		result[key] = {"ls_tag":expected[0],"mesh_path":path,"triangles":row.triangles}
	return result


static func poses(plat) -> Dictionary:
	var frames := {}
	for key: String in FEET:
		var p: Array = FEET[key]
		var frame: Transform3D = plat.pose(p[0],p[1],p[2],Vector2(p[3],p[4]))
		if not frame.is_finite():
			return {}
		frames[key] = frame
	for key: String in COUNTER:
		var p: Array = COUNTER[key]
		frames[key] = frames.checkout*Transform3D(Basis(Vector3.UP,deg_to_rad(p[3])),Vector3(p[0],p[1],p[2]))
	return frames


static func publish(site: Marker3D, stock: Dictionary, frames: Dictionary) -> void:
	var store := Node3D.new()
	store.name = "CompanyStore"
	var offset := site.global_transform.affine_inverse()
	for key: String in frames:
		var item := Stock.body(stock[key],key,FEET.has(key))
		item.transform = offset*frames[key]
		item.set_meta("ls_tag",MEMBERS[key][0])
		item.set_meta("resolved_path",ROOT+key+".glb")
		store.add_child(item)
	site.add_child(store)
	# Worn queue stencil on the alley at the till. Keep the paint on the
	# current road plane and only publish it with the original fixtures.
	var frame: Transform3D = site.plat.pose(89.,51.,0.,Vector2(1.6,.5))
	if frame.is_finite():
		var notice := Label3D.new()
		notice.name = "ShiftPay"
		notice.text = "DISTRICT 7   /   COMPANY STORE\nSHIFT PAY IN STORE CREDIT   •   D.A.V.E."
		notice.font_size = 80
		notice.pixel_size = .00178
		notice.outline_size = 0
		notice.modulate = Color("dfc594")
		notice.visibility_range_end = 17.
		frame.origin.y += .052
		frame.basis *= Basis(Vector3.RIGHT,-PI/2)
		notice.transform = offset*frame
		store.add_child(notice)
