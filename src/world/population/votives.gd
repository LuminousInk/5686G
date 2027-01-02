extends "res://world/population/pilgrim_kit.gd"

# The baked room retains its original walls and door collision. Set the
# fittings from its datum. The yard can be on a different terrain sample.
var floor_at: Vector3


func fill(yard) -> void:
	begin(yard,91241)
	floor_at = at(45.,-30.)
	limestone()
	service_wall(-PI*.5)
	service_wall(PI)
	porch()
	lining()
	beds()
	apse()
	east_arcade()
	end()


func limestone() -> void:
	for i in 8:
		var stagger := .191*(i%2)
		var y := .154+i*.529
		for j in 7:
			var p := floor_at+Vector3(4.208,y,(j-3)*1.126+stagger)
			var stone: String = QUARRY[(i*2+j+3)%7]
			k.place("flaking" if (i+j)%3 else "stone",p,Vector3(.128+rng.randf()*.081,.536,1.159),stone)
			var east := floor_at+Vector3((j-3)*1.168,y,4.206)
			if i>=6 or absi(j-3)>1:
				k.place("flaking",east,Vector3(1.143,.524,.176+rng.randf()*.076),QUARRY[(i*4+j)%7])
		if i==0 or i==6:
			k.place("stone",floor_at+Vector3(4.283,y,.0),Vector3(.238,.318,8.464),LINEN)
	for side: int in [-1,1]:
		var corner := floor_at+Vector3(4.226,2.041,3.881*side)
		k.place("timber",corner,Vector3(.313,4.419,.296),OAK)
		for j in 8:
			k.place("stone",corner+Vector3(.135,.491*j-1.783,0),Vector3(.338,.369,.473 if j%2 else .731),QUARRY[j%7])
		var bay := floor_at+Vector3(4.333,2.178,side*1.819)
		k.place("steel",bay,Vector3(.167,1.669,2.06),BLACK)
		for j in 5:
			k.place("timber",bay+Vector3(.103,.0,(j-2)*.374),Vector3(.103,1.605,.137),SCRAP[j])
		for j in 4:
			if j==2 and side<0:
				continue
			var plank := bay+Vector3(.197,.407*(j-1.5),.136*cos(j))
			k.place("timber",plank,Vector3(.12,.327,2.21),SCRAP[j+1],Basis(Vector3.RIGHT,.121*sin(j*1.41)))
		beam(bay+Vector3(.262,-.557,-.993),bay+Vector3(.262,.821,1.039),.146,IRON,"timber")
		k.place("stone",bay-Vector3.UP*.94,Vector3(.588,.24,2.401),LINEN)
	var lip := floor_at+Vector3(.0,4.2,4.291)
	beam(lip-Vector3.RIGHT*4.611,lip+Vector3.RIGHT*4.61,.344,OAK,"timber")
	for j in 13:
		var x := (j-6)*.717
		var p := lip+Vector3(x,.074,-4.075)
		var rusty: String = SCRAP[(j+2)%6] if j%3 else IRON
		k.place("steel",p,Vector3(.719,.093,9.284+.218*sin(j)),rusty)
		k.place("steel",p+Vector3(.308,.091,0),Vector3(.065,.114,9.09),IRON)
		beam(p+Vector3(0,-.39,4.319),p+Vector3(0,-.29,4.787),.154,OAK,"timber")
	var vent := floor_at+Vector3(1.914,4.398,-1.518)
	cooler(vent,.801)
	var flue := floor_at+Vector3(-1.39,4.38,-3.11)
	beam(flue,flue+Vector3.UP*2.12,.368,IRON,"patinated")
	k.place("patinated",flue+Vector3.UP*2.196,Vector3(.669,.184,.669),COAL)
	wire(flue+Vector3.UP,at(40.94,-35.21,7.594),.861,.036)


