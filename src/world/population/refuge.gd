extends "res://world/population/pilgrim_kit.gd"

# The medical company is pinned down on the stage. Keep the stairs, centre
# aisle and the strip west of the railing clear for both Trial by Fire fights.
var deck_y: float


static func staff(yard,_key: String) -> void:
	new().fill(yard)


func fill(yard) -> void:
	begin(yard,280626)
	deck_y = at(-43.,-23.,.223).y
	tent()
	medical_post()
	broken_rail()
	guard_detail()
	ground()
	preload("res://world/population/convoy.gd").new().fill(site)
	preload("res://world/population/vine_rows.gd").new().fill(site)
	end()


func deck(x: float,z: float,h := 0.) -> Vector3:
	return Vector3(x,deck_y+h,z)


func post(p: Vector3,h: float,lean: float) -> Vector3:
	var top := p+Vector3(lean,h,-.161)
	beam(p-Vector3.UP*.644,top+Vector3.UP*.366,.166,COAL,"timber")
	for j in 3:
		var q := top+Vector3(0,.098*j,.0)
		beam(q,q+Vector3.UP*.051,.219,IRON)
	beam(p+Vector3(0,1.789,.0),p+Vector3(-.741,.017,-.764),.097,OAK,"timber")
	site.shape(p+Vector3.UP*1.466,Vector3(.219,2.917,.219))
	return top


func tent() -> void:
	var a := post(deck(-54.344,-27.932),3.726,-.112)
	var b := post(deck(-47.873,-27.836),4.221,.165)
	var c := post(deck(-48.513,-18.166),2.947,.19)
	var d := post(deck(-54.309,-17.386),3.319,-.194)
	var left := a.lerp(d,.424)+Vector3(.031,1.14,.068)
	var right := b.lerp(c,.461)+Vector3(.01,.857,.111)
	for p: Vector3 in [left,right]:
		var foot := deck(p.x,p.z)
		beam(foot,p+Vector3.UP*.344,.142,IRON)
		site.shape(foot+Vector3.UP*1.156,Vector3(.185,2.323,.185))
		beam(p,p+Vector3(.111,-.891,.878),.117,OAK,"timber")
		beam(p,p+Vector3(.111,-.891,-.878),.117,OAK,"timber")
	gantry(left-Vector3.UP*.313,right-Vector3.UP*.313,.317,8,.067,IRON)
	canvas(a,b,right,left,"815743",52,.463)
	canvas(left,right,c,d,"833530",56,.476)
	# A damaged roll-down privacy panel, open toward the hall.
	canvas(a-Vector3.UP*.31,left-Vector3.UP*1.23,left-Vector3.UP*3.211,
		a-Vector3.UP*2.821,"564539",45,.348)
	wire(d,at(-55.213,-13.463,3.77),.296,.051)
	beam(b,b+Vector3(0,1.71,-.072),.091,RUST)
	wire(b+Vector3.UP*1.659,at(-47.139,-29.112,5.506),.353,.061)
	wire(right+Vector3.UP*.135,deck(-32.192,-20.712,3.548),1.143,.032,true)
	wire(b+Vector3.UP*.135,deck(-32.192,-27.417,4.179),.931,.041)
	for p: Vector3 in [c,d]:
		lamp_cage(p-Vector3.UP*.468,.116,.142)
		beam(p,p+Vector3.DOWN*.426,.033,IRON)
	beam(d,c,.163,OAK,"timber")
	crossing(d+Vector3(.091,.844,.052),.21,2.016,LINEN)
	beam(d,d+Vector3.UP*1.567,.102,OAK,"timber")
	fabric(d+Vector3(.314,-.125,.162),.131,1.461,2.512,62)


