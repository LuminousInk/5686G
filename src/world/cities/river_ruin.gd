extends "res://world/towns/fittings.gd"

# Coordinates on the canal-facing wall. Depth is measured back into
# the shop. Keep all ground debris outside the two lanes used by Night Mail.
const ROTTEN := "654127"
const CHAR := "28201a"
const COAL := "49372a"
const CEMENT := "ad9475"
const OXIDE := "6d3925"
const WASH := ["b8926a","866959","a89072","b89e79","9c7552","846753"]
const BURNT := [2,6,9,11]
var side: int
var lot: int
var levels: int
var mirror: float
var angle: Basis


func point(x: float,y: float,d: float) -> Vector3:
	return Vector3(side*(10.4+d),y,x*mirror)


func panel(x: float,y: float,d: float,w: float,h: float,t: float,tint: String,
		style := "spall",tilt := 0.) -> void:
	k.place(style,point(x,y,d),Vector3(w,h,t),tint,angle*Basis(Vector3.BACK,tilt))


func build(kit,id: int,bank: int,height: float) -> void:
	start(kit,Vector3.ONE)
	lot = id
	side = bank
	levels = int(height/3.6)
	mirror = 1. if bank==1 else -1.
	angle = Basis(Vector3.UP,-side*PI*.5)
	rng.seed = 2360+lot*37
	var broken := lot in BURNT
	var tone: String = WASH[(lot*5)%6]
	if broken:
		collapse(height,tone)
	else:
		panel(0,height*.5,4.,13.95,height,8.,tone)
		k.boxes.append([point(0,height*.5,4.),Vector3(8.,height,13.95)])
		panel(0,height,4.,13.95,.38,8.6,OXIDE,"brick")
	for layer in levels:
		if broken and layer>=2:
			continue
		var y := 2.+3.6*layer
		var balcony := layer>0 and (lot+layer)%4!=0
		for i in 6:
			var x := -5.66+i*2.26
			var blocked := posmod(i*7+layer*9+lot*19,13)
			var w := 1.57 if lot%3 else 1.81
			opening(x,y,w,blocked,layer)
		if balcony:
			walkway(y-1.51,layer)
	smoke(tone,broken)
	if lot in [0,3,5,8,10]:
		brace(3.53 if lot%2 else -3.48,minf(height-.2,9.9))
	if lot%3!=1:
		weather(-1 if lot%2 else 1)
	awning()
	broken_stone(broken)


func opening(x: float,y: float,w: float,kind: int,storey: int) -> void:
	var black := "1e1a15" if kind%2 else "1a2220"
	var trim := "624432" if lot%3 else "39372f"
	panel(x,y,-.054,w+.14,2.61,.23,COAL,"timber")
	panel(x,y,-.172,w,2.46,.045,black,"steel")
	panel(x,y-1.32,-.137,w+.35,.18,.384,CEMENT if kind%3 else COAL)
	if kind%4!=0:
		panel(x,y+1.35,-.098,w+.25,.166,.295,OXIDE if lot%2 else CEMENT,"brick")
	if kind in [0,4,6,7] or (lot==6 and storey==1):
		# Cannibalised sheet roof, with the mullion still showing.
		for j in 7:
			var t: String = [COAL,OXIDE,"684e40","615748"][posmod(j/3+lot+kind,4)]
			var h := rng.randf_range(1.51,2.3)
			panel(x+(j-3)*w*.143,y-.84+h*.39,-.239,w*.145,h,.051,t,"steel",.05)
			panel(x+(j-3.51)*w*.143,y-.84+h*.39,-.289,.054,h,.093,t,"steel",.05)
		panel(x,y-.37,-.327,w+.28,.224,.092,ROTTEN,"timber",-.13)
	else:
		if kind!=3:
			panel(x,y+.53,-.234,w,.093,.125,trim,"timber")
		panel(x+.031,y,-.232,.079,2.36,.08,trim,"timber",.017 if kind%2 else 0.)
		if kind<=8 or lot==10 and storey==2:
			for j in 2+kind%2:
				panel(x,y-.78+j*.61,-.29-.05*j,w+.19,.29,.122,ROTTEN if j%2 else "8d6040","timber",rng.randf_range(-.47,.34))
		elif kind==12:
			panel(x-.3,y+.44,-.217,.49,1.05,.056,"b5804c")
			for bx in [-.61,.04]: panel(x+bx,y,-.27,.11,2.35,.093,IRON,"steel")
		elif kind==11 and storey:
			panel(x+.13,y-.91,-.46,.936,.594,.772,IRON,"steel")
			for j in 5:
				panel(x+.11,y-1.04+j*.072,-.875,.74,.045,.066,BLACK)
	if kind==5 or kind==2:
		panel(x+.79,y-.28,-.392,.34,2.2,.142,OXIDE,"timber",.14)


