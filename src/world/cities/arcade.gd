extends "res://world/towns/fittings.gd"

# Each bay is open from the paving to the underside of the arch. The crown,
# columns and roof provide collision. +Z faces out from the gallery.
const MORTAR := "88694d"
const TRIM := "d3b588"
const BRICK := ["a46343","92513c","934932","ba7652","8c5846","aa694d","7b4937"]
const SANDSTONE := ["bb9368","b68a66","a47b5a","ad815c","c39c75","c89874","b08b60"]
const TILE := ["9a674e","a56b54","b27551","965c42","ad7953","915237"]
const JOIST := ["633e2e","61402d","54342a","785440","5e422e","704835"]
const ASH := "382d27"
const VIRIDIAN := "37504b"


func solid(p: Vector3,size: Vector3,turn := Basis.IDENTITY) -> void:
	k.boxes.append([p,size,turn])


func strip(p: Vector3,r: Basis,dx: float,y: float,z: float,w: float,h: float,d: float,tone: String,style := "stone") -> void:
	k.place(style,p+r*Vector3(dx,y,z),Vector3(w,h,d),tone,r)


func arch(base: Vector3,r: Basis,span: float,clearance: float,rise: float,high: float,depth: float,big := false) -> void:
	var n := 33 if big else 15
	var radius := .5*span
	var trim := .574 if big else .337
	var unit := span/n
	var top := base+Vector3.UP*clearance
	# Cut a stepped spandrel behind the arch stones. Both sides are visible.
	for j in n:
		var x := (j+.5)*unit-radius
		var y := clearance+rise*sqrt(maxf(.0,1.-x*x/(radius*radius)))
		var height := high-y
		var tint: String = SANDSTONE[(2+j*5)%7]
		strip(base,r,x,high-height*.5,.0,unit+.015,height+.021,depth,tint,"flaking")
	var pieces := 21 if big else 13
	for j in pieces:
		var angle := PI*((j+.5)/pieces-.5)
		var t := Vector3(sin(angle)*radius,cos(angle)*rise,0)
		var turn := atan2(sin(angle)*rise,cos(angle)*radius)
		var tangent := Vector2(radius*cos(angle),rise*sin(angle)).length()
		var axis := r*Basis(Vector3.BACK,-turn)
		var q := top+r*t+axis.y*trim*.333
		var w := (tangent+trim*.181)*PI/pieces
		var key := j*2+1==pieces
		var tint: String = TRIM if j%3 else SANDSTONE[(j+3)%7]
		k.place("flaking",q,Vector3(w,trim*(1.451 if key else 1.),depth+.232),BONE if key else tint,axis)
		if big or j%2==0:
			k.place("stone",q+axis.y*(trim*.51),Vector3(w*1.04,trim*.183,depth+.179),MORTAR,axis)
	# A lower rectangular barrier would block the clear road beneath it.
	var head := clearance+rise
	solid(base+Vector3.UP*(head+high)*.5,Vector3(span,high-head,depth),r)
	for side: int in [-1,1]:
		var lower := base+r*Vector3(side*(radius-.01),0,0)
		var end := lower+Vector3.UP*clearance
		for j in 3:
			var x := radius*(j+.5)/3.
			var y := clearance+rise*sqrt(maxf(0.,1.-x*x/(radius*radius)))
			var h := head-y
			if h>.12:
				solid(end+r*Vector3(side*(x-radius),rise-h*.5,0),Vector3(radius/3.,h,depth),r)


func pillar(p: Vector3,r: Basis,wide: float,spring: float,deep: float,step: int) -> void:
	var n := ceili(spring/.534)
	for j in n:
		var h := spring/n
		var tint: String = SANDSTONE[(step+2*j+3)%7]
		strip(p,r,.0,(j+.5)*h,.0,wide-.016,h+.01,deep+.016,tint,"flaking")
	for y: float in [.226,.648,spring-.228,spring-.047]:
		var h := .183 if y>.4 else .529
		strip(p,r,.0,y,.0,wide+.184,h,deep+.227,TRIM if h<.2 else MORTAR)
	strip(p,r,.0,spring+.099,.0,wide+.268,.164,deep+.245,BONE)
	solid(p+Vector3.UP*(spring*.5),Vector3(wide+.091,spring,deep+.096),r)


func gallery(p: Vector3,r: Basis,bays: int,pitch: float,spring := 2.862,crown := 5.924) -> void:
	var span := bays*pitch
	var pier := .861
	for j in bays+1:
		var q := p+r.x*((j-.5*bays)*pitch)
		pillar(q,r,pier,spring,.831,j)
		strip(q,r,.0,(crown+spring)*.5,0,pier+.032,crown-spring,.788,SANDSTONE[j%7],"flaking")
		if j==bays:
			continue
		arch(q+r.x*(.5*pitch),r,pitch-pier,spring,(pitch-pier)*.5,crown,.747)
	for y: float in [crown-.293,crown+.211]:
		strip(p,r,0,y,0,span+.833,.206,1.079,TRIM)
	strip(p,r,0,crown+.037,.0,span+.876,.313,.91,BRICK[1],"flaking")
	for i in bays*4:
		strip(p,r,(i+.5)*pitch*.25-span*.5,crown+.381,.013,.191,.256,1.634,JOIST[i%6],"timber")


