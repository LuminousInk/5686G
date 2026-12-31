class_name GunPloy
extends Ploy

# What everyone with a barrel shares: a clear line, honest aim and a round you can see go past.
var since_shot := 999
var fired := 0
var marked: Node3D
var footing: Cover
const REPOSITION := 12
var routed := false


# Odds of one round. Distance, a target crossing the sights and a hurried first look all help the player.
func chance(gap: float) -> float:
	var brainy: float = brain.spec.range
	var odds := lerpf(.95,.55,clampf((gap-4)/maxf(1,brainy*1.3-4),0,1))
	if brain.eyes.prey==game.player:
		var across: Vector3 = (game.player.velocity*Vector3(1,0,1)).slide(flat_to(game.player.position))
		odds *= lerpf(1,.25,clampf(across.length()/6.0,0,1))
		if not brain.eyes.on_screen():
			odds *= .5
	return odds*lerpf(.5,1,clampf(brain.eyes.since/90.0,0,1))


func muzzle() -> Vector3:
	return brain.flash.global_position if brain.flash else brain.eyes.eye()


# Eyes ignore squadmates. Both sight and the visible shot must clear them.
func line() -> bool:
	if not brain.eyes.sees or not is_instance_valid(brain.eyes.prey):
		return false
	var spot: Vector3 = brain.eyes.spot()+Vector3.UP
	var skip := [body.get_rid()]
	var from := muzzle()
	# A nearby corner can split the body from the release point even
	# while both have an unobstructed view. Move before winding up.
	return game.ray(brain.eyes.eye(),spot,skip).get("collider")==brain.eyes.prey \
		and (not brain.flash or game.ray(brain.eyes.eye(),from,skip).is_empty()) \
		and game.ray(from,spot,skip).get("collider")==brain.eyes.prey


# The warning belongs to one target. A different defender, a lost contact
# or a change of vehicle must never inherit the end of another warning.
func engage(ticks: int) -> bool:
	if not turn("guns",ticks):
		return false
	marked = brain.eyes.prey
	return true


func tracking() -> bool:
	if not brain.eyes.sees or not is_instance_valid(marked) or marked!=brain.eyes.prey:
		return false
	if marked==brain.eyes.body_of(game.player):
		return game.hp>0
	return marked in game.allies and int(marked.get_meta("hp",0))>0


# Check again at release, even between the staggered vision samples.
func clear_shot() -> bool:
	return tracking() and body.position.distance_to(marked.position)<=brain.spec.range \
		and brain.eyes.views(marked) and line()


# Brain owns the short attack. Check its turn as well, including the
# release tick between vision samples. Recover by making space.
func crowded(distance: float) -> bool:
	if brain.windup>=0 and (distance>=brain.reach or not tracking()):
		release()
		brain.enter("patrol")
		return true
	if not brain.eyes.sees or distance>=brain.reach:
		return false
	var releasing: bool = brain.windup==1
	if brain.windup<0:
		marked = brain.eyes.prey
		# A delayed attack has time to turn during its warning.
		releasing = brain.form.get("windup",brain.WINDUP.get(brain.spec.archetype,0))==0
	if brain.cooldown==0 and (not releasing or clear_shot()):
		return false
	release()
	return sidestep(brain.eyes.spot(),brain.reach+1.5)


# A direct warning grows smoothly over the last 0.3 seconds. An attack
# aimed elsewhere has a smaller, steady light, even without colour cues.
func warn(size: float, tint: Color) -> void:
	var direct: bool = tracking() and marked==brain.eyes.body_of(game.player)
	var growth := 1.0-smoothstep(0.0,18.0,float(left))
	var width := size*(1.0+.25*growth if direct else .65)
	if not glint or not glint.visible:
		shine(width,tint)
	else:
		glint.scale = Vector3.ONE*width


func break_aim() -> void:
	cancel()
	brain.enter("patrol")
	rest = 18
	since_shot = 999


# Give an obstructed shooter a way out of the queue without charging.
func sidestep(at: Vector3, space: float) -> bool:
	var out := -flat_to(at)
	var way := out.cross(Vector3.UP)*spin+out*clampf((space-body.position.distance_to(at))*.3,0,1)
	brain.legs.crowd()
	way = (way+brain.legs.push*1.5).normalized()
	# The fallback when no cover exit was available must also have ground.
	if not footing:
		footing = Cover.new(brain)
	if not footing.supported(body.position,body.position+way*.55):
		spin = -spin
		brain.enter("patrol")
		brain.face(at)
		return true
	brain.enter("cover")
	var hit: KinematicCollision3D = brain.legs.shift(way,brain.spec.speed,at)
	if hit and hit.get_collider() is StaticBody3D:
		spin = -spin
	return true


