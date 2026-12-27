extends RefCounted

# Local visual fittings only. The content weapon ID still owns its behavior.
# Each record is a collection slot, length, heading, normalized barrel offset,
# rear sight clearance, carry point and the centre of the glove.
const Stock = preload("res://world/model_stock.gd")
const Leather = preload("res://gameplay/travel_glove.gd")
const POSES := {
	"ember":[5,.281,-90.,Vector2(0.,.422),.035,
		Vector3(.144,-.105,-.398),Vector3(0.,-.071,.094)],
	"rattler":[6,.427,180.,Vector2(0.,.523),.059,
		Vector3(.162,-.137,-.475),Vector3(0.,-.088,.108)],
	"sundog":[17,.332,-90.,Vector2(.00255,.441),.046,
		Vector3(.147,-.113,-.411),Vector3(0.,-.082,.108)],
	"arcwell":[10,.882,-90.,Vector2(0.,.187),.111,
		Vector3(.184,-.182,-.555),Vector3(-.011,-.066,-.171)],
	"zenith":[8,.951,0.,Vector2(-.005,.145),.115,
		Vector3(.185,-.186,-.618),Vector3(-.012,-.061,-.145)]}


static func fit(root: Node3D,view: ViewmodelRig,id: String) -> bool:
	if not POSES.has(id):
		return false
	var row: Array = POSES[id]
	var slot: int = row[0]
	var length: float = row[1]
	var axis: Vector2 = row[3]
	var offset := Vector3(-axis.x,-axis.y,0.)*length
	var mesh := Stock.place(root,slot,offset,deg_to_rad(float(row[2])),length,0.)
	if not mesh:
		return false
	# A finder jump must select a world display, never the camera's copy.
	mesh.remove_from_group(&"field_model")
	var long_arm := id=="arcwell" or id=="zenith"
	root.set_meta("long_profile",long_arm)
	view.hip = row[5]
	view.ads = Vector3(0.,-float(row[4]),view.hip.z-.038)
	Visuals.pivot(root,"MuzzlePoint",Vector3(0.,0.,-length*.501))
	Leather.new().attach(root,row[6],long_arm)
	return true
