class_name TruckSiege
extends RefCounted

# Hostiles cannot see a driver inside a cab, so they go for the truck instead: claws at the doors, rifles from range.
const ARM := 1.15
# Ticks between blows. Plate is slower work than a person in the open.
const EVERY := {"raider":170,"bot":56,"ghoul":140,"beast":120}
var car
var game


func _init(vehicle) -> void:
	car = vehicle
	game = car.game


func tick() -> void:
	if not car.driving or game.hp<=0:
		return
	for body in game.yard.defense.attackers+Skirmish.everyone(game):
		if is_instance_valid(body) and game.targets.has(body) and int(body.get_meta("wait"))==0 and in_reach(body):
			strike(body)


func in_reach(body: CharacterBody3D) -> bool:
	var brain = body.get_node("Brain")
	# A leap or a charge under way finishes by its own rules.
	if brain.stagger>0 or brain.legs.airborne() or brain.ploy.step>=0:
		return false
	var at: Vector3 = car.to_local(body.position)
	var gap := Vector3(maxf(0,absf(at.x)-TruckRam.HALF.x),maxf(0,maxf(-1.8-at.y,at.y-2)),maxf(0,absf(at.z)-TruckRam.HALF.y)).length()
	if gap<ARM+brain.bulk:
		return true
	if brain.melee or gap>brain.spec.range:
		return false
	var chest: Vector3 = car.global_transform*Vector3(0,1.2,0)
	return game.ray(body.position+Vector3.UP,chest,[body.get_rid()]).get("collider")==car


# The wait count holds the lane walk for one tick, so this owns the hostile while it lasts.
func strike(body: CharacterBody3D) -> void:
	var brain = body.get_node("Brain")
	body.set_meta("wait",1)
	brain.clock += 1
	brain.cooldown = maxi(0,brain.cooldown-1)
	if brain.flash and brain.cooldown<brain.flash_until:
		brain.flash.hide()
	var blows: int = brain.volley
	var wrecked: bool = car.hp==0
	brain.attack(EVERY[brain.spec.archetype])
	if brain.volley==blows:
		return
	car.view.jolt(.16)
	car.sound.thump(.35)
	if wrecked:
		car.wound(int(brain.spec.game_damage))
