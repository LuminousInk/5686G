extends Control

const GOLD := Color("ffcd79")
const ALERT := Color("fc8266")
const BONE := Color("fff3dc")
const BASE := Color("0e171be9")
const TYPE := preload("res://beta/type/BarlowCondensed-Bold.ttf")
const OBJECTIVES := {"gate":"Front gate","no6":"Inspect No. 6","plot":"Build a plot","board":"Scout board","ledger":"Depot ledger",
	"drugs":"Medical supplies","locker":"Locker","mast":"Radio mast","loop":"Test drive","milepost":"Milepost","deacon":"Deacon",
	"envoy":"Envoy","ticket":"Talk to Ticket","dealer":"Talk to Dealer"}
var game
var mail
var track := 0
var target: Node3D
var range_m := -1.0
var place
var caption := ""
var last_hp := 100
var hurt := 0.0
var timer := 0.0
var aboard := false
var bypass := false


func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(delta):
	if not game or not visible:
		return
	if game.hp<last_hp:
		hurt = .4
	last_hp = game.hp
	timer -= delta
	if timer<=0 or hurt>0:
		timer = .066
		hurt = maxf(hurt-delta,0)
		update_target()
		queue_redraw()


func update_target():
	target = null
	place = null
	range_m = -1.
	if aboard!=game.car.driving:
		aboard = game.car.driving
		# An F2 press before boarding should not leave a stale truck
		# finder notice pinned over the first turn.
		if aboard and track==2 and game.message=="Track truck" and game.ttl:
			game.notify("F2   Change route   /   Southbound")
	var player = game.player
	if game.yard.defense.active:
		var nearest := INF
		for enemy in game.yard.defense.attackers:
			if not is_instance_valid(enemy) or not enemy.visible or not game.targets.has(enemy):
				continue
			var distance: float = player.position.distance_squared_to(enemy.position)
			if distance<nearest:
				nearest=distance
				target=enemy
				caption=enemy.get_meta("enemy").capitalize()
		return
	if track==3:
		return
	var line = line_test()
	if not line:
		bypass = false
	if line and not bypass and not (game.director.campaign and aboard):
		place = line.objective()
		caption = "West breaker" if place.x<0 else "East breaker"
		if line.switched==2:
			caption = "BRAZOS sign" if line.engaged else "No. 6 whistle"
		return
	if track==0 and game.car.driving and course():
		return
	if track==0 and game.director.campaign and story_goal():
		return
	if game.car.driving:
		drive()
		return
	if track==0 and mail:
		target=mail.nearest(300,true)
		if target:
			caption="Night Mail   %d/5"%mail.count()
			return
	if player.position.length()>75 or track==2:
		target=game.car
		caption="Find the truck"
	elif track==1 and not game.looted.has("locker"):
		target=game.get_parent().get_node("SupplyLocker")
		caption="Loot the locker"
	elif game.ticket.quest.stage=="inspect":
		target=game.get_parent().get_node("Locomotive6")
		caption="Inspect No. 6"
	elif game.ticket.quest.stage in ["available","report"]:
		target=game.get_parent().get_node("Ticket")
		caption="Talk to Ticket"
	else:
		target=game.armory.bench
		caption="Weapon bench"


func story_goal() -> bool:
	var story: Story = game.story
	if not story.tracked or not story.live(story.tracked):
		return false
	for token: String in story.stage_of(story.guide(story.tracked)).get("at",[]):
		if token.ends_with("?"):
			continue
		var at = story.locate(token)
		if at==null:
			continue
		var who := token.get_slice("!",0)
		if game.car.driving and who in ["milepost","loop","locker"] and crossing(game.car.position):
			return true
		place = at
		caption = OBJECTIVES.get(who,who.capitalize())
		return true
	return false


func line_test():
	var storm = game.get_node_or_null("Afterstorm")
	if storm and Thumbs.in_yard(game) and (storm.grid.engaged or storm.grid.show_engine()):
		return storm.grid
	return null


# A live line test is an optional detour. F2 goes back to the story before
# cycling through supplies and the truck. The quest itself never changes.
func selection() -> String:
	if line_test():
		if not game.car.driving and game.director.campaign and not bypass and track==1:
			bypass = true
			track = 0
			return "Track job"
		bypass = track!=0
		if not game.car.driving and not bypass:
			return "Track optional line test"
	if game.car.driving:
		return ["Track job","I-35   /   Northbound","I-35   /   Southbound","Tracker off"][track]
	return ["Track job","Track supplies" if not game.looted.has("locker") else "Locker empty","Track truck","Tracker off"][track]


func course() -> bool:
	var run: RoadRun = game.director.sites.live.get("loop")
	if not is_instance_valid(run) or not run.live or run.next>=run.points.size():
		return false
	if run.next==0 and crossing(game.car.position):
		return true
	place = run.points[run.next]
	caption = "Pilar   •   Gate %d/%d"%[run.next+1,run.points.size()]
	return true


# The siding blocks a straight launch. Bearings follow the pass between
# the two consists and the south gate, then turn east onto the access road.
const EXIT := [Vector3(22.5,0,18.5),Vector3(16,0,24.9),Vector3(6,0,23.7),Vector3(-.4,0,26.0),
	Vector3(-.25,0,46),Vector3(5.4,0,52),Vector3(32,0,52),Vector3(47,0,35),Vector3(62,0,35)]
const TURNS := ["Left at the bay","Cross the rails","South gate","Clear the gate","Left for I-35","Past the stacks","Access road","Access road"]


