extends RefCounted

# Survey chainages are horizontal metres. The mesh's x axis follows traffic.
# 1.80x gives two 3.8 m lanes on the upper deck. Each segment is fitted
# between successive road levels so the wheel surfaces meet on the pitch.
const SPAN := 14.
const COMMERCE := Vector2(-1228,7448)
const COUNT := 48
const TOP := 8.25
const WEST := -4.53
const EAST := -4.53
const STACK := Vector2(-885,7448)
const NORTH := Vector2(.07478995,.99719931)
const PITCH := 14.4
const HEIGHT := 18.88
const LENGTH := {"double":7.795,"pier":7.784,"shear":7.79,"west_end":6.923,"east_end":6.14}
const PIERS := [5,8,11,14,17,20,23,26,29,31,34,37,40,42]
const EXPRESS_PIERS := [-19,-16,-13,1,4,7,10,12,14,16,19,22,25]
const SPUR := Vector2(1.,.28)
const STRIKE := Vector2(-942,7142)
var city


static func commerce_y(k: float) -> float:
	return lerpf(EAST,lerpf(WEST,TOP,smoothstep(0.,12.,k)),1.-smoothstep(36.,48.,k))


static func express(k: float) -> Vector2:
	return STACK+NORTH*((k-15.5)*PITCH)


func elevated(k: float) -> float:
	if k<0.:
		var foot := express(-24.)
		return lerpf(city.grade(foot.x,foot.y)-.05,19.,smoothstep(-24.,-12.,k))
	var end := express(31.)
	var surface := lerpf(10.,HEIGHT,smoothstep(0.,11.,k))
	return lerpf(surface,city.grade(end.x,end.y)-.05,smoothstep(16.5,31.,k))


func link(id: String, key: String, start: Vector2, finish: Vector2, a: float, b: float) -> void:
	var mid := (start+finish)*.5
	var span := finish-start
	var axis := Basis(Vector3.UP,-span.angle())*Basis(Vector3.BACK,atan2(b-a,span.length()))
	var length := Vector2(span.length(),b-a).length()
	# A very small lap closes float seams between the two original modules.
	var scale: float = (length+.017)/LENGTH[key]
	city.place(id,key,Transform3D(axis.scaled(Vector3.ONE*scale),Vector3(mid.x,(a+b)*.5,mid.y)))


func install(owner) -> void:
	city = owner
	for i in COUNT:
		var key := "pier" if i in PIERS else "double"
		var start := COMMERCE+Vector2.RIGHT*(i*SPAN)
		link("Commerce",key,start,start+Vector2.RIGHT*SPAN,commerce_y(i),commerce_y(i+1))
	# The old upper roadway straddles Commerce. Its missing north spans
	# match the crater rim. Use opposite-handed ends with exposed reinforcement.
	for i in range(-24,31):
		if i>=-11 and i<1:
			continue
		var key := "pier" if i in EXPRESS_PIERS else "double"
		if i in [-14,2]:
			key = "shear"
		link("Upper35",key,express(i),express(i+1),elevated(i),elevated(i+1))
	# The original hanging end has a full-depth splice and a torn lower
	# carriageway. Measure from the splice rather than the centre of its box.
	hook("Upper35","fall",express(-11.),NORTH,elevated(-11.),1.84)
	hook("Upper35","fall",express(1.),-NORTH,elevated(1.),1.84)
	cutoff()
	west_loop()
	evacuation()
	city = null


func cutoff() -> void:
	# Diagonal distributor crossing the freight line and I-35, sheared in
	# two places. Retain open space below both the tracks and the through road.
	var ray := SPUR.normalized()
	for section in [[-18,-5],[4,17],[24,30]]:
		var first: int = section[0]
		var last: int = section[1]
		for i in range(first,last):
			var key := "pier" if i in [-17,-14,-11,-9,-6,5,8,11,14,25,28] else "double"
			if i==first and first==4:
				key = "east_end"
			if i==last-1 and last!=17:
				key = "west_end"
			if i in [-8,13,27]:
				key = "shear"
			var a := STRIKE+ray*(i*13.7)
			var b := STRIKE+ray*((i+1)*13.7)
			link("Distributor",key,a,b,height(i),height(i+1))


	hook("Distributor","fall",STRIKE+ray*(17*13.7),ray,height(17),1.74)
	hook("Distributor","fall",STRIKE+ray*(24*13.7),-ray,height(24),1.74)
	hook("Distributor","bend",STRIKE-ray*(18*13.7),-ray,height(-18),1.77)


# Offsets to the original square-cut ends, in model space after pivot correction.
# The far sides on all four of these models have exposed, torn reinforcement.
const SPLICE := {
	"fall":Vector2(-5.929,-.2895),"bend":Vector2(-10.49,3.695),
	"turn":Vector2(-11.38,-3.16),"buckled":Vector2(-11.128,-3.10)
}


