class_name YardNests
extends RefCounted

# Sniper nests on top of the water tower and across the gantry crane. Each belongs to the stretch of wall beside it:
# battlements put the nest up, the gun wall gives its marksman the better rifle. The ladder is for the player too.
const NESTS := {
	"South train, east":{"name":"water tower nest","at":Vector3(9.2,8.24,18.6),"post":Vector3(0,.1,1.25),"foot":Vector3(9.2,.05,15.3),"land":Vector3(0,.15,-.9)},
	"Container row, south":{"name":"gantry nest","at":Vector3(34,7.12,1.0),"post":Vector3(.75,.1,-.9),"foot":Vector3(34,.05,7.5),"land":Vector3(0,.15,3.4)}}
const RIFLE := [{"count":1,"damage":34,"range":58,"ticks":130,"wage":0,"title":"Marksman"},{"count":1,"damage":46,"range":66,"ticks":110,"wage":0,"title":"Marksman"}]


static func of(plot: Dictionary) -> Dictionary:
	# These towers only stand at the new coordinates after full freight dressing.
	if not YardMoves.ready():
		return {}
	return NESTS.get(plot.name,{}) if plot.get("yard_layout")=="claude_long" else {}


# Called whenever the garrison is posted. Returns who stands where: [plot, spot, rifle].
static func settle(guards: Node3D, plots) -> Array:
	var posts := []
	for i in plots.sites.size():
		var row := of(plots.plan.plots[i])
		if row.is_empty():
			continue
		var tier := int(plots.sites[i].tier) if plots.sites[i].building and not plots.harm.wrecked(i) else 0
		var id := "Nest%d" % i
		var old := guards.get_node_or_null(id)
		if old and old.get_meta("tier")!=tier:
			old.free()
			old = null
		if tier<2:
			continue
		if not old:
			raise(guards,id,row,tier,plots.plan.factions.yard)
		if not plots.tier(i).is_empty():
			posts.append([i,row.at+row.post,RIFLE[tier-2]])
	return posts