func crossing(position3: Vector3, highway := false) -> bool:
	var p := Vector3(position3.x,0,position3.z)
	if p.x< -10 or p.x>59 or p.z>54 or p.z< -16:
		return false
	if p.z<16 or (p.x<4 and p.z<23):
		if p.x>31:
			place = Vector3(65,0,0)
			caption = "East gantry"
		else:
			place = Vector3(0,0,30)
			caption = "South gate"
		return true
	if not highway and (p.z>42 or p.x>25):
		return false
	# Follow the nearest leg. No progress state is kept across retries,
	# exits, a tow or a checkpoint reload.
	var closest := INF
	var leg := 0
	var along := 0.
	for i in EXIT.size()-1:
		var a: Vector3 = EXIT[i]
		var b: Vector3 = EXIT[i+1]
		var projected := Geometry3D.get_closest_point_to_segment(p,a,b)
		var d := p.distance_squared_to(projected)
		if d<closest:
			closest = d
			leg = i
			along = a.distance_to(projected)
	if closest>100:
		return false
	var ahead := clampf(absf(game.car.pace())*.80,4.8,11.)
	along += ahead
	var dest: Vector3 = EXIT[leg+1]
	while leg+2<EXIT.size() and along>EXIT[leg].distance_to(dest):
		along -= EXIT[leg].distance_to(dest)
		leg += 1
		dest = EXIT[leg+1]
	caption = "Slow for gate" if leg<4 and absf(game.car.pace())>6.5 else TURNS[leg]
	place = EXIT[leg].move_toward(dest,along)
	range_m = p.distance_to(dest)
	return true


func drive() -> void:
	var at: Vector3 = game.car.position
	if crossing(at,true):
		return
	var world = game.corridor
	var highway = world.roads[0]
	var north: float = world.position.z-at.z
	var sign_z := -1. if track==2 or (track==0 and game.car.global_basis.z.z>.25) else 1.
	var junction: Vector3 = world.position+highway.at_north(world.position.z-35)
	if at.x>24 and at.x<junction.x-10 and absf(at.z-35)<46:
		var arm := clampf(absf(game.car.pace())*.82,6,24)
		place = Vector3(minf(at.x+arm,junction.x),junction.y,junction.z)
		range_m = at.distance_to(junction)
		caption = "Join I-35"
		return
	var foot: Vector3 = world.position+highway.at_north(north)
	if absf(foot.x-at.x)>64:
		place = foot
		caption = "Find I-35"
		return
	# Point down the road spline rather than straight through a hillside.
	var speed := absf(game.car.pace())
	var look := clampf(speed*(.90+.025*speed),8,100)
	place = world.position+highway.at_north(north+sign_z*look)
	caption = "I-35 North" if sign_z>0 else "I-35 South"
	var closest := INF
	for stop in world.plan.stations:
		var meters: float = sign_z*(stop.north-north)
		if meters>80 and meters<closest:
			closest=meters
			caption=stop.name.get_slice("/",0).strip_edges()
	if is_finite(closest):
		range_m=closest
	else:
		caption="Turnaround"


func _draw():
	if not game or game.modal or game.corridor.atlas.visible or game.overview.visible or game.pad.tab>=0 or get_tree().paused or game.news.reading() or game.hud.screen.covers():
		return
	if game.hp<=0:
		draw_rect(Rect2(Vector2.ZERO,size),Color("100805aa"))
		draw_string(TYPE,Vector2(0,size.y*.5),"DOWN IN THE DUST",HORIZONTAL_ALIGNMENT_CENTER,size.x,44,GOLD)
		draw_string(TYPE,Vector2(0,size.y*.5+45),"F9    Reload save or restart",HORIZONTAL_ALIGNMENT_CENTER,size.x,22,BONE)
		return
	if hurt>0:
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,.12,.06,hurt*.42))
	if mail and mail.available():
		var pos:=Vector2(size.x*.5,size.y*.60)
		draw_rect(Rect2(pos-Vector2(113,19),Vector2(226,38)),BASE)
		draw_string(TYPE,pos+Vector2(-110,6),"E    Read Night Mail",HORIZONTAL_ALIGNMENT_CENTER,220,18,GOLD)
	if (not is_instance_valid(target) and place==null) or game.armory.aiming or game.news.head:
		return
	var from: Node3D = game.car if game.car.driving else game.player
	var to: Vector3 = place if place!=null else target.global_position
	var direction: Vector3 = from.global_basis.inverse()*(to-from.global_position)
	if game.car.driving:
		direction = direction.rotated(Vector3.UP,PI)
	var angle := atan2(direction.x,-direction.z)
	var ink := ALERT if game.yard.defense.active or caption=="Slow for gate" else GOLD
	var scale_ui := 1.22 if size.x*get_viewport().get_screen_transform().x.length()<=760 else 1.
	draw_set_transform(Vector2(size.x-20-279*scale_ui,18),0,Vector2.ONE*scale_ui)
	var center := Vector2(22,20)
	draw_rect(Rect2(center-Vector2(22,20),Vector2(279,40)),BASE)
	draw_circle(center,15,ink,false,1,true)
	var points := PackedVector2Array()
	for v in [Vector2(0,-11),Vector2(7,8),Vector2(0,5),Vector2(-7,8)]:
		points.append(center+v.rotated(angle))
	draw_colored_polygon(points,ink)
	draw_string(TYPE,center+Vector2(26,6),caption,HORIZONTAL_ALIGNMENT_LEFT,165,20,BONE)
	var distance := range_m if range_m>=0 else direction.length()
	var measure := "%.1f km"%(distance/1000) if distance>999 else "%d m"%roundi(distance)
	draw_string(TYPE,center+Vector2(182,6),measure,HORIZONTAL_ALIGNMENT_RIGHT,63,18,ink)
	draw_set_transform(Vector2.ZERO,0)
