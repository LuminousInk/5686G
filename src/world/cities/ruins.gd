extends RefCounted

const Shopfront = preload("res://world/cities/shopfront.gd")
const Parts = preload("res://world/cities/city_parts.gd")
const Plan = preload("res://world/cities/plan.gd")
# Named corners have a specific building. The rest draw from a district's
# stock by parcel seed. Changing the camera or streaming order has no effect.
const CORNERS := {
	Vector2i(-125,3367):"municipal_04",Vector2i(244,3347):"tower_1",
	Vector2i(-117,3298):"drygoods",Vector2i(320,3740):"exchange",
	Vector2i(-180,-2071):"breaker",Vector2i(-7,-2060):"tower_5",
	Vector2i(79,-2104):"shelter",Vector2i(-362,-2010):"municipal_12",
	Vector2i(-1033,-6342):"tower_6",Vector2i(-1423,-6213):"tower_2",
	Vector2i(-1177,-6276):"exchange",Vector2i(-2606,-5799):"municipal_09",
	Vector2i(-2677,-5857):"redoubt",Vector2i(-925,7215):"municipal_06",
	Vector2i(-958,7241):"municipal_02",Vector2i(-911,7181):"tower_4",
	Vector2i(-1361,6829):"tower_3"
}
const BLOCKS := {
	"dfw":[2,3,4,6,8,9,10,13,14],
	"waco":[1,3,5,7,8,11,12,13,15],
	"austin":[1,2,4,6,8,10,12,14],
	"antone":[1,2,5,6,7,9,11,12,13,15]
}
const TONES := {
	"dfw":Color(.72,.715,.67),"waco":Color(.85,.77,.68),
	"austin":Color(.82,.775,.71),"antone":Color(.96,.83,.71)
}
var profile
var available := false
var cache := {}
var front := preload("res://world/cities/kerb.gd").new()


func setup(relief) -> void:
	profile = relief
	available = Parts.ready()


func select(id: String,lot: Array) -> String:
	if not available or not lot[4] or Plan.CROWNS.has(lot[0]):
		return ""
	if CORNERS.has(lot[0]):
		return CORNERS[lot[0]]
	var n: int = lot[3]
	var roll := n%100
	var height: float = lot[2].y
	# Taller surviving cores and shell fragments stay in the skyline.
	if height>=61. or roll>70:
		return ""
	var low := height<19.
	if height>=28. and roll<(19 if id=="dfw" else 9):
		return "exchange"
	if roll<16 and low:
		return "shelter" if id=="waco" or (n>>9)%3==0 else "drygoods"
	if roll<(29 if id in ["waco","antone"] else 37):
		return "tower_%d"%(1+(n>>14)%6)
	if id=="waco" and roll<39:
		return "shelter" if (n>>20)%2 else "drygoods"
	var mix: Array = BLOCKS[id]
	return "municipal_%02d"%mix[(n>>12)%mix.size()]


func grade(job: Dictionary,local: Vector3) -> float:
	var offset: Vector3 = job.body.position+profile.depot
	var at := offset+local
	return profile.grade(at.x,at.z,cache)-offset.y


func scale_for(key: String,parcel: Vector3,span: Vector3,n: int) -> float:
	var fit := minf((parcel.x+.67)/span.x,(parcel.z+.67)/span.z)
	var spread := .89+.12*float((n>>11)%43)/42.
	if key=="exchange":
		return minf(fit,.213)*spread
	if key=="redoubt" or key=="breaker":
		return fit*1.03
	if key=="shelter":
		return minf(fit,1.09)*spread
	if key=="drygoods":
		return minf(fit,1.68)*spread
	if key.begins_with("tower_"):
		return minf(fit,1.415)*spread
	return minf(fit,1.14)*spread


func foundation(host,job: Dictionary,centre: Vector3,span: Vector3,n: int,has_entrance: bool) -> Vector3:
	# Survey all four corners in local lot space. The retaining wall is taller
	# on the low side. Limit the lift on a steep parcel to leave a buried ruin.
	var at: Vector3 = centre
	var low := centre.y
	var high := centre.y
	for sx: float in [-.49,.49]:
		for sz: float in [-.49,.49]:
			var h := grade(job,centre+host.bearing*Vector3(span.x*sx,0,span.z*sz))
			low = minf(low,h)
			high = maxf(high,h)
	at.y += .092+minf(1.61,(high-centre.y)*.81)
	var depth := at.y-low+.55
	var wall := Color(.235,.204,.168,.51) if n&8 else Color(.28,.26,.235,.62)
	var dims := Vector3(span.x+.18,depth,span.z+.14)
	var heel := at-Vector3.UP*depth*.5
	host.box(job.batch,heel,dims,wall)
	host.solid(job.body,heel,dims)
	var cap := Vector3(span.x+.31,.139,span.z+.28)
	host.box(job.batch,at-Vector3.UP*.075,cap,Color(.36,.32,.27,.63))
	if has_entrance:
		return at
	var side := 1. if n&32 else -1.
	var landing := at+Vector3(0,0,side*(span.z*.5+.32))
	var street := grade(job,centre+host.bearing*(landing-centre))
	var rise := landing.y-street
	if rise>.23:
		var count := clampi(ceili(rise/.188),2,8)
		for j in count:
			var tread := landing+Vector3((float(n%7)-3.)*.19,-.18*(j+1)+.04,side*.317*j)
			var block := Vector3(minf(3.62,span.x*.63),.26,.37)
			host.box(job.batch,tread,block,Color(.286,.251,.21,.62),.004*(j-2))
			host.solid(job.body,tread,block)
	return at


func install(host,job: Dictionary,id: String,lot: Array) -> bool:
	var key := select(id,lot)
	if key.is_empty() or not Parts.acquire(key):
		return false
	var n: int = lot[3]
	var dims := Parts.dimensions(key)
	var k := scale_for(key,lot[2],dims,n)
	var span := dims*k
	var foot := foundation(host,job,host.pivot,span,n,Shopfront.STORES.has(lot[0]))
	var turn := 0. if CORNERS.has(lot[0]) or (n>>19)%2==0 else PI
	var rotation: Basis = host.bearing*Basis(Vector3.UP,turn)
	var tint: Color = TONES[id]
	tint = tint.lerp(Color(.79,.84,.87),float((n>>3)%7)*.065)
	if lot[7]:
		tint *= Color(.82,.86,.76)
	var offset := -.05
	if key=="breaker":
		offset = -k*2.92
	elif key=="redoubt":
		offset = -k*7.53
	Parts.add(job,key,Transform3D(rotation.scaled_local(Vector3.ONE*k),foot+Vector3.UP*offset),tint,true)
	if Shopfront.STORES.has(lot[0]):
		Shopfront.new().fit(self,job,lot[0],foot,span,rotation)
	return true
