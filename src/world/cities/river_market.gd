extends "res://world/towns/fittings.gd"

# Street elevations of the twelve River Walk premises. A frame faces out
# from the masonry. Its local Z points to the street or the end of the canal.
const SHOPS := ["PENSIÓN LUZ","FARMACIA","RÍO PRINT","ZAPATOS","EL SOL","CINE RÍO",
	"LAVANDERÍA","BOTICA","LA PAZ","TALLER","LA RIBERA","HOTEL REY"]
const COLOR := ["325350","854030","36566a","9d6429","a83920","8d3023",
	"587975","3e665a","925023","656455","347577","8d382b"]
const FACINGS := ["ba915c","cb9b81","b5a583","c89257","b07159","dfb27e"]
const FRAME := "45352b"
var base: Vector3
var axis: Basis
var yaw: float
var paint: String
var stucco: String
var lot: int


func face(origin: Vector3,angle: float) -> void:
	base = origin
	yaw = angle
	axis = Basis(Vector3.UP,yaw)


func local(x: float,y: float,z: float) -> Vector3:
	return base+axis*Vector3(x,y,z)


func panel(x: float,y: float,z: float,w: float,h: float,d: float,tone: String,finish := "spall",lean := 0.) -> void:
	k.place(finish,local(x,y,z),Vector3(w,h,d),tone,axis*Basis(Vector3.BACK,lean))


func build(kit,block: int,side: int,height: float) -> void:
	start(kit,Vector3.ONE)
	lot = block*2+int(side>0)
	var wreck := lot in preload("res://world/cities/river_ruin.gd").BURNT
	if wreck:
		height = 7.6
	paint = COLOR[lot] if not wreck else "613828"
	stucco = FACINGS[(lot*5)%FACINGS.size()]
	face(Vector3(18.4*side,0,0),side*PI*.5)
	facade(13.94,height,false)
	if block in [0,5]:
		var end := -1 if block==0 else 1
		face(Vector3(14.4*side,0,6.975*end),PI if end<0 else 0.)
		facade(7.98,height,true)
	# Upper sections of the exposed party walls above the next roof.
	for end: int in [-1,1]:
		if block+end<0 or block+end>5:
			continue
		var adjacent := 8.+(((lot+2*end)*7)%4)*3.6
		if adjacent>=height:
			continue
		face(Vector3(14.4*side,0,6.975*end),PI if end<0 else 0.)
		panel(0,height-.4,.09,8.,.22,.25,paint)
		for i in int(round((height-adjacent)/3.6)):
			for col: int in [-1,1]:
				window(1.85*col,adjacent+1.86+3.6*i,1.01,(i+lot+col)%3==0)
	if not wreck:
		roof(side,height)