static func raise(guards: Node3D, id: String, row: Dictionary, tier: int, paint: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.name = id
	body.position = row.at
	body.set_meta("tier",tier)
	guards.add_child(body)
	var kit := BuildWorks.new(paint,"nest",tier)
	if row.at.y>8:
		tower(kit,tier)
	else:
		gantry(kit,tier)
	YardShop.mount(body,kit,paint)
	rung(body,Vector3(0,-row.at.y+1.2,row.foot.z-row.at.z+(.75 if row.at.y>8 else -1.15)),Vector3(.7,2.4,.3),row.at+row.land,true)
	var hatch: Vector3 = row.land+(Vector3(0,.35,-1.35) if row.at.y>8 else Vector3(0,.35,1.6))
	rung(body,hatch,Vector3(.8,1.0,.3),row.foot,false)


# Something to look at and use at either end of a ladder.
static func rung(body: Node3D, at: Vector3, size: Vector3, to: Vector3, up: bool) -> void:
	var hold := StaticBody3D.new()
	hold.position = at
	hold.set_meta("climb",to)
	hold.set_meta("up",up)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	hold.add_child(shape)
	body.add_child(hold)


static func climb(game, hold: Node) -> bool:
	game.player.velocity = Vector3.ZERO
	game.player.position = hold.get_meta("climb")
	game.player.reset_physics_interpolation()
	return true


# Waist-high scrap iron with sandbags behind it, open where the ladder comes up.
static func parapet(kit: BuildWorks, w: float, d: float, gap: float) -> void:
	for row in [[0.0,d*.5,0.0,w],[0.0,-d*.5,180.0,w],[w*.5,0.0,90.0,d],[-w*.5,0.0,-90.0,d]]:
		kit.push(row[0],.1,row[1],row[2])
		var long: float = row[3]
		var open: bool = signf(row[1])==signf(gap) and row[2] in [0.0,180.0]
		for side: float in ([-1.0,1.0] if open else [0.0]):
			var wide := (long-1.0)*.5 if open else long
			kit.push(side*(wide*.5+.5),0,0)
			kit.box("rust",0,0,0,wide,.95,.05)
			var ribs := maxi(2,roundi(wide/.5))
			for n in ribs:
				kit.box(["oldzinc","rust","steel"][n%3],(n+.5)*wide/ribs-wide*.5,.06+.03*(n%2),.045,wide/ribs-.03,.86,.04)
			kit.box("tie",0,.93,0,wide,.07,.12)
			if not open:
				kit.bags(0,-.3,wide-.7,3)
			kit.solid(0,0,0,wide,1.0,.14)
			kit.pop()
		kit.pop()


static func deck(kit: BuildWorks, w: float, d: float) -> void:
	var count := roundi(w/.28)
	for n in count:
		kit.box("wood" if n%4 else "tie",(n+.5)*w/count-w*.5,.02+.01*(n%3),0,w/count-.02,.06,d+.12*(n%2))
	for z: float in [-d*.42,0.0,d*.42]:
		kit.box("tie",0,-.14,z,w+.1,.16,.16)
	kit.solid(0,-.02,0,w,.12,d)


static func canopy(kit: BuildWorks, w: float, d: float, z: float) -> void:
	for x: float in [-w*.5,w*.5]:
		for side: float in [-d*.5,d*.5]:
			kit.box("tie",x,.1,z+side,.1,2.25 if side>0 else 2.05,.1)
	kit.push(0,0,z)
	kit.slope("oldzinc",w+.5,d+.6,2.2,.28,"rust","tie",false)
	kit.pop()


static func common(kit: BuildWorks, x: float, z: float, tier: int) -> void:
	kit.crate(x,z,.55,.1,18)
	kit.crate(x+.1,z,.32,.65,40,"dark")
	kit.lamp(x,2.05,z,"glow",1.2,7.0)
	if tier>2:
		# A work lamp off a locomotive, turned on the road.
		kit.tube("iron",Vector3(-x,.1,z),Vector3(-x,1.25,z),.05,-1,8)
		kit.tube("dark",Vector3(-x,1.4,z-.16),Vector3(-x,1.4,z+.2),.15,.24,14)
		kit.ball("glow",Vector3(-x,1.4,z+.2),Vector3(.2,.2,.05),0,5,12)


static func tower(kit: BuildWorks, tier: int) -> void:
	deck(kit,4.6,4.6)
	parapet(kit,4.6,4.6,-1.0)
	canopy(kit,3.4,2.4,.9)
	common(kit,1.5,.2,tier)
	# Struts back to the rim of the tank.
	for a in 8:
		var way := Vector3(cos(a*TAU/8),0,sin(a*TAU/8))
		kit.beam("tie",way*2.55+Vector3.DOWN*.1,way*2.12+Vector3.DOWN*1.5,.1)
	kit.ladder(0,-8.24,-2.55,9.3)
	kit.sign_board(0,.16,2.42,2.6,.7,"KEEP LOW",false,"dark","bone")


static func gantry(kit: BuildWorks, tier: int) -> void:
	# The nest sits over the east road; planks run back along the crane to the ladder.
	deck(kit,3.6,5.0)
	kit.push(0,0,3.75)
	deck(kit,1.7,2.6)
	for x: float in [-.85,.85]:
		kit.railing(Vector3(x,.05,-1.1),Vector3(x,.05,1.25),"iron",.95)
		kit.solid(x,.05,.1,.08,1.0,2.5)
	kit.pop()
	parapet(kit,3.6,5.0,1.0)
	canopy(kit,2.9,2.8,-.7)
	common(kit,-1.1,.9,tier)
	kit.ladder(0,-7.12,5.25,8.2)
	kit.push(1.82,.16,-.6,90)
	kit.sign_board(0,0,.03,3.0,.7,"MIND YOUR HEAD",false,"dark","bone")
	kit.pop()