# Look for a local step first. Leave the queue by a longer route only
# when both sides are boxed in. A crossing reserves space, never a shot.
func make_space(space: float) -> bool:
	if not footing:
		footing = Cover.new(brain)
	var at: Vector3 = brain.eyes.contact()
	post = footing.peek(body.position,at) if brain.squad else Vector3.INF
	if not post.is_finite() and brain.squad and brain.squad.now>=next_flank and brain.squad.brains.size()>=3:
		next_flank = brain.squad.now+180
		post = footing.side_route(at,spin,space)
		routed = post.is_finite()
	if routed:
		body.set_meta("repath",0)
	phase(REPOSITION,320 if routed else 84)
	reposition(space)
	return true


func reposition(space: float) -> void:
	if not routed:
		cross_to_post(space,72)
		return
	brain.enter("cover")
	if left<=0 or brain.eyes.unseen>130 or brain.legs.go(post,1.0,0.0,.5):
		routed = false
		post = Vector3.INF
		body.set_meta("repath",0)
		step = -1


func cancel() -> void:
	if step==REPOSITION:
		routed = false
		post = Vector3.INF
		body.set_meta("repath",0)
	super()


# Hold a supported exit long enough to cross a blind corner. If another
# body cuts in after it was chosen, free the spot and try the other side.
func cross_to_post(space: float, resume: int) -> void:
	brain.enter("cover")
	if left<=0 or (left<resume and line()):
		step = -1
		post = Vector3.INF
		return
	var at: Vector3 = brain.eyes.contact()
	if not post.is_finite():
		sidestep(at,space)
		return
	var way := (post-body.position)*Vector3(1,0,1)
	if way.length()<=.15:
		step = -1
		post = Vector3.INF
		return
	var hit: KinematicCollision3D = brain.legs.shift(way,minf(brain.spec.speed,way.length()*60),at)
	if hit and hit.get_normal().dot(way.normalized())<-.35:
		spin = 1.0 if way.dot(flat_to(at).cross(Vector3.UP))>0 else -1.0
		post = Vector3.INF


# A released round counts even on a miss. Suppression can hit scenery only.
func shoot(at: Vector3, suppress := false) -> bool:
	var from := muzzle()
	if suppress:
		if game.ray(brain.eyes.eye(),from,[body.get_rid()]):
			return false
		var blocker: Dictionary = game.ray(from,at,[body.get_rid()])
		if blocker and (not blocker.collider is StaticBody3D or blocker.collider in game.allies):
			return false
	elif not clear_shot():
		return false
	var gap := from.distance_to(at)
	# The first after a pause always goes wide, close enough to hear.
	var good := not suppress and since_shot<240 and randf()<chance(gap)
	since_shot = 0
	fired += 1
	var end := at
	if not good:
		end += Vector3.UP*randf_range(-.25,.35)
		var side := from.direction_to(at).cross(Vector3.UP).normalized()
		end += side*randf_range(.55,1.1)*(1 if randf()<.5 else -1)+Vector3.UP*randf_range(-.2,.5)
		end = from+(end-from)*1.6
	# Match damage to the actual tracer. Clip a miss at a crossing actor
	# without showing an injury to anyone the round did not hurt.
	var skip := [body.get_rid()] if good else [body.get_rid(),game.player.get_rid()]
	var hit: Dictionary = game.ray(from,end,skip)
	good = good and hit.get("collider")==marked
	var kind := ""
	if hit:
		end = hit.position
		if not good and not hit.collider is CharacterBody3D and not hit.collider is Person and hit.collider not in game.allies:
			kind = Feel.surface(hit.collider)
	game.armory.vfx.shoot(from,end,hit.get("normal",Vector3.UP),kind,false,Color("ffb060"),130)
	brain.cooldown = 6
	brain.bang()
	brain.flash_until = 3
	if good:
		brain.harm(marked,int(brain.spec.game_damage))
	return true


func act(_distance: float) -> bool:
	since_shot += 1
	return false


func run() -> void:
	since_shot += 1