func facade(width: float,height: float,end: bool) -> void:
	var half := width*.5
	var bays := 3 if end else (6 if lot%3 else 5)
	panel(0,.54,.058,width,1.34,.16,FRAME,"brick")
	for x: float in [-half+.19,half-.19]:
		panel(x,height*.5,.11,.42,height,.28,stucco)
		panel(x,.79,.14,.65,1.63,.51,FRAME,"brick")
		panel(x,3.47,.17,.62,.32,.53,BONE)
		for i in 3:
			panel(x,height-.32-.38*i,.21,.57+.1*(2-i),.19,.37,BONE)
	for y: float in [3.41,height-.57,height-.26]:
		panel(0,y,.13,width,.21,.46,BONE if y<height-.3 else paint)
	for i in range(1,int(height/3.6)):
		var y := 1.85+3.6*i
		if (i+lot)%4==2:
			panel(0,y-1.36,.085,width,.18,.3,paint)
		for j in bays:
			var cx := (j-(bays-1.)*.5)*(width-1.)/bays
			window(cx,y,1.34 if bays!=5 else 1.63,(lot*3+i+j*5)%7<3)
		if i==1 and (end or lot in [0,2,5,6,8,11]):
			balcony(width*.7,y-1.29)
	# Door thresholds and a narrow, collision-backed pavement outside the vehicles' line.
	panel(0,-.19,1.04,width-.02,.68,2.27,"a39276")
	k.boxes.append([local(0,-.19,1.04),Vector3(width-.02,.68,2.27),axis])
	for i in range(1,ceili(width/1.6)):
		panel(-half+i*1.6,.153,1.12,.019,.012,2.08,IRON)
	panel(0,.046,2.14,width,.24,.22,"827968")
	var entry := 0. if end else (-1.73 if lot%2 else 1.73)
	for j in (3 if end else 4):
		var step := width/(3. if end else 4.)
		var x := -half+step*(j+.5)
		var door := absf(entry-x)<.45
		store(x,step-.48,door,not door and (lot+j)%4==1)
	if not end and lot in [0,3,5,8,11]:
		marquee(minf(width-1.7,9.8))
	else:
		signboard(width-1.6,SHOPS[lot],end)
		if lot%3!=1 or end:
			canvas(width-.85,3.11)
	var xp := half-.56
	beam(local(xp,.24,.37),local(xp,height+.11,.37),.131,IRON,"patinated")
	for i in int(height/2.8):
		panel(xp,.76+i*2.8,.28,.26,.11,.37,STEEL,"steel")
	if not end:
		panel(xp-.46,1.69,.35,.48,.69,.22,IRON,"steel")
		for i in 3:
			panel(xp-.46,1.58+i*.09,.465,.34,.038,.04,STEEL)
	if (end and lot in [1,10]) or (not end and lot in [5,11]):
		blade(-half+.6,height,"CINE" if lot==5 else ("BAR" if lot==10 else "HOTEL" if lot==11 else "BOTICA"))


func window(x: float,y: float,w: float,sealed: bool) -> void:
	panel(x,y,.054,w+.23,2.3,.19,FRAME)
	panel(x,y,.151,w,2.12,.052,"213035" if rng.randf()<.57 else "18191a")
	panel(x,y,.22,.069,2.19,.082,paint,"timber")
	panel(x,y+.44,.22,w,.076,.077,paint,"timber")
	panel(x,y-1.14,.159,w+.42,.18,.42,BONE)
	if (lot+int(y))%2:
		panel(x,y+1.17,.14,w+.28,.15,.36,stucco)
	if sealed:
		for i in 3:
			panel(x,y-.77+i*.65,.267,w+.03,.33,.092,"906949","timber",rng.randf_range(-.28,.35))
	elif rng.randf()<.17:
		panel(x,y-.65,.39,w*.72,.55,.74,STEEL,"steel")
		for i in 4:
			panel(x,y-.8+i*.1,.76,w*.56,.049,.059,BLACK)


func balcony(w: float,y: float) -> void:
	panel(0,y,.62,w,.24,1.28,stucco)
	for h in [.39,1.14]:
		panel(0,y+h,1.24,w,.065,.067,IRON,"steel")
	for i in int(w/.32)+1:
		var x := -w*.5+i*.32
		panel(x,y+.63,1.24,.05,1.,.05,IRON,"steel")
		if i%4==0:
			beam(local(x,y-.61,.18),local(x,y-.13,1.09),.066,IRON)
	for side in [-1.,1.]:
		panel(side*w*.5,y+1.14,.64,.076,.082,1.25,IRON,"steel")


func store(x: float,w: float,door: bool,shut: bool) -> void:
	panel(x,1.55,.14,w,2.83,.26,FRAME)
	var span := w-.23
	panel(x,1.56,.27,span,2.61,.085,"1c2120" if door else "253339")
	panel(x,2.57,.34,span,.094,.091,paint,"timber")
	if shut:
		for j in 9:
			panel(x,.36+j*.24,.378,span,.22,.108,"6a6254" if j%3 else IRON,"steel")
		return
	for side in [-1.,1.]:
		panel(x+side*span*.46,1.5,.33,.096,2.61,.21,paint,"timber")
	panel(x,1.6,.331,.092,2.64,.173,paint,"timber")
	panel(x,.53,.36,span,.53,.14,paint,"timber")
	if door:
		for side in [-1.,1.]:
			panel(x+.17*side,1.3,.478,.074,.46,.16,GOLD,"steel")
	else:
		panel(x,1.41,.35,span,.061,.14,FRAME,"timber")
		if rng.randf()<.46:
			panel(x,1.4,.48,span,.23,.14,"91623e","timber",-.32)


