extends RefCounted

# Shared prototypes. The same grove casts broken shadows at noon and reads
# as a tangle of bare branches against the low evening sun.
static var variants := {}
static var surface: StandardMaterial3D
var rng := RandomNumberGenerator.new()
var st := SurfaceTool.new()


static func material() -> Material:
	if not surface:
		surface = StandardMaterial3D.new()
		surface.vertex_color_use_as_albedo = true
		surface.vertex_color_is_srgb = true
		surface.roughness = .97
		surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	return surface


func mesh(id: int) -> ArrayMesh:
	if variants.has(id):
		return variants[id]
	rng.seed = 21652+id*11
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		0: yucca()
		1: bluestem()
		2,3,4:
			var tip := Vector3(rng.randf_range(-.25,.17),.51,.06)
			tree(Vector3.DOWN*.14,tip,.068,3 if id!=4 else 2)
		6: agave()
		7,8: foxtail(id==8)
		9,10: brush(id==9)
		_: sage()
	var item := st.commit()
	variants[id] = item
	return item


func face(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	st.set_normal((c-a).cross(b-a).normalized())
	st.set_color(tint)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func branch(p: Vector3,q: Vector3,r: float,color: Color) -> void:
	var axis := p.direction_to(q)
	var u := axis.cross(Vector3.RIGHT if absf(axis.x)<.9 else Vector3.BACK).normalized()*r
	for i in 4:
		var v := u.rotated(axis,PI*.5)
		face(p+u,p+v,q+u*.55,color)
		face(p+v,q+v*.55,q+u*.55,color)
		u = v


func tree(p: Vector3,q: Vector3,r: float,depth: int) -> void:
	branch(p,q,r,Color("564233")*rng.randf_range(.76,1.12))
	if depth==0:
		return
	var start := rng.randf()*TAU
	for j in (3 if depth>1 else 2):
		var radial := Vector3.RIGHT.rotated(Vector3.UP,start+j*2.21)
		var up := rng.randf_range(-.34,.79) if depth==1 else rng.randf_range(.22,.98)
		var arm := (radial+Vector3.UP*up+p.direction_to(q)*.76).normalized()
		var foot := p.lerp(q,1. if j==0 else rng.randf_range(.49,.88))
		var len_arm := rng.randf_range(.18,.29)*pow(1.49,depth-2)
		tree(foot,foot+arm*len_arm,r*.58,depth-1)


func bluestem() -> void:
	for i in 36:
		var radial := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var p := radial*rng.randf_range(.02,.44)-Vector3.UP*.08
		var q := p+radial*rng.randf_range(.12,.51)+Vector3.UP*rng.randf_range(.29,.89)
		var width := radial.cross(Vector3.UP)*rng.randf_range(.029,.063)
		face(p-width,p+width,q,Color("af9054")*rng.randf_range(.56,1.18))


func sage() -> void:
	for i in 13:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var q := dir*rng.randf_range(.28,.74)+Vector3.UP*rng.randf_range(.27,.77)
		var w := dir.cross(Vector3.UP)*.054
		face(-w-Vector3.UP*.09,w-Vector3.UP*.09,q,Color("70543a"))
		for j in 5:
			var p := q*(.45+j*.1)
			var leaf := w*(1 if j%2==0 else -1)
			var top := p+leaf*3+Vector3.UP*.19+dir*.18
			var tint := Color("847e57").lerp(Color("b3ae70"),rng.randf_range(0,.85))
			face(p-leaf,p+leaf,top,tint)
			face(p-dir*.068,p+dir*.074,top,tint)


func yucca() -> void:
	for i in 35:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var right := dir.cross(Vector3.UP)
		var h := rng.randf_range(.4,1.14)
		var p := dir*.12-Vector3.UP*.08
		var end := dir*(1.45-h)+Vector3.UP*h
		var mid := p.lerp(end,.46)+Vector3.UP*.14
		var w := right*rng.randf_range(.041,.075)
		var tint := Color("6e743b").lerp(Color("b49a54"),rng.randf())
		face(p-w*.56,p+w*.56,mid+w,tint*.61)
		face(p-w*.56,mid+w,mid-w,tint*.61)
		face(mid-w,mid+w,end,tint)
	branch(Vector3.ZERO,Vector3.UP*1.74,.028,Color("906538"))
	for i in 13:
		var p := Vector3.UP*(1.18+i*.043)
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		face(p,p+dir*.14,p+dir*.1+Vector3.UP*.19,Color("c1a374"))


# The close shoulder gets bent blades, folded leaves, dry seed heads and
# blue-green saltbush. Their outline holds up as the eye passes the plants.
func foxtail(dry: bool) -> void:
	for i in 66:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var spread := rng.randf_range(.09,.74)
		var p := axis*rng.randf_range(.03,.34)-Vector3.UP*.07
		var h := rng.randf_range(.35,.86)*(1.-.51*spread)
		var tip := p+axis*spread+Vector3.UP*h
		var w := axis.cross(Vector3.UP)*rng.randf_range(.009,.018)
		var arc := p.lerp(tip,.52)+Vector3.UP*spread*.33
		var color := Color("ad7646" if dry else "aba160").lerp(Color("d7bf82"),rng.randf())
		face(p-w,p+w,arc+w*.81,color*.68)
		face(p-w,arc+w*.81,arc-w*.81,color*.82)
		face(arc-w*.81,arc+w*.81,tip,color)
		if i%8==0:
			var stem := p+axis*spread*.68+Vector3.UP*(h+.27)
			face(p-w,p+w,stem,color*.81)
			var tuft := (stem-p)*.142
			face(stem-tuft,stem+w*1.74,stem+tuft,color*1.11)
			face(stem-tuft,stem-axis*.031,stem+tuft,color)


func agave() -> void:
	for i in 49:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var side := dir.cross(Vector3.UP)
		var h := rng.randf_range(.06,1.17)
		var reach := rng.randf_range(.69,1.12)*(1.23-h*.87)
		var p := dir*.06-Vector3.UP*.058
		var bend := p+dir*reach*.42+Vector3.UP*(.28+.41*h)
		var tip := p+dir*reach+Vector3.UP*h+side*rng.randf_range(-.1,.1)
		var fold := bend+dir*.036-Vector3.UP*.041
		var w := side*rng.randf_range(.037,.069)
		var color := Color("9e693a") if h<.38 else Color("717744").lerp(Color("a19756"),rng.randf())
		for s: float in [-1.,1.]:
			var tint := color*(1. if s>0 else .72)
			var edge := bend+w*s
			face(p,p+w*s*.57,edge,tint*.55)
			face(p,edge,fold,tint*.78)
			face(fold,edge,tip,tint)
	branch(Vector3.ZERO,Vector3(.06,1.66,0.),.019,Color("704634"))
	for j in 16:
		var p := Vector3(.053,1.14+j*.031,0.)
		var v := Vector3.RIGHT.rotated(Vector3.UP,j*2.4)
		var stem := p+v*(.186-j*.009)+Vector3.UP*.084
		var w := v.cross(Vector3.UP)*.024
		face(p-w,p+w,stem,Color("8c663f"))
		face(stem-w,stem+w,stem+Vector3.UP*.083,Color("ddbb77"))


func brush(pale: bool) -> void:
	for i in 13:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var side := axis.cross(Vector3.UP)
		var p := axis*.08-Vector3.UP*.088
		var reach := rng.randf_range(.16,.65)
		var tip := axis*reach+Vector3.UP*rng.randf_range(.38,.78)
		var color := Color("91673c") if pale else Color("737557")
		branch(p,tip,.014,Color("61432d"))
		for j in 3:
			var base := p.lerp(tip,.42+.161*j)
			var end := base+side*(.15 if j%2==0 else -.15)+axis*.09+Vector3.UP*.21
			face(base-side*.012,base+side*.012,end,Color("705137"))
			for k in 4:
				var v := axis.rotated(Vector3.UP,k*2.3+j*.69)
				var w := v.cross(Vector3.UP)*rng.randf_range(.017,.034)
				var a := base.lerp(end,.47+.134*k)
				var b := a+v*.12+Vector3.UP*rng.randf_range(.041,.139)
				var tint := color.lerp(Color("cbbb86"),rng.randf_range(.04,.92))
				face(a,b+w,b-w,tint)
				face(b-w,b+w,b+v*.048+Vector3.UP*.031,tint*1.17)
