class_name Senses
extends RefCounted

# Eyes and ears of one hostile. It knows only what it sees, hears or is told by its squad.
const EVERY := 6
var brain
var game
var serial := 0
var prey: Node3D
var sees := false
var sampled := false
var last_seen := Vector3.INF
# Ticks the target has been in view, and since it was last.
var since := 0
var unseen := 999
var high := 1.5
static var born := 0


func _init(owner) -> void:
	brain = owner
	game = brain.game
	born += 1
	serial = born
	high = clampf(brain.form.get("height",1.8)*.8,.6,1.9)
	prey = game.player


# The driver is out of sight in a cab, so the truck stands for the player.
func body_of(target: Node3D) -> Node3D:
	return game.car if target==game.player and game.car and game.car.driving else target


func spot() -> Vector3:
	return prey.position if is_instance_valid(prey) else game.player.position


# A turn toward cover may outlast visual contact. Use the last report,
# never a moving target's hidden transform.
func contact() -> Vector3:
	if sees:
		return last_seen
	if brain.squad and brain.squad.known.is_finite():
		return brain.squad.known
	return last_seen if last_seen.is_finite() else brain.actor.position


func eye() -> Vector3:
	return brain.actor.position+Vector3.UP*high


func tick() -> void:
	sampled = brain.clock==1 or (brain.clock+serial)%EVERY==0 or (sees and not tracks(prey))
	if sampled:
		look()
	if sees:
		since += 1
		unseen = 0
	else:
		unseen += 1
		since = maxi(0,since-2)


func look() -> void:
	var best: Node3D
	var defenders := friends()
	var player := body_of(game.player)
	# Keep the current defender through a near tie. The same margin applies
	# whether a defender or the player is the challenger.
	if sees and is_instance_valid(prey) and prey in defenders and views(prey):
		best = prey
	if game.hp>0 and nearer(player,best) and views(player):
		best = player
	for ally in defenders:
		if nearer(ally,best) and views(ally):
			best = ally
	if best and (not sees or best!=prey):
		since = 0
	sees = best!=null
	if best:
		if since==0 and brain.squad and brain.squad.fresh>240:
			brain.say("spotted")
		prey = best
		last_seen = best.position
		if brain.squad and best==player:
			brain.squad.sight(best.position)
	else:
		prey = player


func nearer(candidate: Node3D, current: Node3D) -> bool:
	return not current or brain.actor.position.distance_to(candidate.position)<brain.actor.position.distance_to(current.position)-1.5


# People the story puts on the wall. The list may not exist yet.
func friends() -> Array:
	var list = game.get("allies")
	return list.filter(func(a): return is_instance_valid(a) and int(a.get_meta("hp",0))>0) if list is Array else []


func views(target: Node3D) -> bool:
	var body := body_of(target)
	var gap: float = brain.actor.position.distance_to(body.position)
	var wary: bool = brain.squad==null or brain.squad.alert
	if gap>Weather.reach(brain.spec.sight,body.position)*(1.0 if wary else .7):
		return false
	# Nobody expecting trouble sees behind himself.
	if not wary and gap>4:
		var way: Vector3 = brain.actor.position.direction_to(body.position)
		if way.dot(-brain.actor.basis.z)<.3:
			return false
	return clear(eye(),body,1.0) or clear(eye(),body,1.6)


# Squadmates never hide the player from each other.
func clear(from: Vector3, body: Node3D, tall: float) -> bool:
	var skip: Array = brain.squad.rids if brain.squad else [brain.actor.get_rid()]
	if brain.legs.ordinary_skirmish_ghoul():
		# An eye inside a solid must not see through that same collider.
		# Preserve the original mask and squad exclusions; do not change game.ray.
		var ids: Array[RID] = []
		ids.assign(skip)
		var q := PhysicsRayQueryParameters3D.create(from,body.position+Vector3.UP*tall,1,ids)
		q.hit_from_inside = true
		return brain.actor.get_world_3d().direct_space_state.intersect_ray(q).get("collider")==body
	return game.ray(from,body.position+Vector3.UP*tall,skip).get("collider")==body


# Strike-time sight only, not the sampled six-tick decision or reach rule.
func current_melee_contact() -> bool:
	return is_instance_valid(prey) and (clear(eye(),prey,1.0) or clear(eye(),prey,1.6))


# Once a warning begins, it belongs to the defender who earned it.
func tracks(marked) -> bool:
	if not sees or not is_instance_valid(marked) or marked!=prey:
		return false
	if marked==body_of(game.player):
		return game.hp>0
	return marked in game.allies and int(marked.get_meta("hp",0))>0


# Vision ignores squadmates. A released projectile cannot. A corner can
# also split the eye from the origin when both have a view of the target.
func clear_from(origin: Vector3) -> bool:
	if not sees or not is_instance_valid(prey):
		return false
	var at := spot()+Vector3.UP
	var skip := [brain.actor.get_rid()]
	return game.ray(eye(),at,skip).get("collider")==prey \
		and (origin.is_equal_approx(eye()) or game.ray(eye(),origin,skip).is_empty()) \
		and game.ray(origin,at,skip).get("collider")==prey


# Is this hostile somewhere the player can see it coming?
func on_screen() -> bool:
	var camera: Camera3D = game.player.camera
	var way: Vector3 = camera.global_position.direction_to(brain.actor.position+Vector3.UP)
	return way.dot(-camera.global_basis.z)>.62


# How squarely the player is aiming at this body: 1 is dead on.
func aimed_at() -> bool:
	var camera: Camera3D = game.player.camera
	var middle: Vector3 = brain.actor.position+Vector3.UP*high*.6
	var gap := camera.global_position.distance_to(middle)
	return camera.global_position.direction_to(middle).dot(-camera.global_basis.z)>cos(atan2(.75+brain.bulk*.5,gap))
