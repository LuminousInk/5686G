extends RefCounted

# Local +Z faces the Exchange Avenue approach. The existing slot owns collision.
const IVORY := "e8c898"
const IRON := "49362d"
const OXIDE := "993c24"
const DARK := "242325"
const BRASS := "b87b43"
const RED := "c44a35"
const LIGHT := "ffd887"
const FAMILIES := {"Mireles":"75ffc9","Harkins":"7ae6ff","Navarro":"ff7751"}
var kit
var joints := {}
var edges := {}


func build(builder, kind: String, size: Vector3, title: String) -> void:
	kit = builder
	match kind:
		"reunion_tower": shafts()
		"shattered_crown": globe()
		"stockyards_arch": pillar()
		"neon_sign":
			if title=="Stockyards":
				gateway()
			else:
				neon(size,title)
		_:
			if kind.ends_with("_wall"):
				wall(size)
			else:
				stall(size,kind)


func piece(pos: Vector3, size: Vector3, color: String, style := "stone", basis := Basis.IDENTITY) -> void:
	kit.place(style,pos,size,color,basis)


func beam(a: Vector3, b: Vector3, width: float, color := IRON, style := "stone") -> void:
	var aim := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	piece((a+b)*.5,Vector3(width,a.distance_to(b)+width*.44,width),color,style,aim)


func drum(x: float, y: float, z: float, width: float, height: float, color: String) -> void:
	piece(Vector3(x,y,z),Vector3(width,height,width),color,"drum")


func shafts() -> void:
	drum(0,42,0,6.8,89,DARK)
	for j in 3:
		var axis := Basis(Vector3.UP,TAU*j/3.+.24)
		var p := axis*Vector3.BACK*5.25
		drum(p.x,41,p.z,4.5,86,"8b8472")
		for i in 9:
			drum(p.x,3+i*9,p.z,4.64,.25,IRON)
			piece(p+axis*Vector3(0,7.5+i*9,2.2),Vector3(.74,8.88,.18),DARK,"stone",axis)
			if i%3==2:
				piece(p+axis*Vector3(0,7.5+i*9,2.32),Vector3(.27,6,.08),LIGHT,"lamp",axis)
		for y in [4,23,52,72]:
			piece(axis*Vector3(0,y,3.2),Vector3(2.4,.76,4.1),OXIDE,"stone",axis)
		drum(p.x,1,p.z,5.4,6,IRON)
		drum(p.x,4,p.z,5.55,.4,BRASS)


# Frequency-five icosahedral lattice. Adjacent faces share rims, sockets and
# lights. The breach drops whole struts except for a few torn ends.
func joint(unit: Vector3) -> Vector3i:
	var point := unit.normalized()*14.95
	var key := Vector3i((point*100.).round())
	if not joints.has(key):
		var broken := point.dot(Vector3(-.3,.8,.52))>11.88
		var p := point+Vector3.UP*7.
		joints[key] = [p,broken]
		if not broken:
			var bright := (key.x+key.y+key.z)%6!=0
			piece(p,Vector3.ONE*.51,BRASS,"round")
			if bright:
				piece(p+point*.027,Vector3.ONE*.58,"ffcd82","beacon")
	return key


func brace(a: Vector3i, b: Vector3i) -> void:
	if b<a:
		brace(b,a)
		return
	var key := a*4096+b
	if edges.has(key):
		return
	edges[key] = true
	var p: Vector3 = joints[a][0]
	var q: Vector3 = joints[b][0]
	if joints[a][1] or joints[b][1]:
		if joints[a][1]!=joints[b][1] and key.x%2==0:
			if joints[a][1]:
				p = q.lerp(p,.63)+Vector3.UP
			else:
				q = p.lerp(q,.52)+Vector3.DOWN
			beam(p,q,.24,OXIDE)
		return
	beam(p,q,.25,"c2a686" if key.y%5 else OXIDE)


func facet(a: Vector3, b: Vector3, c: Vector3) -> void:
	var prev := []
	for i in 6:
		var row := []
		for j in range(i+1):
			var key := joint(a*(5-i)+b*(i-j)+c*j)
			if j>0:
				brace(key,row.back())
				brace(key,prev[j-1])
			if j<i:
				brace(key,prev[j])
			row.append(key)
		prev = row


