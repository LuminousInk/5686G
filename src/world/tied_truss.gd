extends RefCounted

# The bridge seat is the road datum. Individual spans have separate pier caps,
# transverse bracing, weathered portal plates and a walkable strip on either side.
const Kit = preload("res://world/civic.gd")
const OXIDE := "814027"
const BROWN := "46332b"
const GREY := "70685e"
const BONE := "ad9882"
const GOLD := "cb9a42"
var kit := Kit.new()
var paint: String
var kind: int


func strut(a: Vector3,b: Vector3,w: float,h: float,tint: String,style := "steel") -> void:
	var axis := a.direction_to(b)
	var up := Vector3.RIGHT if absf(axis.y)>.96 else Vector3.UP
	kit.place(style,(a+b)*.5,Vector3(w,h,a.distance_to(b)+.042),tint,Basis.looking_at(axis,up))


func girder(a: Vector3,b: Vector3,width: float,tone: String) -> void:
	var web := Vector3.RIGHT*(width*.49)
	strut(a-web,b-web,.055,width,tone)
	strut(a+web,b+web,.055,width,tone)
	strut(a,b,width,.107,BROWN)


func peak(z: float) -> float:
	var bow := maxf(0,1.-z*z/4500.)
	return 6.8+bow*[3.2,6.4,4.7][kind]


func brace(z: float,side: float) -> void:
	var base := Vector3(side*7.71,.69,z)
	var cap := Vector3(base.x,peak(z),z)
	girder(base,cap,.49,paint)
	strut(cap-side*Vector3.RIGHT*2.04,cap-Vector3.UP*1.54,.201,.22,paint)
	for level: float in [.97,peak(z)-.28]:
		kit.place("steel",Vector3(base.x,level,z),Vector3(.62,1.02,.79),OXIDE)
		for dy: float in [-.34,0.,.34]:
			for dz: float in [-.278,.278]:
				kit.place("round",Vector3(side*8.029,level+dy,z+dz),Vector3.ONE*.107,BROWN)
	if z<60:
		var tip := Vector3(cap.x,peak(z+10.),z+10.)
		girder(cap,tip,.47,paint)
		if int(z/10.)%2==0:
			girder(base,tip,.292,OXIDE)
		else:
			girder(cap,base+Vector3.BACK*10.,.292,OXIDE)
		strut(base-Vector3.UP*.14,base+Vector3.BACK*10.-Vector3.UP*.14,.56,.72,GREY,"stone")
		for i in 5:
			var p := base+Vector3.BACK*(i*2.)
			strut(p,p+Vector3.UP*.71,.096,.091,BROWN)
		strut(base+Vector3.UP*.64,base+Vector3(0,.64,10),.14,.09,paint)
	if absf(z)==60.:
		for j in 5:
			var p := base+Vector3(0,.51+j*.24,signf(z)*.447)
			strut(p-Vector3.RIGHT*.311,p+Vector3.RIGHT*.311,.091,.26,GOLD if j%2 else BROWN)
		girder(cap,Vector3(cap.x,.31,z+signf(z)*9.8),.412,paint)


func crossbar(z: float) -> void:
	var end := Vector3(7.68,peak(z),z)
	var start := Vector3(-7.68,peak(z),z)
	for y in [0.,-.91]:
		strut(start+Vector3.UP*y,end+Vector3.UP*y,.31,.18,paint)
	for j in 12:
		var low := start.lerp(end,j/12.)
		var high := start.lerp(end,(j+1)/12.)
		strut(low-Vector3.UP*.91*(j%2),high-Vector3.UP*.91*(1-j%2),.091,.119,BROWN)
	if z<60.:
		for side in [-1,1]:
			strut(Vector3(side*7.74,peak(z),z),Vector3(-side*7.74,peak(z+10),z+10),.15,.115,paint)


func build(root: Node3D,center: Vector3,id: int) -> void:
	kind = id
	paint = ["7d493a","61362a","785746"][id]
	var portal := Node3D.new()
	portal.name = "RiverSpan"
	root.add_child(portal)
	portal.position = center
	for side in [-1.,1.]:
		for z in range(-60,61,10):
			brace(z,side)
		for j in range(3,8):
			var end := Vector3(side*j,-.82,-69.)
			strut(end,end+Vector3.BACK*138.,.29,.71,OXIDE)
		for z in range(-48,49,24):
			var base := Vector3(side*4.8,-1.17,z)
			kit.place("stone",base,Vector3(6.34,1.51,3.23),BONE)
			for y in [-.51,-1.22,-2.26]:
				kit.place("stone",base+Vector3.UP*y,Vector3(2.02,.18,2.95),GREY)
		var signboard := Vector3(0,peak(60.)-.17,side*60.29)
		kit.place("steel",signboard,Vector3(6.16,1.27,.143),"33433d")
		var title := Label3D.new()
		title.text = ["SAN MARCOS","BRAZOS","GUADALUPE"][id]+"   RIVER"
		title.font_size = 71
		title.pixel_size = .008
		title.outline_size = 2
		title.modulate = Color("dec9aa")
		title.position = signboard+Vector3.BACK*side*.081
		title.rotation.y = PI if side<0 else 0.
		title.visibility_range_end = 147.
		portal.add_child(title)
	for z in range(-60,61,10):
		crossbar(z)
	kit.publish(portal,"truss",Vector3(15,16,140))
