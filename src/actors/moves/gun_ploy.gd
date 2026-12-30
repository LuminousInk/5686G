class_name GunPloy
extends Ploy

# What everyone with a barrel shares: a clear line, honest aim and a round you can see go past.
var since_shot := 999
var fired := 0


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


# Nobody shoots through a friend's back.
func line() -> bool:
	var spot: Vector3 = brain.eyes.spot()+Vector3.UP
	return game.ray(muzzle_from(),spot,[body.get_rid()]).get("collider")==brain.eyes.prey


func muzzle_from() -> Vector3:
	return body.position+Vector3.UP*brain.eyes.high


# One instant round. The first after a pause always goes wide, close enough to hear.
func shoot(at: Vector3, sure := false) -> bool:
	var from := muzzle()
	var gap := from.distance_to(at)
	var good := (since_shot<240 or sure) and randf()<chance(gap) and line()
	since_shot = 0
	fired += 1
	var end := at+Vector3.UP*randf_range(-.25,.35)
	if not good:
		var side := from.direction_to(at).cross(Vector3.UP).normalized()
		end += side*randf_range(.55,1.1)*(1 if randf()<.5 else -1)+Vector3.UP*randf_range(-.2,.5)
		end = from+(end-from)*1.6
	var hit: Dictionary = game.ray(from,end,brain.squad.rids+[game.player.get_rid()] if brain.squad else [body.get_rid(),game.player.get_rid()])
	var kind := ""
	if not good and hit:
		end = hit.position
		kind = Feel.surface(hit.collider)
	game.armory.vfx.shoot(from,end,hit.get("normal",Vector3.UP),kind,false,Color("ffb060"),130)
	brain.cooldown = 6
	brain.bang()
	brain.flash_until = 3
	if good:
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
	return good


func act(_distance: float) -> bool:
	since_shot += 1
	return false


func run() -> void:
	since_shot += 1