func rafters(p: Vector3,r: Basis,length: float,width: float) -> void:
	var count := ceili(length/1.863)
	for i in count+1:
		var post := p+r.x*((i/float(count)-.5)*length)
		strip(post,r,0,-.281,0,.218,.273,width+.285,JOIST[i%6],"timber")
		for side: int in [-1,1]:
			var edge := post+r.z*((.5*width-.696)*side)-r.y*.344
			beam(edge-r.y*1.21,edge-r.z*side*1.236,.169,JOIST[(i+1)%6],"timber")


func tiles(p: Vector3,r: Basis,length: float,width: float,lift: float,age: int) -> void:
	# The clay ridge runs along local X. Old tiles overlap at the eaves.
	var half := width*.5
	var angle := atan2(lift,half)
	var pitch := Vector2(half,lift).length()
	var columns := ceili(length/.586)
	var dx := length/columns
	strip(p,r,0,-.105,0,length,.237,width-.647,ASH,"timber")
	solid(p-Vector3.UP*.146,Vector3(length,.293,width-.647),r)
	for side: int in [-1,1]:
		var b := r*Basis(Vector3.RIGHT,angle*side)
		var mid := p+r*Vector3(.0,lift*.5,half*.5*side)
		k.place("timber",mid-b.y*.092,Vector3(length,.164,pitch+.18),JOIST[age%6],b)
		for i in columns:
			var q := mid+b.x*((i+.5)*dx-.5*length)
			var variant := posmod(i*11+age*3+side,7)
			var damaged := (i*7+age+side)%31 in [3,7]
			var shorten := .717 if damaged else rng.randf_range(.0,.23)
			var skin := q-b.z*shorten*.5*side
			k.place("flaking",skin,Vector3(dx+.006,.102,pitch+.16-shorten),BRICK[variant],b)
			for x: float in [-.249,.246]:
				var cap := skin+b*Vector3(x*dx,.077,.0)
				var shape := Vector3(.182,.163,pitch+.151-shorten)
				k.place("timber",cap,shape,BRICK[(variant+2)%7],b)
			if damaged:
				k.place("steel",skin+b.y*.208,Vector3(dx*1.11,.081,pitch*.63),IRON,b)
		var rows := ceili(pitch/.544)
		for j in rows:
			var seam := mid+b.z*((j/float(rows)-.495)*pitch)+b.y*.072
			k.place("stone",seam,Vector3(length,.033,.079),BRICK[(j+age)%7],b)
	for j in ceili(length/.817):
		var q := p+r*Vector3(.404-length*.5+j*.817,lift+.121,.0)
		k.place("patinated",q,Vector3(.401,.829,.405),BRICK[(j+2*age)%7],r*Basis(Vector3.BACK,PI*.5))


func flooring(p: Vector3,r: Basis,w: float,d: float) -> void:
	var nx := ceili(w/.911)
	var nz := ceili(d/.907)
	for j in nz:
		for i in nx:
			var x := ((i+.5)/nx-.5)*w
			var z := ((j+.5)/nz-.5)*d
			var dark := j==0 or j==nz-1
			var tint: String = TILE[(i*4+j+rng.randi_range(0,2))%6]
			strip(p,r,x,-.011+rng.randf()*.007,z,w/nx-.021,.156,d/nz-.021,MORTAR if dark else tint,"flaking")
	solid(p-Vector3.UP*.029,Vector3(w,.189,d),r)


func planked_window(centre: Vector3,r: Basis,j: int) -> void:
	strip(centre,r,0,0,0,2.184,2.282,.144,ASH)
	for side: int in [-1,1]:
		strip(centre,r,1.068*side,0,.064,.191,2.521,.249,TRIM)
		strip(centre,r,0,1.174*side,.052,2.39,.203,.418,SANDSTONE[4])
	for i in 7:
		strip(centre,r,(i-3)*.264,0,.112,.064,2.227,.059,IRON,"steel")
	for i in 4:
		if (i+j)%7==2:
			continue
		var q := centre+r*Vector3(rng.randfn(.0,.097),.514*(i-1.5),.199)
		k.place("timber",q,Vector3(2.11,.461,.107),JOIST[(i+j)%6],r*Basis(Vector3.BACK,sin(j+i)*.081))
	if j%3:
		beam(centre+r*Vector3(-.993,-.704,.285),centre+r*Vector3(.987,.762,.295),.162,JOIST[j%6],"timber")
