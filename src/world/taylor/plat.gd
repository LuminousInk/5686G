extends RefCounted

# Wattz sector metres, +Z south. Envision Taylor pp. 110, 116–121: a 350 ft
# block, through streets and rear service alleys. Compress the grid, not the
# buildings. The receiving loop and the Blackland drive are the two entrances.
# https://www.taylortx.gov/DocumentCenter/View/14483/Envision-Taylor-Comprehensive-Plan
# The industrial edge between US 79 and FM 973 inspired this fictional district.
# https://www.taylortx.gov/1276/Samsung-Austin-Semiconductor
# Two candidate architectural selections. Never admit the mixed-content
# destroyed-house scene or the narrow shop as a residential substitute.
const EMPTY := "LS-8433035F49"
const CABIN := "LS-C1CF633715"
const SOURCES := {EMPTY:"roblox:328900553",CABIN:"roblox:103871163110674"}
# Direct, private, fitted architecture. Never resolve a whole LS pack or
# install a broad tag alias. Pins are the reviewed derived files, not raw IDs.
const MODELS := {
	EMPTY:"res://archive/suburbs/ruined_shell.glb",
	CABIN:"res://archive/suburbs/standing_cabin.glb",
}
const SHA256 := {
	EMPTY:"3719663389945bdf7e01fda86ff7f52b088ace8de783192c4e0cccb3b9be2926",
	CABIN:"2a37ee6a5e303ec46c674dca2bd6a13edaf2154d269b6627a19a3a70dfd0e714",
}
# The reference envelope is the reservation. Never stretch a partial ruin
# to the height of the original house. Check actual metric bounds and faces.
# Native dimensions, triangles, imported surfaces, materials and albedo maps.
const FIT := {
	EMPTY:[Vector3(7.282,2.338,10),9168,1,1,0],
	CABIN:[Vector3(7.311,4.5,9.039),7632,12,12,12],
}
const SIZE := Vector3(8,4.5,10)
# Address, original reference, X, Z, yaw. Door side is local +Z.
# Loss is concentrated by the loading yard. Opposite, one cottage survives.
# The two small bunk houses back onto the co-op. No barracks kit is assumed.
const HOMES := [
	["shift_101",EMPTY,77,62,0],
	["shift_103",EMPTY,90,62,0],
	["shift_105",EMPTY,103,62,0],
	["shift_102",EMPTY,77,84,180],
	["shift_104",CABIN,90,84,180],
	["shift_106",EMPTY,103,84,180],
	["bunk_north",EMPTY,103,97,90],
	["bunk_south",EMPTY,103,111,90],
	["foreman_west",CABIN,54,-118,0],
	["foreman_east",CABIN,74,-118,0],
]
# Centre lines and widths. The ridge cut is a footpath, not a truck route.
const ROUTES := {
	"gate":[8,[[114,18],[115,31],[115,73],[115,118]]],
	"shift":[7,[[115,73],[65,73]]],
	"utility":[3,[[115,51],[65,51],[65,73],[65,91]]],
	"store":[1.8,[[90,51],[90,48],[94,48],[97,45.15],[115,45.15]]],
	"ridge":[1.8,[[78,7],[78,-2],[84,-5],[84,-108],[54,-108]]]
}
var stream
var datum: Vector2
var cache := {}
var heights := {}


func _init(sectors) -> void:
	stream = sectors
	datum = stream.centers.wattz


# Sample the same NW–SE triangle as Terrain3D and forecourts/pavement.gd.
# The travel planner's interpolated grade uses the other diagonal.
func node_y(p: Vector2) -> float:
	if not heights.has(p):
		heights[p] = stream.location("wattz",[p.x,0,p.y],cache).y
	return heights[p]


func ground(p: Vector2) -> float:
	var a := ((p+datum)/8.).floor()*8.-datum
	var uv := (p-a)/8.
	var k := a + (Vector2(8,0) if uv.x>uv.y else Vector2(0,8))
	var nw := node_y(a)
	var se := node_y(a+Vector2(8,8))
	var mid := node_y(k)
	return nw+(mid-nw)*absf(uv.x-uv.y)+(se-nw)*minf(uv.x,uv.y)