func collapse(h: float,tone: String) -> void:
	# A saw-toothed party wall behind broken floor plates. The fire ran
	# from the river side into the bar and left half the service stair.
	var base := 7.6
	panel(0,base*.5,4.,13.95,base,8.,COAL if lot==6 else tone)
	k.boxes.append([point(0,base*.5,4.),Vector3(8.,base,13.95)])
	var collapse_end := -1 if lot==11 or lot==6 else 1
	for j in 14:
		var x := (j-6.5)*collapse_end
		var pillar := (1.-smoothstep(.5,9.,float(j)))
		var top := base+maxf(.23,(h-base-.69)*pillar+rng.randf_range(-.91,1.54))
		var rise := top-base
		panel(x,base+rise*.5,7.27,.997,rise,1.46,CHAR if j%2 else COAL,"brick")
		if j<6 or j%4==0:
			var remain := maxf(.42,rise*rng.randf_range(.51,.99))
			panel(x,base+remain*.5,1.49,.991,remain,1.19,COAL if j%2 else OXIDE,"brick")
			panel(x,base+remain,1.23,1.078,.36,1.48,tone,"spall",rng.randf_range(-.32,.29))
		for n in rng.randi_range(1,3):
			beam(point(x+.24*n,top-.52,7.27),point(x-.19+.44*n,top+rng.randf_range(.29,1.55),6.92),.049,CHAR)
	for layer in range(2,levels):
		var y := 3.6*layer+.44
		var split := -1.61 if layer==2 else -3.83
		panel((split-.94)*collapse_end,y,3.7,6.31 if layer==2 else 4.12,.418,7.72,COAL)
		panel((split+2.3)*collapse_end,y-.29,3.14,3.66,.36,5.87,CHAR,"spall",-.18*collapse_end)
		for i in 3:
			panel((-6.+2.66*i)*collapse_end,y+1.77,5.71,.339,3.66,.41,CHAR,"steel")
		beam(point(-5.71*collapse_end,y+.24,2.1),point(2.78*collapse_end,y+2.37,5.71),.29,CHAR)
		for j in range(-5,3):
			beam(point(j*collapse_end,y,1.7),point((j-.24)*collapse_end,y-.32,-1.13),.115,COAL)
	for j in 39:
		var x := rng.randf_range(-6.62,6.62)
		var center := point(x,base+rng.randf_range(-.1,.31),rng.randf_range(.15,6.36))
		var b := Basis(Vector3.UP,rng.randf_range(-1.4,1.4))*Basis(Vector3.RIGHT,rng.randf_range(-.47,.65))
		k.place("scree"+str(j%3),center,Vector3(.59,.72,1.1),WASH[j%6],b)
	beam(point(6.,base,2.),point(2.53,base+4.26,2.73),.314,CHAR)
	wire(point(2.53,base+4.21,2.73),point(-4.75,base+1.28,3.7),2.15,.046)


func walkway(y: float,layer: int) -> void:
	var split := (lot*7+layer*9)%7
	var bent := (lot+layer)%3!=0 or lot in BURNT
	var tone := COAL if lot in BURNT else OXIDE
	for j in 7:
		var x := (j-3)*1.93
		if bent and j==split:
			var a := .81 if split>2 else -.62
			panel(x,y-.56,-.78,1.89,.192,1.63,tone,"spall",a)
			beam(point(x-.76,y-.03,-1.42),point(x+.61,y-1.59,-1.52),.088,CHAR)
			continue
		panel(x,y,-.78,1.94,.204,1.66,tone,"spall")
		panel(x,y+1.08,-1.546,1.98,.076,.071,CHAR,"steel")
		panel(x,y+.26,-1.546,1.93,.068,.081,COAL,"steel")
		for q in 5:
			var angle2 := rng.randf_range(-.43,.36) if j==split+1 else .0
			panel(x+(q-2)*.389,y+.63,-1.54,.061,.95,.064,IRON,"steel",angle2)
		if (j+lot+layer)%3==0:
			panel(x,y+.61,-1.63,1.95,.92,.06,OXIDE if j%2 else IRON,"steel",.056)
			panel(x,y+.59,-1.72,2.,.17,.079,COAL,"timber",-.29)
		beam(point(x,y-.97,0),point(x,y-.11,-1.41),.092,COAL)