func porch() -> void:
	var door := floor_at+Vector3(0,0,4.332)
	for side: int in [-1,1]:
		var foot := door+Vector3(side*1.451,-.161,.0)
		var top := foot+Vector3(0,3.636,.123)
		beam(foot,top,.312,OAK,"timber")
		beam(foot+Vector3.UP*2.239,top+Vector3(.0,-.169,1.361),.163,IRON)
		beam(top,top+Vector3(0,-.37,1.547),.211,OAK,"timber")
		for h: float in [.436,.596,2.269,3.084]:
			k.place("steel",foot+Vector3.UP*h,Vector3(.394,.13,.432),RUST)
		var q := door+Vector3(2.899*side,3.414,.236)
		lamp_cage(q,.0,.196)
		beam(q,q-Vector3.BACK*.43,.073,IRON)
		for j in 3:
			k.place("timber",door+Vector3(side*(1.849+j*.909),.658,.083),Vector3(.863,1.699,.247),SCRAP[j+1])
	gantry(door+Vector3(-2.18,2.98,1.551),door+Vector3(2.18,2.98,1.551),.33,6,.063,COAL)
	for j in 8:
		var p := door+Vector3((j-3.5)*.58,3.514,.888)
		k.place("steel",p,Vector3(.59,.098,2.18),TABARD if j%3 else OXIDE,Basis(Vector3.RIGHT,.209))
	site.plank_sign(door+Vector3(0,3.064,1.711),"INFIRMARY",3.896,COAL,0.,.66)
	crossing(door+Vector3(2.932,2.19,.197),0.,1.181,TABARD)
	fabric(door+Vector3(-2.919,3.041,.154),.013,1.131,2.389,123)
	wire(door+Vector3(1.44,3.477,1.491),at(44.81,-20.94,2.32),.603,.037,true)
	var sign := floor_at+Vector3(4.606,2.243,.0)
	fabric(sign+Vector3.UP*1.54,PI*.5,1.286,3.147,79)
	beam(sign+Vector3.UP*1.998,sign+Vector3(-.597,1.998,0),.171,OAK,"timber")


func beds() -> void:
	for side: int in [-1,1]:
		# The central aisle remains wide enough to pass between the legs.
		var bed := floor_at+Vector3(2.563*side,.098,.616*side)
		var yaw := -.054*side
		stretcher(bed,yaw,TABARD if side<0 else MOSS,side>0)
		site.shape(bed+Vector3.UP*.319,Vector3(.848,.656,2.17),Basis(Vector3.UP,yaw))
		var top := floor_at+Vector3(3.473*side,3.559,-.436)
		for j in 6:
			var z := .367*j
			k.place("timber",top+Vector3(0,-1.337,z),Vector3(.067,2.777,.357),
				"693837" if j%2 else TABARD,Basis(Vector3.UP,.171*sin(j)))
		beam(top-Vector3.BACK*.378,top+Vector3.BACK*2.579,.108,STEEL)
		for h: float in [.55,2.44]:
			beam(top+Vector3(.0,-h,-.206),top+Vector3(.0,-h,2.013),.087,STEEL)
		var shelf := floor_at+Vector3(2.914*side,0.,-2.46*side)
		for j in 3:
			var r := shelf+Vector3(0,.312+.593*j,0)
			k.place("timber",r,Vector3(.85,.093,1.408),SCRAP[j+2])
			for i in 5:
				var p := r+Vector3(-.086*side,.046,(i-2)*.263)
				if (j+i+side)%4:
					flask(p,.149+.041*((j+i)%2),i+j)
		for edge: float in [-.673,.673]:
			k.place("timber",shelf+Vector3(0,.871,edge),Vector3(.846,1.668,.096),COAL)
		site.shape(shelf+Vector3.UP*.803,Vector3(.85,1.606,1.434))
		# The two original votive lights now have visible fittings.
		var hanger := floor_at+Vector3(2.*side,2.822,-.802)
		beam(hanger,hanger+Vector3.UP*1.278,.036,IRON)
		lamp_cage(hanger,.672,.139)
	for i in 11:
		var q := floor_at+Vector3(-.03,.115,(i-5)*.542+.663)
		k.place("timber",q,Vector3(1.717,.021,.54),OAK if i%3 else SCRAP[2])
		for dx: float in [-.724,.724]:
			k.place("steel",q+Vector3(dx,.017,.0),Vector3(.047,.022,.537),LINEN)


func flask(p: Vector3,w: float,i: int) -> void:
	var tint: String = [MOSS,OXIDE,GLASS,LINEN][i%4]
	k.place("patinated",p+Vector3.UP*w*.713,Vector3(w,w*1.43,w),tint)
	k.place("patinated",p+Vector3.UP*w*1.472,Vector3(w*.461,w*.796,w*.461),tint)
	k.place("patinated",p+Vector3.UP*w*1.856,Vector3(w*.548,w*.261,w*.548),IRON)
	k.place("drum",p+Vector3.UP*w*.756,Vector3(w*1.027,w*.526,w*1.027),LINEN)