func signboard(w: float,caption: String,end: bool) -> void:
	panel(0,3.92,.31,w,1.08,.31,paint,"steel")
	for dy in [-.49,.49]:
		panel(0,3.92+dy,.481,w,.076,.072,BONE)
	label(local(0,3.934,.518),.76 if end else .842,caption,BONE,yaw)


func marquee(w: float) -> void:
	panel(0,3.37,1.36,w,.31,2.72,IRON,"steel")
	panel(0,3.68,2.49,w,1.07,.33,BONE)
	label(local(0,3.67,2.694),.77,SHOPS[lot],paint,yaw)
	for x in [-w*.462,w*.462]:
		beam(local(x,5.05,.21),local(x,3.52,2.03),.063)
		panel(x,1.77,1.8,.16,3.31,.16,paint,"steel")
	for y in [3.11,4.22]:
		panel(0,y,2.49,w+.25,.155,.52,paint,"steel")
		for i in int(w/.35):
			if rng.randf()<.36: continue
			k.place("beacon" if i%4 else "round",local(-w*.5+.18+i*.35,y,2.77),Vector3.ONE*.104,LAMP)


func canvas(w: float,y: float) -> void:
	var count := int(w/.45)
	for i in count:
		if (lot*3+i)%13<3:
			continue
		var x := -w*.5+(i+.5)*w/count
		var tint := paint if i%4 else BONE
		k.place("stone",local(x,y-.19,1.1),Vector3(w/count,.083,1.83),tint,axis*Basis(Vector3.RIGHT,.288))
		panel(x,y-.55,1.96,w/count,.24,.058,tint)


func blade(x: float,h: float,word: String) -> void:
	var bottom := 4.34
	var top := minf(h+.48,bottom+.97*word.length()+.65)
	var y := (top+bottom)*.5
	for j in [bottom+.16,top-.19]:
		panel(x,j,1.29,.15,.146,2.55,FRAME,"steel")
	panel(x,y,1.83,.39,top-bottom,1.44,paint,"steel")
	for sign_side in [-1.,1.]:
		panel(x+.194*sign_side,y,1.84,.074,top-bottom,1.22,IRON)
		var step := (top-bottom-.4)/word.length()
		for i in word.length():
			var at := local(x+.248*sign_side,top-.2-step*(i+.5),1.84)
			label(at,step*.92,word[i],"ffd26b",yaw+sign_side*PI*.5)
	panel(x,y,2.55,.41,top-bottom,.1,LAMP,"lamp")


func roof(side: int,h: float) -> void:
	var x := side*14.4
	for edge in [-1.,1.]:
		box(x+3.79*edge,h+.41,0,.32,.67,13.95,stucco,"brick")
		box(x+3.79*edge,h+.79,0,.48,.14,13.95,BONE)
	cooler(Vector3(x+1.,h+.22,2.34),.73+.16*(lot%3))
	if lot%3==2:
		for i in 4:
			var a := Basis(Vector3.UP,i*PI*.5)
			var p := Vector3(x,h, -3.)+a*Vector3(.96,0,.96)
			beam(p,p+Vector3.UP*1.38,.122)
		for i in 4:
			k.place("drum" if i%2 else "patinated",Vector3(x,h+1.38+.59*i,-3.),Vector3(2.8,.63,2.8),STEEL if i%2 else SAND)
		k.place("patinated",Vector3(x,h+3.51,-3.),Vector3(3.1,.19,3.1),IRON)
	else:
		box(x-.91,h+1.15,-3.81,2.46,2.23,3.46,stucco)
		box(x-.91,h+2.31,-3.81,2.87,.18,3.9,FRAME,"steel")
		if lot%2:
			var mast := Vector3(x-.95,h+2.38,-3.8)
			beam(mast,mast+Vector3.UP*3.76,.073)
			for i in 5:
				beam(mast+Vector3(-1.27,2.+i*.385,0),mast+Vector3(.74,2.+i*.385,0),.046)
