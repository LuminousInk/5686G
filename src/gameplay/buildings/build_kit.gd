class_name BuildKit
extends RefCounted

# Shapes a building out of plain parts and hands back a few merged meshes. Metres, front towards +Z, y is the underside.
# One shader paints everything solid, so a finished building is a handful of draws whatever it is made of.
enum {PAINT,RUST,WOOD,BRICK,STONE,CLOTH,DULL,GLOW,LEAF,PLASTER,ZINC,WATER}
const FINISH := {
	"rust":[RUST,"8a6248"],"iron":[RUST,"6d665e"],"steel":[PAINT,"85857f"],"dark":[PAINT,"2c2a28"],"zinc":[ZINC,"b4b2a8"],"oldzinc":[ZINC,"9a7a5e"],
	"wood":[WOOD,"8a6a48"],"grey":[WOOD,"8d8272"],"tie":[WOOD,"4b3a2c"],"pale":[WOOD,"c2a67c"],"white":[PAINT,"d9d3c4"],
	"brick":[BRICK,"b0705a"],"stone":[STONE,"cbb893"],"slab":[STONE,"a39c90"],"plaster":[PLASTER,"d8cbb0"],"clay":[PLASTER,"a9583c"],
	"canvas":[CLOTH,"cfc6b0"],"burlap":[CLOTH,"a08a62"],"sack":[CLOTH,"b3a07c"],"rubber":[DULL,"232120"],"soil":[DULL,"4a3626"],"soot":[DULL,"15120f"],"coal":[DULL,"1c1b1c"],
	"bone":[DULL,"cfc2a4"],"brass":[RUST,"c29848"],"copper":[RUST,"b06a40"],"yellow":[PAINT,"d6a22a"],"red":[PAINT,"8e2f24"],"green":[PAINT,"4f6b46"],
	"teal":[PAINT,"3f7270"],"oxide":[PAINT,"7f4030"],"ochre":[PAINT,"b8873a"],"blue":[PAINT,"4b6480"],
	"leaf":[LEAF,"5d7a3a"],"redleaf":[LEAF,"8f2733"],"straw":[LEAF,"b89a5a"],"water":[WATER,"3f7f86"],
	"glow":[GLOW,"ffbf6e"],"cold":[GLOW,"cfe6ff"],"ember":[GLOW,"ff5a1c"],"alarm":[GLOW,"ff3020"],"screen":[GLOW,"6fe08a"]}
const WAVE := .16

class Chunk:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var order := PackedInt32Array()

var chunks := {}
var solids := []
var lamps := []
var dice := RandomNumberGenerator.new()
var pose := Transform3D.IDENTITY
var stack: Array[Transform3D] = []
var inks := {}
var made := 1
var tier := 1
var bevelled := BuildBevel.wanted()


func _init(faction: Dictionary, seed_text: String, level: int) -> void:
	dice.seed = hash(seed_text)
	tier = level
	for row in FINISH:
		inks[row] = [FINISH[row][0],Color(FINISH[row][1]).srgb_to_linear()]
	for tone in ["main","trim"]:
		var ink := Color(faction[tone]).srgb_to_linear()
		inks[tone] = [PAINT,ink]
		inks[tone+"_cloth"] = [CLOTH,ink]
		inks[tone+"_wood"] = [WOOD,ink]
		inks[tone+"_glow"] = [GLOW,ink]


# What follows belongs to this tier; only the newest work goes up piece by piece.
func since(level: int) -> bool:
	made = level
	return tier>=level


func push(x: float, y: float, z: float, yaw := 0.0, tilt := 0.0, roll := 0.0) -> void:
	stack.append(pose)
	pose = pose*Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt),deg_to_rad(yaw),deg_to_rad(roll))),Vector3(x,y,z))


func pop() -> void:
	pose = stack.pop_back()


func roll(low: float, high: float) -> float:
	return dice.randf_range(low,high)


func bucket(kind: String, high: float) -> Chunk:
	var key := [kind,made if made==tier else 0,(0 if high<1.0 else 1 if high<2.8 else 2) if made==tier else 0]
	if not chunks.has(key):
		chunks[key] = Chunk.new()
	return chunks[key]


func face(c: Chunk, a: Vector3, b: Vector3, d: Vector3, e: Vector3, n: Vector3, w: float, h: float, ink: Color, tag: Vector2) -> void:
	var at := c.pos.size()
	c.pos.append(a); c.pos.append(b); c.pos.append(d); c.pos.append(e)
	c.uv.append(Vector2(0,0)); c.uv.append(Vector2(w,0)); c.uv.append(Vector2(w,h)); c.uv.append(Vector2(0,h))
	for i in 4:
		c.nor.append(n)
		c.uv2.append(tag)
		c.col.append(ink)
	for i: int in [0,2,1,0,3,2]:
		c.order.append(at+i)


func shade(fin: String) -> Color:
	return inks[fin][1]*roll(.84,1.1)