func medical_post() -> void:
	for i in 3:
		var p := deck(-52.234-.164*i,-26.516+i*3.366)
		var yaw := 1.584-.108*i
		stretcher(p,yaw,MOSS if i%2 else TABARD,i==1)
		site.shape(p+Vector3.UP*.307,Vector3(.889,.614,2.172),Basis(Vector3.UP,yaw))
	var top := deck(-50.322,-18.231,.922)
	k.place("timber",top,Vector3(2.657,.143,.844),SCRAP[1],Basis(Vector3.UP,.112))
	for side: int in [-1,1]:
		var leg := top+Vector3(1.141*side,.0,-.129*side)
		for span: int in [-1,1]:
			beam(leg+Vector3(0,0,.314*span),leg+Vector3(0,-.993,-.283*span),.087,STEEL)
	site.shape(top-Vector3.UP*.453,Vector3(2.664,.984,.849),Basis(Vector3.UP,.112))
	site.plank_sign(top+Vector3(.061,-.313,.468),"TRIAGE",1.964,TABARD,.115,.477)
	for i in 3:
		var p := top+Vector3((i-1)*.819,.078,-.113*i+.122)
		var model: int = [76,71,68][i]
		if not Stock.place(site.body,model,p,.171*i,.544,91.):
			k.place("steel",p+Vector3.UP*.141,Vector3(.478,.281,.33),LINEN)
			crossing(p+Vector3(.0,.129,.17),0.,.219,BLOOD)
	for i in 6:
		var p := deck(-51.341+.157*i,-18.042,1.017)
		k.place("timber",p,Vector3(.129,.049,.194),LINEN,Basis(Vector3.UP,.276*cos(i*2.17)))
	bedside("porter-los-1","Novice Lupe",-50.287,-19.617,.29,
		"Stay low. They can see the whole floor through that gap in the roof.","aid",{
			"slavers":"A driver got through to San Antone. Mother Superia will be waiting for you.",
			"pilgrims":"The hall is clear. The Navarro crew still have the vineyard, beyond that west rail."})
	bedside("porter-bayou-1","Ezra Montoya",-50.013,-26.218,1.417,
		"That's my truck by the tracks. I left the red light on so the next driver would stop.","case",{
			"slavers":"We can tow her out now. No one rides in the back this time.",
			"pilgrims":"Look west. They took the last stretcher up into the vines."})
	bedside("rose-1","Sister Aurelia",-48.961,-22.157,.961,
		"We came up from the mission with a dozen empty beds. There's one left.","",{
			"deliverance":"I know that burn on your sleeve. Mother showed you how to hold Deliverance.",
			"slavers":"The last truck is ours again. Tell Mother Superia we'll bring everyone home.",
			"pilgrims":"Through the vines, west side. Navarro ran a cage wagon up that slope.",
			"vow":"Mother sent you? Keep them off the stairs while we move the wounded."})


func bedside(role: String,who: String,x: float,z: float,yaw: float,line: String,parcel: String,reports: Dictionary) -> void:
	var count: int = site.people.size()
	site.hire(role,who,x,z,yaw,line,"",parcel,deck_y-at(x,z).y)
	if site.people.size()>count:
		site.people.back().reports = reports


