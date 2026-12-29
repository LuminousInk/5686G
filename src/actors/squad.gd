class_name Squad
extends RefCounted

# What a group of hostiles shares: where the player was last seen, whose turn it is to attack, who goes round
# the side, and when nerve breaks. The host is a raid or a skirmish and supplies the routes.
class Voice extends RefCounted:
	signal said(actor: Node3D, kind: String)
	signal struck(ally: Node3D, amount: int)


static var voice := Voice.new()
# Kinds: spotted, flanking, reloading, friend_down, fall_back, lost_him, search, enrage, charge, whistle.
static var said: Signal = voice.said
# A friend of the player was hit. Their health is already lower.
static var struck: Signal = voice.struck
# How much may come at the player at once: claws by weight, rifles by count.
const CLAWS := 3.0
const GUNS := 2
const QUIET := 260
const LOST := 130
const RUMOUR := 900
# The others look to these. When one falls, the shift breaks.
const LEADERS := ["foreman","bessemer"]
var host
var game
var brains := []
var rids := []
var alert := true
var now := 0
var known := Vector3.INF
# Ticks since anyone saw or heard the player.
var fresh := 9999
var holders := {"claws":{},"guns":{}}
# Who has been refused a turn: since when, and when last.
var waiting := {}
var spoken := {}
var started := 0
var dead := 0
var stuck := 0
var raging := false
var retreated := false
var heard := 0
var peak := {"claws":0.0,"guns":0}


func _init(owner, session) -> void:
	host = owner
	game = session
	heard = shots()


func shots() -> int:
	return game.audio.counts.get("combat.gunshot",0) if game.audio else 0


func enlist(brain) -> void:
	if brain in brains:
		return
	brain.squad = self
	brains.append(brain)
	rids.append(brain.actor.get_rid())
	started += 1


func tick() -> void:
	now += 1
	fresh += 1
	for i in range(brains.size()-1,-1,-1):
		if not is_instance_valid(brains[i]) or not brains[i].alive():
			brains.remove_at(i)
			rids.remove_at(i)
	if now%6==0:
		listen()
	if now%45==0 and alert:
		roles()
	if fresh==LOST and alert and brains:
		say(brains[0],"lost_him")
	if fresh>=RUMOUR and fresh%RUMOUR==0:
		rumour()


# Gunfire carries. Running feet only close by.
func listen() -> void:
	var fired := shots()
	var loud: float = 48.0 if fired>heard else 11.0 if Vector2(game.player.velocity.x,game.player.velocity.z).length()>5 else 0.0
	heard = fired
	if loud==0:
		return
	for brain in brains:
		if brain.actor.position.distance_to(game.player.position)<loud*lerpf(.5,1.0,Weather.sight):
			rouse(game.player.position)
			return


func sight(at: Vector3) -> void:
	known = at
	fresh = 0
	if not alert:
		rouse(at)


func rouse(at: Vector3) -> void:
	known = at
	fresh = mini(fresh,20)
	if not alert:
		alert = true
		# Whatever stroll they were on is over.
		for brain in brains:
			brain.ploy.post = Vector3.INF
			brain.ploy.gaze = 0
			brain.ploy.left = 0
		if host.has_signal("alerted"):
			host.emit_signal("alerted")


# Nobody has seen anyone for a long while. A raid still knows roughly where people live.
func rumour() -> void:
	var angle := randf()*TAU
	known = game.player.position+Vector3(cos(angle),0,sin(angle))*randf_range(3,8)


# One of the places worth a look, further out the longer the player stays gone.
func search_point(brain) -> Vector3:
	if known==Vector3.INF:
		rumour()
	var slot: int = brain.eyes.serial+now/200
	var wide := minf(4+fresh/90.0,15)
	for i in 5:
		var angle := (slot+i)*2.4
		var at := known+Vector3(cos(angle),0,sin(angle))*wide*(.5+.5*((slot+i)%2))
		var path: PackedVector3Array = host.route_between(brain.actor.position,at)
		if path.size()>1 and path[-1].distance_to(at)<2:
			return path[-1]
	return known


# Ask for a turn. A turn runs out by itself, so nobody can sit on it, and whoever has waited two seconds goes first.
func take(kind: String, brain, weight := 1.0, hold := 90) -> bool:
	var table: Dictionary = holders[kind]
	var used := 0.0
	for key in table.keys():
		if not is_instance_valid(key) or table[key][0]<now or not key.alive():
			table.erase(key)
		elif key!=brain:
			used += table[key][1]
	var room: float = CLAWS if kind=="claws" else float(GUNS+(1 if started>7 else 0))
	var fits := used==0 or used+weight<=room+.01
	if fits and not table.has(brain):
		for key in waiting.keys():
			var row: Array = waiting[key]
			if not is_instance_valid(key) or now-row[1]>30:
				waiting.erase(key)
			elif key!=brain and row[2]==kind and now-row[0]>120 and (not waiting.has(brain) or row[0]<waiting[brain][0]):
				fits = false
	if not fits:
		waiting[brain] = [waiting[brain][0] if waiting.has(brain) else now,now,kind]
		return false
	waiting.erase(brain)
	table[brain] = [now+hold,weight]
	peak[kind] = maxf(peak[kind],used+weight)
	return true


func give(brain) -> void:
	holders.claws.erase(brain)
	holders.guns.erase(brain)


# One rifle holds the player's head down while others go round. The rest close in.
func roles() -> void:
	if known==Vector3.INF or fresh>LOST:
		return
	var guns := brains.filter(func(b): return b.ploy.can_flank and b.ploy.steady())
	guns.sort_custom(func(a,b): return a.actor.position.distance_to(known)<b.actor.position.distance_to(known))
	if guns.size()<2 or guns[0].actor.position.distance_to(known)>26:
		return
	for i in guns.size():
		if i and guns[i].ploy.role=="hold":
			guns[i].ploy.role = "push"
	guns[0].ploy.hold()
	for i in range(1,guns.size()):
		var ploy = guns[i].ploy
		if ploy.role in ["flank_left","flank_right"] or i>2 or now<ploy.next_flank:
			continue
		if ploy.plan_flank(1.0 if i%2 else -1.0):
			say(guns[i],"flanking")


func lost(brain) -> void:
	give(brain)
	dead += 1
	var left := brains.filter(func(b): return is_instance_valid(b) and b!=brain and b.alive())
	if left.is_empty():
		return
	if brain.spec.id in LEADERS and not left.any(func(b): return b.spec.id in LEADERS):
		raging = true
		say(left[0],"fall_back")
		for b in left:
			b.ploy.rout()
		return
	say(left[0],"friend_down")
	if dead*2<started:
		return
	# Raiders lose their nerve once and come back together. Mutants only get worse.
	if not retreated:
		var people := left.filter(func(b): return b.ploy.can_flank)
		if people:
			retreated = true
			say(people[0],"fall_back")
			for b in people:
				b.ploy.fall_back(320)
	if not raging:
		var beasts := left.filter(func(b): return b.spec.archetype=="beast" and not b.ploy.bolting)
		if beasts:
			raging = true
			say(beasts[0],"enrage")
			for b in beasts:
				b.ploy.enrage()


func say(brain, kind: String) -> void:
	if now<int(spoken.get(kind,-1)):
		return
	spoken[kind] = now+QUIET
	said.emit(brain.actor,kind)