func smoke(tone: String,burnt: bool) -> void:
	# Elongated dark fans over fired windows and collapsed parapets.
	var count := 18 if burnt else 6
	var start_x := rng.randf_range(-4.71,4.71)
	for i in count:
		var x := start_x+rng.randf_range(-1.92,1.92)
		var h := rng.randf_range(.32,1.67)
		panel(x,3.34+.46*h,-.035,rng.randf_range(.09,.53),h,.108,COAL if burnt else ROTTEN,"brick",.052)
		if burnt: panel(x,7.1,-.038,.436,rng.randf_range(.22,1.23),.104,CHAR if i%3 else tone,"brick")


func brace(x: float,h: float) -> void:
	for j in [-1.,1.]:
		var p := point(x+1.49*j,.39,-.66)
		beam(p,p+Vector3.UP*h,.154,ROTTEN,"timber")
		beam(p+Vector3.UP*2.3,point(x-1.49*j,5.72,-.68),.121,COAL,"timber")
		beam(p+Vector3.UP*5.78,point(x-1.49*j,h-.39,-.68),.118,ROTTEN,"timber")
	for y in [3.49,5.92,h-.41]:
		panel(x,y,-.84,3.37,.173,1.83,CHAR,"timber")
		panel(x,y-.211,-1.65,3.3,.29,.149,OXIDE,"steel")
		if y>4.:
			for j in 7:
				panel(x+(j-3)*.41,y+.46,-1.64,.439,1.+rng.randf_range(-.173,.171),.064,
					IRON if j%4 else RUST,"steel",.019)
	wire(point(x-1.6,h-.21,-1.62),point(x+1.6,h-.21,-1.62),.84,.038)


func weather(end: int) -> void:
	var top := point(6.02*end,6.79,-.36)
	var low := point(-6.06*end,4.67,-1.03)
	wire(top,low,2.11,.043)
	wire(top-Vector3.UP*.33,low,2.77,.061)
	for i in 6:
		var p := top+Vector3.UP*(i-5)*1.14
		panel(6.02*end,p.y,-.334,.36,.114,.42,COAL,"steel")
	beam(top,point(6.02*end,.42,-.36),.173,RUST,"patinated")


func awning() -> void:
	var skip := (lot*7+4)%15
	var paint: String = [OXIDE,"554f3d","765136","4e5b52","75312a","955927"][lot%6]
	for j in 19:
		if lot in [6,9] or abs(j-skip)<2 or (lot*7+j)%11==0:
			continue
		var pitch := rng.randf_range(.56,1.14) if j==skip+2 or j%11==5 else .24
		var length := rng.randf_range(1.62,2.51) if lot in BURNT else 2.88
		var half := length*.5
		var p := point(.55*(j-9),3.64-half*sin(pitch),-half*cos(pitch))
		k.place("spall",p,Vector3(length,.069,.553),paint if j%5 else "90714d",Basis(Vector3.BACK,side*pitch))
	for x in [-5.,0.,5.]:
		beam(point(x,3.62,-.26),point(x,2.92,-2.44),.068,COAL)


func broken_stone(destroyed: bool) -> void:
	var count := 42 if destroyed else 19
	for j in count:
		var x := rng.randf_range(-6.94,6.94)
		var depth := rng.randf_range(-1.08,-.071)
		var q := rng.randf_range(.08,.53) if j%3 else .123
		var p := point(x,.353+q*.12,depth)
		var b := Basis(Vector3.UP,rng.randf_range(-PI,PI))*Basis(Vector3.RIGHT,rng.randf_range(-.51,.48))
		k.place("brick" if j%3 else "scree"+str(j%3),p,Vector3(q*1.54,q*.68,q),WASH[j%6],b)