func broken_rail() -> void:
	# A section of wall made from piano backs and house planks stops short
	# of the open east side of the dance floor.
	var a := deck(-37.629,-16.721)
	var b := deck(-31.81,-17.151)
	for j in 10:
		var base := a.lerp(b,(j+.5)*.1)
		var h := 1.313+.21*sin(j*2.43)
		var r := Basis.from_euler(Vector3(rng.randfn(.0,.113),.069,.084*sin(j)))
		k.place("timber",base+Vector3.UP*h*.47,Vector3(.581,h,.151),SCRAP[j%6],r)
		if j%2:
			k.place("steel",base+Vector3(.141,.623,.083),Vector3(.053,1.112,.052),RUST,r)
	for y: float in [.31,.861]:
		beam(a+Vector3(0,y,.141),b+Vector3(0,y,.133),.123,OAK,"timber")
	for p: Vector3 in [a,b]:
		beam(p+Vector3(0,1.279,0),p+Vector3(-.176,-.018,-1.349),.182,OAK,"timber")
	site.shape(a.lerp(b,.5)+Vector3.UP*.611,Vector3(5.776,1.236,.277),Basis(Vector3.UP,.071))
	var high := post(deck(-32.269,-17.994),5.751,.477)
	wire(high,at(-30.42,-29.61,5.232),.87,.043)
	beam(high,high+Vector3(.429,-1.116,.96),.097,IRON)
	fabric(high+Vector3(.0,-.27,.38),-.243,1.853,3.369,61)
	lamp_cage(high+Vector3(.429,-1.221,.96),.0,.17)
	var table := deck(-33.617,-18.686)
	stretcher(table,-1.832,MOSS,true)
	site.shape(table+Vector3.UP*.299,Vector3(2.32,.596,.861),Basis(Vector3.UP,-.253))
	for i in 15:
		var q := deck(-33.98+rng.randf_range(-1.7,1.3),-21.02+rng.randf_range(-.93,.98))
		var angle := rng.randf_range(-.477,1.)
		k.place("timber",q+Vector3.UP*(.019+i*.017),Vector3(2.64-.116*i,.093,.231),SCRAP[i%6],Basis(Vector3.UP,angle))


func guard_detail() -> void:
	bedside("warden","Sister Leonor",-36.813,-19.164,.574,
		"Use the rail bed as cover. Leave the centre steps for the stretchers.","",{
			"slavers":"We found three more under the loading ramp. All breathing.",
			"pilgrims":"The west side is still taking fire. Stay clear of the red leaves."})
	bedside("porter-eden-2","Leigh Spence",-35.323,-23.451,-.939,
		"The lanterns went up for a dance. Now they mark the way in for ambulances.","aid",{
			"slavers":"I counted everyone out. Maybe we'll put those lights to a better use next year."})
	for j in 6:
		var p := deck(-32.452,-26.813+j*.62)
		var tone := MOSS if j%2 else BLOOD
		k.place("patinated",p+Vector3.UP*.71,Vector3(.431,1.43,.431),tone)
		k.place("round",p+Vector3.UP*1.385,Vector3(.424,.432,.43),tone)
		beam(p+Vector3.UP*1.463,p+Vector3.UP*1.77,.078,STEEL)
		k.place("drum",p+Vector3.UP*1.768,Vector3(.239,.068,.239),RUST)
	site.shape(deck(-32.452,-25.271,.721),Vector3(.51,1.491,3.658))
	# A fallen iron grille at the rear of the stage.
	var foot := deck(-37.546,-28.498)
	for j in 12:
		var p := foot+Vector3((j-6)*.239,.061,.0)
		beam(p,p+Vector3(-.439,1.118,-1.361),.044,STEEL)
	for j in 3:
		var p := foot+Vector3(-.219*j,.064+j*.559,-.683*j)
		beam(p-Vector3.RIGHT*1.484,p+Vector3.RIGHT*1.382,.061,RUST)


func ground() -> void:
	for side: int in [-1,1]:
		var start := -43.+side*7.857
		for j in 12:
			var x := start+side*(j-5.5)*.793
			var q := deck(x,-15.377,-.131)
			beam(q,at(x,-15.196,-.617),.276,OAK,"timber")
			if j%3==1:
				beam(q,at(x+.918,-14.714,.137),.136,STEEL)
		site.dust.gather(site,start,-14.576,2.714,64)
	wreckage(-33.361,-13.466,2.616,23,false)
	wreckage(-49.751,-14.291,1.349,11,false)
	bags.run(site,Vector2(-32.26,-12.461),Vector2(-35.48,-13.817),3)
	site.stack(-36.41,-14.216,.061,3)
	site.stack(-54.357,-14.601,.14,4)
	site.dust.gather(site,-40.721,-13.589,4.181,38)