func globe() -> void:
	var ring := []
	for i in 10:
		var y := .4472136 if i%2==0 else -.4472136
		ring.append(Vector3(0,y,.8944272).rotated(Vector3.UP,i*PI/5.))
	for i in 10:
		facet(ring[i],ring[(i+1)%10],ring[(i+2)%10])
		facet(Vector3.UP if i%2==0 else Vector3.DOWN,ring[i],ring[(i+2)%10])
	drum(0,7,0,21,11,DARK)
	for y in [1.5,4.8,8.1,11.4,12.5]:
		drum(0,y,0,22.4,.46,"93877b")
	for i in 32:
		var axis := Basis(Vector3.UP,i*PI/16.)
		piece(axis*Vector3(0,7,10.6),Vector3(.18,10.6,.44),IRON,"stone",axis)
		for floor_id in 3:
			var glow := (i*7+floor_id*13)%11<3
			var tint: String = "e99b4f" if glow else ["495154","2e393a","202728"][i%3]
			var p := axis*Vector3(1.02,3.12+floor_id*3.3,10.64)
			piece(p,Vector3(1.89,2.45,.11),tint,"lamp" if glow else "stone",axis)


func pillar() -> void:
	drum(0,4.75,0,2.54,13.5,IVORY)
	for y in [1.4,4.3,7.2,10]:
		drum(0,y,0,2.6,.08,"987553")
	drum(0,.08,0,3,3.19,OXIDE)
	drum(0,1.81,0,3.1,.32,IRON)
	drum(0,11.58,0,2.82,.46,IVORY)
	drum(0,11.99,0,3.18,.53,RED)
	drum(0,12.31,0,2.64,.15,OXIDE)
	for i in range(-3,4):
		drum(0,12.9+i*.15,0,sqrt(1.2-i*i*.1),.18,RED)


# The enamel sign uses raised letter strokes, avoiding a dependency on system
# fonts and keeping shadows on the chipped face of the plates.
const GLYPHS := {
	"F":"000646 0333", "O":"100105163645413010", "R":"00063645443303 2340", "T":"0646 2620",
	"W":"0610223046", "H":"0006 4046 0343", "S":"46160504133342413000", "C":"401001051646",
	"K":"0006 0346 0340", "Y":"062346 2320", "A":"002640 1333", "D":"00063645413000"
}


func wordmark(text: String, x: float) -> void:
	for i in text.length():
		if text[i]==" ":
			continue
		var origin := Vector3(x+(i-(text.length()-1)*.5)*(.85 if text.length()>10 else .94)-.28,.91,.298)
		for line in GLYPHS[text[i]].split(" "):
			var start := origin
			for j in range(0,line.length(),2):
				var p := origin+Vector3(float(line[j])*.14,float(line[j+1])*.195,0)
				if j>0:
					beam(start,p,.147,DARK)
				start = p


func gateway() -> void:
	for sign_side in [-1,1]:
		var x: float = sign_side*5.
		piece(Vector3(x,1.5,0),Vector3(9.96,2.04,.46),IVORY)
		for corner in [-1,1]:
			piece(Vector3(x+corner*4.87,1.5,0),Vector3(.14,2.25,.6),IRON)
			for y in [.59,2.41]:
				piece(Vector3(x+corner*4.68,y,.26),Vector3(.115,.115,.08),OXIDE)
			beam(Vector3(sign_side*9.9,1.5+corner,0),Vector3(sign_side*11.8,1.5-corner,0),.11)
		for i in 3:
			var hook := x+(i-1)*3.4
			beam(Vector3(hook,2.6,0),Vector3(hook,3.12,.74),.083)
			drum(hook,3.08,.73,.48,.2,OXIDE)
			piece(Vector3(hook,2.95,.73),Vector3(.23,.19,.23),LIGHT,"lamp")
	for y in [.43,2.57]:
		piece(Vector3(0,y,0),Vector3(22,.19,.62),IRON)
	wordmark("FORT WORTH",-5.)
	wordmark("STOCK YARDS",5.)
	strand()


func neon(size: Vector3, title: String) -> void:
	var light: String = FAMILIES.get(title,LIGHT)
	piece(Vector3.UP*.65,size,DARK)
	for x in [-4,4]:
		beam(Vector3(x,1,0),Vector3(x,3,0),.16)
	for y in [.08,1.22]:
		piece(Vector3(0,y,.51),Vector3(10.9,.065,.08),light,"lamp")
	kit.labels.append([Vector3(0,.61,.61),.0101,91,Color(light),"  ".join(title.to_upper().split(""))])