# Fit a rigid frame to the grade without stretching the model. Sample the
# full intake envelope (including +10% tolerance) to reject a changed site.
func pose(x: float, z: float, yaw: float, half: Vector2) -> Transform3D:
	var p := Vector2(x,z)
	var dx := Vector2(half.x,0)
	var dz := Vector2(0,half.y)
	var sx := (ground(p+dx)-ground(p-dx))/(2*half.x)
	var sz := (ground(p+dz)-ground(p-dz))/(2*half.y)
	if Vector2(sx,sz).length()>.095:
		return Transform3D(Basis.IDENTITY,Vector3.INF)
	var up := Vector3(-sx,1,-sz).normalized()
	var axes := Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,deg_to_rad(yaw))
	var low := INF
	var high := -INF
	for i in range(-4,5):
		for j in range(-4,5):
			var d := (dx*i+dz*j)*.25
			var y := ground(p+d)-d.x*sx-d.y*sz
			low = minf(low,y)
			high = maxf(high,y)
	if high-low>.16:
		return Transform3D(Basis.IDENTITY,Vector3.INF)
	# Sink the downhill edge two centimetres to keep the sill supported.
	return Transform3D(axes,Vector3(p.x+datum.x,low-.02,p.y+datum.y))


func home_pose(lot: Array) -> Transform3D:
	var half := Vector2(SIZE.x,SIZE.z)*.55
	if lot[4]==90:
		half = Vector2(half.y,half.x)
	return pose(lot[2],lot[3],lot[4],half)


# No generic slot lookup, municipal shell, fallback mesh or borrowed collider.
# A tag in the catalog does not imply that its fitted house is installed.
static func house_spec(resolver, code: String) -> Dictionary:
	if not SOURCES.has(code):
		return {}
	var ref: Dictionary = resolver.references.get(code,{})
	if ref.get("provider_id")!=SOURCES[code] or ref.get("kind")!="building":
		return {}
	if ref.get("size")!=[SIZE.x,SIZE.y,SIZE.z]:
		return {}
	var role: String = "suburbs."+MODELS[code].get_file().get_basename()
	var spec: Dictionary = resolver.spec(role,SIZE,Color.GRAY,"Taylor")
	spec.ls_tag = code
	spec.mesh_path = MODELS[code]
	spec.fit_sha256 = SHA256[code]
	spec.collision = "none"
	return spec


static func candidates(resolver) -> Dictionary:
	var models := {}
	for code: String in SOURCES:
		var spec := house_spec(resolver,code)
		if spec.is_empty() or not resolver.mounted.has(spec.mesh_path):
			return {}
		if resolver.lookup(spec)!=spec.mesh_path or not ResourceLoader.exists(spec.mesh_path,"PackedScene"):
			return {}
		models[code] = spec
	return models


static func approved(models: Dictionary) -> bool:
	for spec: Dictionary in models.values():
		if not current_import(spec.mesh_path,spec.fit_sha256):
			return false
	return models.size()==SOURCES.size()


# Check both the approved file and the Godot remap. The importer's own MD5
# stamp detects an old native cache left over after a GLB was replaced.
static func current_import(path: String, sha: String) -> bool:
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=sha:
		return false
	var side := ConfigFile.new()
	if side.load(path+".import")!=OK or side.get_value("deps","source_file","")!=path:
		return false
	var dest: String = side.get_value("remap","path","")
	if dest!="res://.godot/imported/"+path.get_file()+"-"+path.md5_text()+".scn":
		return false
	var uid := ResourceUID.text_to_id(side.get_value("remap","uid",""))
	if uid==ResourceUID.INVALID_ID or (ResourceUID.has_id(uid) and ResourceUID.get_id_path(uid)!=path):
		return false
	if side.get_value("remap","type","")!="PackedScene" or side.get_value("deps","dest_files",[])!=[dest]:
		return false
	var stamp := dest.get_basename()+".md5"
	if not FileAccess.file_exists(stamp) or not FileAccess.file_exists(dest):
		return false
	var checks := FileAccess.get_file_as_string(stamp).replace("\r","").split("\n")
	return ('source_md5="%s"'%FileAccess.get_md5(path)) in checks and ('dest_md5="%s"'%FileAccess.get_md5(dest)) in checks
