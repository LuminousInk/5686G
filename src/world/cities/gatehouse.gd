extends "res://world/cities/arcade.gd"

# The returns belong to the chapel slot. All portal dimensions are in the
# mission plan's local metres. Keep the nave and campanile exactly where
# their original sector anchors put them.
const CHAPEL := Vector3(53.,0.,-42.)
const GATE := 53.148
const SPRING := 3.764
const SPAN := 9.236
const FACE := -3.672
const INNER := -8.716
const RISE := 3.611
const HIGH := 8.161


func p(x: float,z: float,h := .0) -> Vector3:
	return Vector3(x,h,z)-CHAPEL


func build(kit,size: Vector3) -> void:
	start(kit,size)
	rng.seed = 182005
	passage()
	for side: int in [-1,1]:
		wings(side)
		rear(side)
	leaf_doors()
	ridge()
	k = null


func passage() -> void:
	var centre := p(GATE,(FACE+INNER)*.5)
	var r := Basis.IDENTITY
	for z: float in [FACE,INNER]:
		var base := p(GATE,z)
		arch(base,r,SPAN,SPRING,RISE,HIGH,1.058,true)
		for side: int in [-1,1]:
			var foot := base+r.x*side*(SPAN*.5+.734)
			pillar(foot,r,1.466,SPRING,1.43,side+2)
			strip(foot,r,0,(SPRING+HIGH)*.5,0,1.46,HIGH-SPRING,1.182,SANDSTONE[2],"flaking")
			var pilaster := foot+r.z*(.658 if z==FACE else -.693)
			strip(pilaster,r,0,3.884,0,.628,8.326,.526,SANDSTONE[5],"flaking")
			for y: float in [.433,1.211,3.653,4.117,7.814]:
				strip(pilaster,r,0,y,0,.892,.242,.724,TRIM)
			strip(pilaster,r,0,7.707,.0,.963,.571,1.016,TRIM)
		strip(base,r,0,HIGH-.066,0,12.619,.39,1.499,TRIM)
		strip(base,r,0,HIGH+.184,0,12.44,.179,1.233,BRICK[1])
	# A deep barrel vault spans the two arch faces.
	for i in 22:
		var t := PI*((i+.5)/22.-.5)
		var axis := Basis(Vector3.BACK,-t)
		var q := centre+Vector3(.5*SPAN*sin(t),SPRING+RISE*cos(t),0.)
		var paint: String = SANDSTONE[(i+2)%7]
		k.place("flaking",q+axis.y*.218,Vector3(.736,.417,5.059),paint,axis)
		if i%2==1:
			k.place("timber",q,Vector3(.093,.117,5.046),JOIST[i%6],axis)
	# The curbs and doors fold back against the piers. No collider in the road.
	for side: int in [-1,1]:
		var base := centre+Vector3.RIGHT*side*(SPAN*.5+.628)
		arch(base,Basis(Vector3.UP,PI*.5),3.842,2.463,1.662,7.86,.991)
		for j in 3:
			var row := base+Vector3(0,6.339+.582*j,.0)
			strip(row,r,0,0,0,1.058,.54,4.092,BRICK[(j+3)%7],"flaking")
		strip(base,r,0,.11,0,.764,.311,4.423,MORTAR)
	flooring(centre,r,10.124,6.163)
	tiles(centre+Vector3.UP*8.556,r,12.843,7.796,1.269,5)


func wings(side: int) -> void:
	var edge := 40.216 if side<0 else 67.781
	var pier := GATE+side*(SPAN*.5+.743)
	var mid := .5*(edge+pier)
	var width := absf(edge-pier)
	var front := p(mid,FACE)
	var r := Basis.IDENTITY
	var back := p(mid,INNER)
	var core := front.lerp(back,.5)
	gallery(back,r,2,width*.5,2.735,5.984)
	strip(front,r,0,2.816,0,width,7.03,.897,MORTAR,"flaking")
	solid(front+Vector3.UP*2.817,Vector3(width,7.02,.896))
	for i in 8:
		var h := i*.78+.288
		var stone: String = SANDSTONE[(i*2+side+2)%7]
		strip(front,r,0,h,.371,width-.017,.772,.284,stone,"flaking")
		strip(front,r,0,h,-.407,width-.012,.766,.16,SANDSTONE[i%7],"stone")
	for x: float in [-.257,.257]:
		var q := front+r.x*width*x+Vector3(0,2.794,.61)
		planked_window(q,r,int(2+x*5.))
		if x*side<0:
			beam(q+Vector3(-1.419,-1.131,.337),q+Vector3(1.363,.537,.354),.165,ASH,"timber")
	for h: float in [.598,4.983,5.957,6.318]:
		strip(front,r,0,h,.033,width+.471,.249,1.399,TRIM if h>5. else MORTAR)
	# Connect directly to the shaded walk under the side colonnade.
	flooring(core,r,width,5.76)
	rafters(core+Vector3.UP*6.349,r,width,5.733)
	tiles(core+Vector3.UP*6.611,r,width+.694,7.289,1.135,side+4)
	for i in 5:
		var q := core+Vector3((i-2)*width*.196,4.892,0.)
		if i%2:
			beam(q+Vector3(0,1.292,2.729),q+Vector3(0,.0,1.349),.177,JOIST[i],"timber")
		else:
			beam(q+Vector3(0,1.292,-2.729),q+Vector3(0,.0,-1.349),.18,ASH,"timber")


