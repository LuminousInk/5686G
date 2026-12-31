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
# The reference envelope is the reservation. Never stretch a partial ruin
# to the height of the original house. Check actual metric bounds and faces.
const FIT := {
	EMPTY:[Vector3(7.28,2.34,10),9168],
	CABIN:[Vector3(7.311,4.5,9.038),7632],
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
	"ridge":[1.8,[[78,7],[78,-2],[84,-5],[84,-108],[54,-108]]]
}
var stream
var datum: Vector2
var cache := {}


func _init(sectors) -> void:
	stream = sectors
	datum = stream.centers.wattz


# Sample the same NW–SE triangle as Terrain3D and forecourts/pavement.gd.
# The travel planner's interpolated grade uses the other diagonal.
func ground(p: Vector2) -> float:
	var a := ((p+datum)/8.).floor()*8.-datum
	var uv := (p-a)/8.
	var k := a + (Vector2(8,0) if uv.x>uv.y else Vector2(0,8))
	var nw: float = stream.location("wattz",[a.x,0,a.y],cache).y
	var se: float = stream.location("wattz",[a.x+8,0,a.y+8],cache).y
	var mid: float = stream.location("wattz",[k.x,0,k.y],cache).y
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
	var spec: Dictionary = resolver.spec("landmark.taylor_house",SIZE,Color.GRAY,"Taylor")
	spec.ls_tag = code
	spec.mesh_path = "res://assets/archive/"+code+".glb"
	spec.collision = "none"
	return spec


static func available(resolver) -> Dictionary:
	var models := {}
	for code: String in SOURCES:
		var spec := house_spec(resolver,code)
		if spec.is_empty() or resolver.reference_paths.get(code,"")!=spec.mesh_path:
			return {}
		if resolver.lookup(spec)!=spec.mesh_path or not ResourceLoader.exists(spec.mesh_path,"PackedScene"):
			return {}
		# Do not accept a stale cached remap alone.
		if not FileAccess.file_exists(spec.mesh_path) or not FileAccess.file_exists(spec.mesh_path+".import"):
			return {}
		var side := ConfigFile.new()
		if side.load(spec.mesh_path+".import")!=OK or side.get_value("deps","source_file","")!=spec.mesh_path:
			return {}
		models[code] = spec
	return models