func hook(block: String,key: String,edge: Vector2,dir: Vector2,y: float,scale: float) -> void:
	var basis := Basis(Vector3.UP,-dir.angle()).scaled(Vector3.ONE*scale)
	var joint: Vector2 = SPLICE[key]
	var at := Vector3(edge.x,y,edge.y)-basis*Vector3(joint.x+.012,0.,joint.y)
	city.place(block,key,Transform3D(basis,at))


func west_loop() -> void:
	# Fragments of the west belt turn across Commerce. Its middle was
	# carried away by the smaller western strike. Keep both bridge decks
	# above the Commerce parapets, with no bent in the lower right of way.
	var west := Vector2(-1102,7396.7)
	var high := 18.2
	hook("WestLoop","fall",west,Vector2.UP,high,1.84)
	for i in 6:
		var start := west+Vector2.DOWN*(i*14.65)
		link("WestLoop","pier" if i in [0,2,4] else "double",start,start+Vector2.DOWN*14.65,high,high)
	hook("WestLoop","bend",west+Vector2.DOWN*(6*14.65),Vector2.DOWN,high,1.87)
	# Severed Y. The trunks are supported on their own pair of piers.
	var bearing := Vector2(.72,.694).normalized()
	var toe := Vector2(-1074,7533)
	var scale := 1.7
	var center := toe+bearing*15.86*scale
	city.place("WestLoop","fork",Transform3D(Basis(Vector3.UP,-bearing.angle()).scaled(Vector3.ONE*scale),
		Vector3(center.x,10.3,center.y)))
	var north := Vector2(-1132,7288)
	var approach := Vector2(.44,.898).normalized()
	for i in 13:
		var start := north-approach*((13-i)*14.)
		var a := lerpf(-4.55,13.,smoothstep(0.,10.,i))
		var b := lerpf(-4.55,13.,smoothstep(0.,10.,i+1))
		link("WestLoop","pier" if i in [5,8,11] else "double",start,start+approach*14.,a,b)
	hook("WestLoop","turn",north,approach,13.,1.79)


func stranded(name: String,at: Vector2,bearing: Vector2,y: float,side: float,
		yaw := 0.,pitch := 0.,scale := 1.) -> void:
	var pt := at+Vector2(-bearing.y,bearing.x)*side
	var frame := Basis(Vector3.UP,-bearing.angle())*Basis(Vector3.BACK,pitch)
	frame *= Basis(Vector3.UP,deg_to_rad(yaw))
	var pose := Transform3D(frame.scaled(Vector3.ONE*scale),Vector3(pt.x,y-.035,pt.y))
	city.place("Flight",name,pose)


func evacuation() -> void:
	# Stalled northbound queue. Keep a walkable gap past the wrecks and
	# leave BOTH Commerce lanes open to the player's truck.
	for r in [
		["wreck",1.58,2.35,166.],["wagon",1.87,-2.18,-4.],["coach",3.15,2.36,178.],
		["husk",3.04,-2.08,5.],["tractor",4.67,2.3,4.],["sedan",6.3,2.17,184.],
		["wreck",7.65,-2.2,168.],["crusher",9.,2.4,-7.],["cityliner",12.4,-2.12,0.],
		["wagon",17.8,2.19,178.],["husk",-14.46,-2.13,2.],["wreck",-12.5,-2.04,8.]
	]:
		var k: float = r[1]
		var p := floorf(k)
		var pitch := atan2(elevated(p+1.)-elevated(p),PITCH)
		stranded(r[0],express(k),NORTH,lerpf(elevated(p),elevated(p+1.),k-p),r[2],r[3],pitch)
	var ray := SPUR.normalized()
	for r in [["tractor",7.2,2.2,183.],["wagon",10.8,-2.1,-4.],["wreck",11.6,-2.5,9.],
			["sedan",15.6,2.2,169.],["cityliner",-9.,-2.13,0.],["husk",-8.06,2.2,7.],
			["crusher",-6.16,-2.3,-7.],["wreck",26.6,-2.18,3.]]:
		var k: float = r[1]
		var p := floori(k)
		var pitch := atan2(height(p+1)-height(p),13.7)
		stranded(r[0],STRIKE+ray*k*13.7,ray,lerpf(height(p),height(p+1),k-p),r[2],r[3],pitch)
	for r in [["wagon",7416.,-2.13,8.],["sedan",7429.,2.32,-3.],["wreck",7438.,2.5,13.],
			["cab",7456.,-2.19,179.],["husk",7467.,-2.3,184.]]:
		stranded(r[0],Vector2(-1102,r[1]),Vector2.DOWN,18.2,r[2],r[3])


static func height(i: int) -> float:
	return 17.-12.*smoothstep(-5.,19.,i)-3.*smoothstep(24.,30.,i)