func apse() -> void:
	for side: int in [-1,1]:
		var wall := floor_at+Vector3(1.813*side,3.636,-3.734)
		beam(wall-Vector3.RIGHT*.817,wall+Vector3.RIGHT*.817,.124,COAL,"timber")
		fabric(wall-Vector3.UP*.076,0.,1.146,2.469,47+side)
		for j in 5:
			var x := side*(.611+.147*j)
			var h := .293+.077*cos(j*2.38)
			var candle := floor_at+Vector3(x,1.218,-3.358+sin(j)*.189)
			beam(candle,candle+Vector3.UP*h,.091,BONE,"patinated")
			k.place("beacon",candle+Vector3.UP*(h+.051),Vector3(.067,.106,.067),LAMP)
		beam(wall+Vector3(1.74*side,.18,.314),wall+Vector3(-.111*side,-.649,.442),.178,OAK,"timber")
	var book := floor_at+Vector3(0,1.271,-3.169)
	k.place("timber",book,Vector3(.719,.136,.479),COAL,Basis(Vector3.RIGHT,.169))
	for j in [-1,1]:
		var b := Basis.from_euler(Vector3(.169,0,.097*j))
		k.place("stone",book+Vector3(.166*j,.097,0),Vector3(.334,.049,.446),LINEN,b)


func east_arcade() -> void:
	# Brace a broken lookout against the piers of the east walk.
	var a := at(66.89,-35.661,6.036)
	var b := at(66.89,-19.561,6.036)
	beam(a,b,.198,OAK,"timber")
	for j in 4:
		var pier := at(67.891,-34.493+5.*j,5.94)
		beam(pier,pier+Vector3(-2.91,.071,.0),.184,OAK,"timber")
		beam(pier-Vector3.UP*1.013,pier+Vector3(-1.761,0,0),.173,OAK,"timber")
	for j in 7:
		var p := a.lerp(b,j/6.)
		if j!=2:
			beam(p,p+Vector3(-2.044,.036,.04),.218,SCRAP[j%6],"timber")
			beam(p+Vector3(.991,-1.117,.0),p+Vector3(-1.616,0,.0),.142,COAL,"timber")
			var mast := p+Vector3(-1.782,1.478-.269*sin(j),.11)
			beam(p+Vector3(-1.796,0.,0),mast,.116,IRON)
			if j in [0,3,4,5]:
				wire(mast,mast+Vector3(0,0,2.702),.237,.059)
	for j in 31:
		if j in [6,7,8,9,11,12,25,29]:
			continue
		var p := a.lerp(b,(j+.5)/31.)+Vector3(-.879,.153,.0)
		var angle := -.089*sin(j) if j!=10 else .861
		k.place("timber",p,Vector3(2.289,.156,.504),SCRAP[j%6],Basis(Vector3.BACK,angle))
	fabric(b+Vector3(-1.044,1.001,-2.35),-1.318,2.69,4.616,83)
	wire(a+Vector3(-1.982,.82,0.),at(62.12,-39.,11.51),.812,.051)
	wire(b+Vector3(-1.81,1.32,.0),at(68.511,-8.545,11.697),1.461,.047,true)
	wreckage(65.648,-31.114,1.971,14,false)


func lining() -> void:
	# Old hexagonal nave tiles were pulled up for roof ballast. Replacement
	# caliche slabs and a runner are just above the top of the baked floor.
	var tile := ["6c6254","8d7055","867357","917860","6b5746","80674f"]
	for i in 13:
		for j in 12:
			var p := floor_at+Vector3((i-6)*.61,.091,(j-5.5)*.649)
			var tint: String = tile[rng.randi()%6]
			k.place("flaking",p,Vector3(.604,.02,.643),tint,Basis(Vector3.UP,.012*sin(i*j*1.61)))
	for i in 12:
		var x := (i-5.5)*.642
		var p := floor_at+Vector3(x,4.049,0)
		k.place("timber",p,Vector3(.625,.131,7.841),SCRAP[i%6])
		for side: int in [-1,1]:
			var q := floor_at+Vector3(x,1.982,3.818*side)
			# Keep the full 2.52 m doorway in the north-facing view too.
			if side>0 and absf(x)<1.23:
				q += Vector3.UP*1.531
				k.place("timber",q,Vector3(.647,1.093,.117),COAL)
				continue
			k.place("flaking",q,Vector3(.642,4.117,.051),QUARRY[(i+1)%7])
			for j in 3:
				var stone := q-Vector3(0,1.711-.336*j,.063*side)
				k.place("stone",stone,Vector3(.621,.318,.124),tile[(i*2+j)%6])
			var trim := q-Vector3(0,.812,.061*side)
			k.place("timber",trim,Vector3(.648,.166,.17),OAK)
	for side: int in [-1,1]:
		for j in 11:
			var q := floor_at+Vector3(side*3.843,2.041,(j-5)*.712)
			k.place("flaking",q,Vector3(.054,4.149,.717),QUARRY[(j+3)%7])
			k.place("timber",q-Vector3.UP*1.479,Vector3(.189,1.296,.706),SCRAP[j%6])
		for z: float in [-2.6,.0,2.6]:
			var p := floor_at+Vector3(side*3.629,3.907,z)
			beam(p+Vector3.DOWN*1.332,p-Vector3.RIGHT*1.241*side,.178,OAK,"timber")
			for h: float in [.479,1.418]:
				k.place("steel",p-Vector3.UP*h,Vector3(.413,.137,.367),IRON)
			wire(p+Vector3.DOWN*.606,p-Vector3.RIGHT*3.63*side,.238,.031)
		var plate := floor_at+Vector3(1.314*side,.604,-2.887)
		k.place("timber",plate,Vector3(.226,1.161,.156),OAK)
		for j in 3:
			k.place("steel",plate+Vector3.UP*(.389*j-.353),Vector3(.24,.111,.167),RUST)
	for j in 8:
		var p := floor_at+Vector3((j-3.5)*.31,.58,-2.861)
		k.place("timber",p,Vector3(.305,1.038,.093),SCRAP[(j+1)%6])
	for h: float in [.207,1.034]:
		var p := floor_at+Vector3(0,h,-2.779)
		beam(p-Vector3.RIGHT*1.416,p+Vector3.RIGHT*1.416,.122,COAL,"timber")
	crossing(floor_at+Vector3(0,.603,-2.746),0.,.684,LINEN)
	# Grit accumulates at the threshold and in the outside corners.
	for i in 92:
		var x := rng.randf_range(-1.262,1.262)
		var z := 3.871-rng.randf_range(.06,.982)
		if i%3!=1:
			x = (3.327+.423*x)*(1 if i%2 else -1)
			z = rng.randf_range(-3.425,3.728)
		var r := rng.randf_range(.019,.136)
		var p := floor_at+Vector3(x,.112,z)
		k.place("scree"+str(i%6),p,Vector3(r,r*.441,r*.769),tile[i%6],Basis(Vector3.UP,i*1.237))


