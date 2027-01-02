extends "res://world/cities/arcade.gd"

# This part of the enclosure is prepared on the sector worker. Preserve the
# two cloister slot IDs but replace the monolithic collider with the walls,
# piers and roof of two actual covered walks.
func build(kit,size: Vector3) -> void:
	start(kit,size)
	var west := str(k.slot).ends_with("_02")
	var r := Basis(Vector3.UP,PI*.5 if west else -PI*.5)
	gallery(r.z*3.142,r,7,5.)
	outside(r,west)
	flooring(Vector3.ZERO,r,35.94,6.943)
	rafters(Vector3.UP*6.343,r,35.177,6.97)
	tiles(Vector3.UP*6.633,r,36.467,8.381,1.328,1 if west else 4)
	interior(r,west)
	ends(r,west)
	k = null


func outside(r: Basis,west: bool) -> void:
	var rear := r.z*-3.147
	strip(rear,r,0,2.283,0,36.018,8.51,.711,MORTAR,"flaking")
	solid(rear+Vector3.UP*2.267,Vector3(36.,8.51,.737),r)
	for j in 7:
		var p := rear+r.x*((j-3)*5.)+r.z*.389
		var tone: String = SANDSTONE[(j+1)%7]
		strip(p,r,.0,3.11,.0,4.99,6.634,.162,tone,"flaking")
		for i in 3:
			strip(p,r,0,.159+i*.417,.093,4.97,.401,.12,BRICK[(j+4)%7],"stone")
		var front := p+r.z*.146+r.y*2.854
		if j==2 or j==4:
			var door := front-Vector3.UP*1.198
			k.place("stone",door,Vector3(2.741,3.457,.176),ASH,r)
			for i in 10:
				strip(door,r,(i-4.5)*.254,.0,.119,.241,3.216,.127,JOIST[(i+3)%6],"timber")
			for h: float in [-.947,.946]:
				strip(door,r,0,h,.194,2.53,.151,.079,IRON,"steel")
			for i: int in [-1,1]:
				strip(door,r,.247*i,-.159,.214,.067,.376,.189,STEEL,"steel")
			strip(door,r,0,1.813,.045,3.018,.317,.586,TRIM)
		elif j%2==0 or j==5:
			planked_window(front,r,j)
		else:
			niche(front-r.y*.17,r,west)
		var face := rear-r.z*.391+r.x*((j-3)*5.)
		for y in 6:
			strip(face,r,0,.513+y*.958,-.011,4.979,.957,.081,SANDSTONE[(y+3*j)%7],"flaking")
		var flip := r*Basis(Vector3.UP,PI)
		if j%3==1:
			planked_window(face-r.z*.105+r.y*3.123,flip,j)
		else:
			for slot: int in [-1,1]:
				var embrasure := face-r.z*.087+r.y*4.069+r.x*slot*1.017
				strip(embrasure,r,0,0,0,.381,1.027,.147,ASH)
				strip(embrasure,r,0,.551,0,.823,.181,.197,TRIM)
	for h: float in [1.21,5.71,6.208]:
		strip(rear,r,0,h,0,36.11,.251,1.199,TRIM)


func niche(p: Vector3,r: Basis,west: bool) -> void:
	var lintel := p+Vector3.UP*1.423
	strip(p,r,0,0,.083,2.02,2.696,.193,ASH)
	for side: int in [-1,1]:
		strip(p,r,side*1.019,0,.181,.229,2.632,.254,SANDSTONE[1])
	strip(lintel,r,0,0,.173,2.644,.331,.441,TRIM)
	strip(p,r,0,-1.289,.222,2.556,.339,.772,MORTAR)
	strip(p,r,0,.277,.218,.189,1.674,.109,TRIM if west else JOIST[3])
	strip(p,r,0,.461,.222,1.14,.186,.142,TRIM if west else JOIST[3])
	for i in 7:
		var x := (i-3)*.231
		var h := rng.randf_range(.15,.44)
		strip(p,r,x,-1.116+h*.5,.496,.088,h,.102,BONE)
		strip(p,r,x,-1.089+h,.496,.049,.083,.041,LAMP,"beacon")


func interior(r: Basis,west: bool) -> void:
	var rear := r.z*-1.931
	for j in 8:
		var p := rear+r.x*((j-3.5)*5.)
		var top := p+Vector3.UP*5.719
		beam(top,top+r.z*4.986,.257,JOIST[j%6],"timber")
		beam(top+Vector3.DOWN*1.773-r.z*.438,top+r.z*1.354,.174,ASH,"timber")
		beam(top+r.z*5.057-Vector3.UP*1.871,top+r.z*3.296,.214,ASH,"timber")
		var hanging := top+r.z*2.004
		if j<7:
			wire(hanging,hanging+r.x*5.,.743,.041)
		if j%2==int(west) and j!=7:
			var chain := hanging+r.x*2.5-Vector3.UP*.743
			var lamp := chain-Vector3.UP*.772
			beam(chain,lamp,.038,IRON)
			k.place("lamp",lamp,Vector3(.261,.474,.314),LAMP,r)
			for side: int in [-1,1]:
				strip(lamp,r,0,.281*side,0,.424,.117,.427,ASH,"steel")
				strip(lamp,r,.146*side,.0,.047,.046,.481,.314,IRON,"steel")
		# Scars below the arches and old hooks now supporting the cables.
		var arch_pier := p+r.z*5.031
		for y: float in [.72,2.438]:
			strip(arch_pier,r,.0,y,0,.96,.084,.954,BRICK[(j+2)%7])
		if j in [3,5]:
			strip(arch_pier,r,0,2.356,-.61,.141,.207,.4,IRON,"steel")
	for j in 7:
		if j in [0,1,3,5,6]:
			continue
		var p := rear+r.x*((j-3)*5.)
		for n in 5:
			strip(p,r,(n-2)*.472,5.327,.433,.423,1.46,.153,JOIST[(n+j)%6],"timber")


func ends(r: Basis,west: bool) -> void:
	# At the north end a final bay opens to the return gallery. At the
	# south end the walk turns through the last arch to the gatehouse.
	var sign_south := -1 if west else 1
	var end := r.x*17.814*sign_south
	strip(end,Basis.IDENTITY,0,2.344,0,6.991,8.102,.437,SANDSTONE[3],"flaking")
	solid(end+Vector3.UP*2.318,Vector3(6.974,8.074,.412))
	for j in 9:
		var tint: String = SANDSTONE[j%7]
		strip(end,Basis.IDENTITY,0,.271+j*.719,-.194,6.613,.714,.181,tint,"flaking")
	var cross := end+Vector3(0,3.141,-.344)
	strip(cross,Basis.IDENTITY,0,0,0,.32,3.381,.215,JOIST[3],"timber")
	strip(cross,Basis.IDENTITY,0,.593,-.051,2.362,.303,.224,JOIST[3],"timber")