func wall(size: Vector3) -> void:
	kit.block(size,"bf6640","brick")
	for side in [-1,1]:
		for z in [-6,0,6]:
			piece(Vector3(side*1.03,5.,z),Vector3(.19,3.51,2.72),DARK)
			for y in [3.2,5.1,6.8]:
				piece(Vector3(side*1.19,y,z),Vector3(.3,.15,3.1),IVORY if y!=5.1 else IRON)
			piece(Vector3(side*1.18,5.,z),Vector3(.21,3.48,.15),IRON)
			if z==0:
				piece(Vector3(side*1.33,4.5,z),Vector3(.17,.42,3.33),OXIDE,"stone",Basis(Vector3.RIGHT,.41))
	for z in range(-9,10,6):
		piece(Vector3(0,4,z),Vector3(2.21,8,.54),"8c4b32","brick")
	piece(Vector3(0,8.38,9.84),Vector3(2.2,.6,.5),IVORY)


func stall(size: Vector3, kind: String) -> void:
	var family := kind.get_slice("_",0).capitalize()
	kit.block(size,"b66041","brick")
	for x in range(-12,13,4):
		piece(Vector3(x,4.6,1.02),Vector3(3,4.5,.22),DARK)
		for y in [2.2,7.]:
			piece(Vector3(x,y,1.34),Vector3(3.43,.23,.61),IVORY)
		for y in [3.6,5.3]:
			piece(Vector3(x,y,1.17),Vector3(3,.085,.12),BRASS)
		piece(Vector3(x,4.6,1.22),Vector3(.11,4.5,.12),IRON)
		if (x+4)%12==0:
			beam(Vector3(x-1.64,2.41,1.35),Vector3(x+1.7,6.74,1.35),.36,OXIDE)
	piece(Vector3(0,8,10),Vector3(31,.25,20),IRON)
	for x in range(-14,15,7):
		piece(Vector3(x,7.5,10),Vector3(.17,.8,20),BRASS)
	for y in [6.52,8.13]:
		piece(Vector3(0,y,19.6),Vector3(31,.18,.36),OXIDE)
	for x in range(-15,15,2):
		beam(Vector3(x,6.52,19.6),Vector3(x+1,8.13,19.6),.14)
		beam(Vector3(x+1,8.13,19.6),Vector3(x+2,6.52,19.6),.14)
	for side in [-1,1]:
		var x: float = side*14.
		beam(Vector3(x,8,19.5),Vector3(side*15.4,4.4,19.5),.29)
		for i in 11:
			if (i+family.length()+side)%9==0:
				continue
			var length := 1.61+.36*sin(i*1.63+side+family.length())
			var p := Vector3(side*(6.12+i*.817),6.51-length*.445,19.83)
			var tint: String = FAMILIES[family] if (i/2)%2==0 else IVORY
			var skew := Basis(Vector3.RIGHT,.44+.07*sin(i*1.71))*Basis(Vector3.BACK,.023*side)
			piece(p,Vector3(.826,length,.121),tint,"flaking",skew)
			piece(p-skew.y*length*.388+skew.z*.061,Vector3(.805,.105,.066),DARK,"timber",skew)


# The pennant weights drag the middle below the marquee. Some sockets have
# lost their bulbs. Surviving ones stay steady even when seen through fog.
func strand() -> void:
	var cord := Vector3(-11.21,.32,.27)
	for i in range(1,25):
		var t := i/24.
		var p := Vector3(22.42*t-11.21,.32-8.2*t*(1.-t),.27-4.14*t*(1.-t))
		beam(cord,p,.047,DARK)
		cord = p
		if i==24:
			continue
		if i in [2,4,6,8,16,18,20,22]:
			pennant(p,i)
		else:
			var length := .14+.06*(i%4)
			beam(p,p+Vector3.DOWN*length,.084,IRON)
			if i!=10 and i!=17:
				piece(p-Vector3.UP*(length+.105),Vector3(.134,.175,.134),LIGHT,"lamp")


func pennant(p: Vector3, i: int) -> void:
	var tint: String = ["ba4334","daac62","417e76"][(i+2)%3]
	var angle := Basis(Vector3.BACK,.37-.031*i)*Basis(Vector3.RIGHT,-.075*i+.5)
	var h := .82+.11*(i%3)
	var a := p+angle*Vector3.DOWN*h*.5
	piece(a,Vector3(.68,h,.052),tint,"stone",angle)
	for j in 5:
		var drop := .22+.125*absf(j-2)-.078*((i+j)%3)
		var x := (j-2)*.136
		var corner := Vector3(x,-h-drop*.5,0)
		piece(p+angle*corner,Vector3(.131,drop,.048),tint,"stone",angle)
	for side in [-1,1]:
		var stripe := angle*Basis(Vector3.BACK,side*.5)
		var chest := p+angle*Vector3(side*.148,-.38,.034)
		piece(chest,Vector3(.08,.54,.023),IVORY,"stone",stripe)