# The ward used to meet a solid wall. Both the west gallery and the new
# return behind the altar can now see the other sides of the old shell.
func service_wall(yaw: float) -> void:
	var west := yaw<0.
	var r := Basis(Vector3.UP,yaw)
	var start_at := floor_at+r.z*4.207
	for j in 8:
		var y := .161+j*.527
		for i in 8:
			var q := start_at+r*Vector3((i-3.5)*1.039+.101*(j%2),y,.0)
			var tint: String = QUARRY[(i+j*3)%7]
			k.place("flaking",q,Vector3(1.034,.52,.173+.035*sin(i)),tint,r)
		if j in [0,1,6]:
			k.place("stone",start_at+r*Vector3(.0,y,.099),Vector3(8.513,.169,.181),LINEN,r)
	for side: int in [-1,1]:
		var corner := start_at+r.x*3.959*side
		k.place("timber",corner+r.y*2.073,Vector3(.214,4.242,.362),OAK,r)
		for i in 9:
			var pier := corner+r*Vector3(.0,.117+.469*i,.141)
			k.place("flaking",pier,Vector3(.429 if i%2 else .679,.453,.249),QUARRY[i%7],r)
		var bay := start_at+r*Vector3(2.139*side,2.093,.136)
		k.place("stone",bay,Vector3(2.465,2.123,.089),BLACK,r)
		for sill: int in [-1,1]:
			var lip := bay+r*Vector3(0,1.039*sill,.082)
			k.place("stone",lip,Vector3(2.734,.218,.311),LINEN,r)
			k.place("timber",bay+r*Vector3(1.181*sill,0,.052),Vector3(.147,2.071,.154),OAK,r)
		for i in 9:
			var bar := bay+r*Vector3(.248*(i-4),.0,.094)
			k.place("steel",bar,Vector3(.048,1.964,.063),IRON,r)
		if side>0 and west:
			site.plank_sign(bay+r*Vector3(0,.73,.154),"DISPENSARY",2.031,TABARD,yaw,.423)
			for i in 4:
				var jar := bay+r*Vector3(-.797+i*.271,-.896,.104)
				flask(jar,.138+.023*sin(i),i)
			continue
		for j in 6:
			if j==1 and side==1:
				continue
			var plank := bay+r*Vector3(0,.293*(j-2.5),.164)
			k.place("timber",plank,Vector3(2.304,.261,.086),SCRAP[j],r)
		beam(bay+r*Vector3(-1.176,.872,.221),bay+r*Vector3(1.066,-.67,.237),.121,COAL,"timber")
	var header := start_at+r*Vector3(.0,4.051,.051)
	k.place("timber",header,Vector3(8.851,.227,.379),OAK,r)
	var bracket := header+r*Vector3(0,-.214,.247)
	beam(bracket-r.z*.52,bracket,.09,IRON)
	beam(bracket,bracket-r.y*.779,.037,IRON)
	lamp_cage(bracket-r.y*.801,yaw,.131)
	crossing(start_at+r*Vector3(.0,1.926,.142),yaw,1.424,TABARD)