func box(fin: String, x: float, y: float, z: float, w: float, h: float, d: float, yaw := 0.0, tilt := 0.0, lean := 0.0) -> void:
	var turn := Basis.IDENTITY if yaw==0 and tilt==0 and lean==0 else Basis.from_euler(Vector3(deg_to_rad(tilt),deg_to_rad(yaw),deg_to_rad(lean)))
	block(fin,Transform3D(turn,Vector3(x,y+h*.5,z)),Vector3(w,h,d))


# The grain of every face runs along the longest side.
func block(fin: String, spot: Transform3D, size: Vector3) -> void:
	var t := pose*spot
	var c := bucket("glass" if fin=="glass" else "solid",t.origin.y)
	var ink := Color.WHITE if fin=="glass" else shade(fin)
	var tag := Vector2(0 if fin=="glass" else inks[fin][0],dice.randf())
	var half := size*.5
	var trim := BuildBevel.cut(size) if bevelled and fin!="glass" else 0.0
	var first := c.pos.size()
	var laid := []
	for axis in 3:
		var u := (axis+1)%3
		var v := (axis+2)%3
		if size[u]<size[v]:
			var keep := u
			u = v
			v = keep
		var n := t.basis[axis]
		var a := t.basis[u]*(half[u]-trim)
		var b := t.basis[v]*(half[v]-trim)
		laid.append([u,v,1])
		if n.dot(a.cross(b))<0:
			b = -b
			laid[axis][2] = -1
		for side: float in [1.0,-1.0]:
			var mid := t.origin+n*half[axis]*side
			var far := b*side
			face(c,mid-a-far,mid+a-far,mid+a+far,mid-a+far,n*side,size[u]-trim*2,size[v]-trim*2,ink,tag)
	if trim>0:
		BuildBevel.close(c,first,laid)


# A member between two points, square in section unless told otherwise.
func beam(fin: String, from: Vector3, to: Vector3, wide: float, deep := 0.0) -> void:
	var way := to-from
	var along := way.normalized()
	var side := along.cross(Vector3.RIGHT if absf(along.y)>.95 else Vector3.UP).normalized()
	block(fin,Transform3D(Basis(along,side,along.cross(side)),(from+to)*.5),Vector3(way.length(),wide,deep if deep else wide))


func tube(fin: String, from: Vector3, to: Vector3, r: float, r2 := -1.0, sides := 10, caps := true) -> void:
	if r2<0:
		r2 = r
	var a := pose*from
	var b := pose*to
	var c := bucket("glass" if fin=="glass" else "solid",(a.y+b.y)*.5)
	var ink := Color.WHITE if fin=="glass" else shade(fin)
	var tag := Vector2(0 if fin=="glass" else inks[fin][0],dice.randf())
	var way := (b-a).normalized()
	var side := way.cross(Vector3.RIGHT if absf(way.y)>.95 else Vector3.UP).normalized()
	var up := side.cross(way)
	var long := a.distance_to(b)
	var first := c.pos.size()
	for i in sides+1:
		var angle := TAU*i/sides
		var out := side*cos(angle)+up*sin(angle)
		for end in 2:
			c.pos.append((b+out*r2) if end else (a+out*r))
			c.nor.append(out)
			c.uv.append(Vector2(long*end,angle*maxf(r,r2)))
			c.uv2.append(tag)
			c.col.append(ink)
	for i in sides:
		var n := first+i*2
		for k: int in [n,n+2,n+1,n+2,n+3,n+1]:
			c.order.append(k)
	if caps:
		for end in 2:
			var wide := r2 if end else r
			if wide<.012:
				continue
			var mid := b if end else a
			var hub := c.pos.size()
			var n := way if end else -way
			for i in sides+1:
				var angle := TAU*i/sides
				var flat := Vector2(cos(angle),sin(angle))*wide
				c.pos.append(mid if i==sides else mid+side*flat.x+up*flat.y)
				c.nor.append(n)
				c.uv.append(Vector2.ZERO if i==sides else flat)
				c.uv2.append(tag)
				c.col.append(ink)
			for i in sides:
				c.order.append(hub+sides)
				c.order.append(hub+(i+1-end)%sides)
				c.order.append(hub+(i+end)%sides)


func rod(fin: String, x: float, y: float, z: float, r: float, h: float, r2 := -1.0, sides := 12) -> void:
	tube(fin,Vector3(x,y,z),Vector3(x,y+h,z),r,r2,sides)


func ball(fin: String, at: Vector3, size: Vector3, rough := 0.0, rings := 7, sides := 12) -> void:
	var c := bucket("glass" if fin=="glass" else "solid",(pose*at).y)
	var ink := Color.WHITE if fin=="glass" else shade(fin)
	var tag := Vector2(0 if fin=="glass" else inks[fin][0],dice.randf())
	var first := c.pos.size()
	for j in rings+1:
		var up := PI*j/rings
		for i in sides+1:
			var angle := TAU*(i%sides)/sides
			var out := Vector3(sin(up)*cos(angle),cos(up),sin(up)*sin(angle))
			var bump := 1.0+rough*sin(i%sides*2.7+j*1.9+tag.y*9)
			c.pos.append(pose*(at+out*size*.5*bump))
			c.nor.append((pose.basis*(out/size)).normalized())
			c.uv.append(Vector2(angle*size.x*.5,up*size.y*.5))
			c.uv2.append(tag)
			c.col.append(ink)
	for j in rings:
		for i in sides:
			var n := first+j*(sides+1)+i
			for k: int in [n,n+sides+1,n+1,n+1,n+sides+1,n+sides+2]:
				c.order.append(k)