func rear(side: int) -> void:
	# On the west, this gallery links the covered walk to the gap behind
	# the infirmary. On the east it meets the bell tower's original wall.
	var west := side<0
	var w := 15.633 if west else 7.614
	var x := 41.128 if west else 70.784
	var centre := p(x,-43.376)
	var r := Basis.IDENTITY
	var wall := centre+Vector3.FORWARD*3.401
	var end := centre+r.x*side*(.5*w-.328)
	var inner := centre-r.x*side*(.5*w-.28)
	for q: Vector3 in [inner,end]:
		strip(q,r,0,2.717,.0,.66,7.679,7.585,MORTAR,"flaking")
		solid(q+Vector3.UP*2.717,Vector3(.661,7.679,7.563))
		for j in 6:
			strip(q,r,.362*side,.627+j*.976,0,.132,.974,7.351,SANDSTONE[(j+2)%7],"flaking")
	strip(wall,r,0,2.791,0,w,7.421,.721,SANDSTONE[2],"flaking")
	solid(wall+Vector3.UP*2.791,Vector3(w,7.421,.721))
	for h: float in [.971,4.711,6.022]:
		strip(wall,r,0,h,0,w+.232,.321,1.063,TRIM)
	for j in (3 if west else 1):
		var offset := (j-(1 if west else 0))*4.931
		var edge := wall+r.x*offset
		planked_window(edge+Vector3(0,2.847,.406),r,j)
		planked_window(edge+Vector3(0,3.059,-.404),Basis(Vector3.UP,PI),j+1)
		var leg := edge+Vector3(1.982,-.478,-1.271)
		beam(leg,edge+Vector3(1.982,5.916,-.265),.714,SANDSTONE[j+2],"flaking")
	gallery(centre+Vector3.BACK*3.271,r,3 if west else 1,4.926 if west else 5.949)
	flooring(centre,r,w-.412,6.987)
	rafters(centre+Vector3.UP*6.413,r,w-.334,6.893)
	tiles(centre+Vector3.UP*6.607,r,w+.616,8.616,1.355,side+3)
	# Cells behind the choir share the north wall with the gallery.
	if west:
		strip(wall,r,8.227,2.848,0,.854,7.837,.721,MORTAR)
	else:
		strip(wall,r,-2.803,3.212,.0,3.067,6.633,.882,SANDSTONE[1])


func leaf_doors() -> void:
	for side: int in [-1,1]:
		var root := p(GATE+side*4.633,FACE+1.19)
		var r := Basis(Vector3.UP,-PI+.216 if side<0 else -.216)
		for i in 10:
			var h := 3.471+.029*(i%3)
			strip(root,r,.172+i*.372,h*.5,0,.361,h,.239,JOIST[(i+2)%6],"timber")
			for y: float in [.347,1.801,3.164]:
				strip(root,r,.219+i*.372,y,side*.176,.076,.074,.058,IRON,"steel")
		for y: float in [.347,1.801,3.164]:
			strip(root,r,1.887,y,.0,3.769,.161,.307,ASH,"steel")
		for i in 2:
			var a := root+r*Vector3(.164,.411+1.463*i,side*.218)
			beam(a,a+r*Vector3(3.368,1.193,.0),.161,BRICK[1],"timber")
		solid(root+r*Vector3(1.861,1.704,0),Vector3(3.741,3.401,.277),r)
		strip(root,r,3.508,1.371,side*.218,.074,.51,.139,STEEL,"steel")


func ridge() -> void:
	# Worn espadaña above the entrance with one surviving bronze bell.
	var base := p(GATE,FACE+.621,HIGH+.402)
	var r := Basis.IDENTITY
	for side: int in [-1,1]:
		strip(base,r,1.397*side,1.091,0,.631,2.579,.898,SANDSTONE[6],"flaking")
		for j in 4:
			var w := 2.278-.39*j
			strip(base,r,side*(2.417-.159*j),.307+j*.385,0,w,.451,.767,SANDSTONE[(j+2)%7],"flaking")
		strip(base,r,side*1.37,1.352,0,.892,.187,1.04,TRIM)
	arch(base,r,2.216,1.453,1.071,2.983,.814)
	strip(base,r,0,3.049,0,3.493,.251,1.131,BONE)
	strip(base,r,0,3.291,0,2.811,.179,.894,BRICK[2])
	strip(base,r,0,4.172,0,.218,1.913,.191,ASH,"timber")
	strip(base,r,0,4.436,0,1.223,.223,.218,ASH,"timber")
	strip(base,r,0,2.017,.11,2.278,.209,.268,JOIST[1],"timber")
	for j in 5:
		var w := .519+j*.096
		k.place("patinated",base+Vector3(0,1.783-j*.145,.11),Vector3(w,.196,w),"9a6c3d")
	k.place("round",base+Vector3(0,.933,.11),Vector3.ONE*.261,ASH)
	beam(base+Vector3(0,.871,.11),base+Vector3(-.53,-.341,.47),.038,ASH)