# One corrugated sheet from a corner: ribs run along v.
func sheet(fin: String, from: Vector3, u: Vector3, v: Vector3) -> void:
	var a := pose*from
	var across := pose.basis*u
	var down := pose.basis*v
	var c := bucket("solid",a.y+down.y*.5+across.y*.5)
	var ink := shade(fin)
	var tag := Vector2(inks[fin][0],dice.randf())
	var side := across.normalized()
	var n := across.cross(down).normalized()
	var wide := across.length()
	var long := down.length()
	var steps := maxi(4,roundi(wide/WAVE*4))
	var first := c.pos.size()
	for i in steps+1:
		var phase := i%4
		var lift: float = [0.0,.02,0.0,-.02][phase]
		var tip: float = [-.75,0.0,.75,0.0][phase]
		var spot := a+across*i/steps+n*lift
		var out := (n+side*tip).normalized()
		for end in 2:
			c.pos.append(spot+down*end)
			c.nor.append(out)
			c.uv.append(Vector2(long*end,wide*i/steps))
			c.uv2.append(tag)
			c.col.append(ink)
	for i in steps:
		var k := first+i*2
		for m: int in [k,k+1,k+2,k+2,k+1,k+3]:
			c.order.append(m)


# A loose flat shape: cloth, a gable end, a pennant. Corners run round in order.
func leaf(fin: String, points: Array) -> void:
	var c := bucket("glass" if fin=="glass" else "solid",(pose*points[0]).y)
	var ink := Color.WHITE if fin=="glass" else shade(fin)
	var tag := Vector2(0 if fin=="glass" else inks[fin][0],dice.randf())
	var spots := points.map(func(p): return pose*p)
	var n: Vector3 = (spots[1]-spots[0]).cross(spots[2]-spots[0]).normalized()
	var u: Vector3 = (spots[1]-spots[0]).normalized()
	var v := n.cross(u)
	var first := c.pos.size()
	for p in spots:
		c.pos.append(p)
		c.nor.append(n)
		c.uv.append(Vector2((p-spots[0]).dot(u),(p-spots[0]).dot(v)))
		c.uv2.append(tag)
		c.col.append(ink)
	for i in range(1,points.size()-1):
		for k: int in [first,first+i+1,first+i]:
			c.order.append(k)


func mark(x: float, y: float, z: float, w: float, yaw := 0.0, tilt := 0.0) -> void:
	var t := pose*Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt),deg_to_rad(yaw),0)),Vector3(x,y,z))
	var c := bucket("mark",t.origin.y)
	var a := t.basis.x*w*.5
	var b := t.basis.y*w/3
	face(c,t.origin-a-b,t.origin+a-b,t.origin+a+b,t.origin-a+b,t.basis.z,1,-1,Color.WHITE,Vector2.ZERO)


# Cut letters, standing slightly proud. x, y is the middle of the line.
func words(fin: String, text: String, x: float, y: float, z: float, high: float, yaw := 0.0, most := 99.0) -> void:
	var shape := TextMesh.new()
	shape.text = text
	shape.font = HudArt.font()
	shape.font_size = 32
	shape.pixel_size = high/23
	shape.depth = .02
	shape.curve_step = 4
	var data := shape.get_mesh_arrays()
	if data.is_empty() or data[0]==null or data[0].is_empty():
		return
	var fit := minf(1,most/shape.get_aabb().size.x)
	var t := pose*Transform3D(Basis(Vector3.UP,deg_to_rad(yaw)).scaled_local(Vector3(fit,fit,1)),Vector3(x,y,z))
	var c := bucket("solid",t.origin.y)
	var first := c.pos.size()
	var ink := shade(fin)
	c.pos.append_array(t*(data[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	c.nor.append_array(Transform3D(t.basis,Vector3.ZERO)*(data[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	for p: Vector3 in data[Mesh.ARRAY_VERTEX]:
		c.uv.append(Vector2(p.x,p.y))
		c.uv2.append(Vector2(inks[fin][0],.5))
		c.col.append(ink)
	for n: int in data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] else range(data[Mesh.ARRAY_VERTEX].size()):
		c.order.append(first+n)


# Something to bump into. Given like box().
func solid(x: float, y: float, z: float, w: float, h: float, d: float, yaw := 0.0, tilt := 0.0) -> void:
	solids.append([pose*Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt),deg_to_rad(yaw),0)),Vector3(x,y+h*.5,z)),Vector3(w,h,d)])


func light(x: float, y: float, z: float, tone: String, power := 1.0, reach := 6.0) -> void:
	lamps.append([pose*Vector3(x,y,z),Color(tone),power,reach])
