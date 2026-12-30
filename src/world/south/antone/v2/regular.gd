extends AnimatableBody3D

# A post or a short, surveyed carry route. Use the clips already on the
# owner's skeleton. No imported script, new animation or global save flag.
const OFFERS := {
	"seals":["Trade 1 rubber for 1 water and 2 caps",{"rubber":-1,"water":1,"caps":2},"One cold bottle and two caps."],
	"dispatch":["Sell 2 water for 5 caps",{"water":-2,"caps":5},"Luz stows both bottles in the return case."],
	"radio":["Trade 1 circuitry for 5 caps",{"circuitry":-1,"caps":5},"Five caps and a seat for the fights."],
	"squash":["Trade 2 wood scrap and 1 water for 2 food",{"wood_scrap":-2,"water":-1,"food":2},"Grilled squash in fresh tortillas."],
	"patch":["Trade 2 metal scrap and 2 caps for 1 rubber",{"metal_scrap":-2,"caps":-2,"rubber":1},"A strip of vulcanized rubber."],
	"band":["Trade 1 circuitry for 2 water",{"circuitry":-1,"water":2},"Two bottles from the porch cooler."],
	"supper":["Trade 1 water and 2 caps for 2 food",{"water":-1,"caps":-2,"food":2},"A hot plate and one for the road."],
	"fares":["Trade 1 rubber for 3 rounds",{"rubber":-1,"ammo":3},"Good for another trip."],
	"dressings":["Trade 2 water for 1 food",{"water":-2,"food":1},"One field ration."],
	"relay":["Trade 3 metal scrap for 1 circuitry",{"metal_scrap":-3,"circuitry":1},"Relay wrapped in dry paper."],
	"water":["Buy 2 water for 5 caps",{"caps":-5,"water":2},"Two sealed bottles."],
	"lunch":["Buy 2 food for 8 caps",{"caps":-8,"food":2},"Two hot tamales in corn husks."],
	"planks":["Sell 3 wood scrap for 5 caps",{"wood_scrap":-3,"caps":5},"That'll mend the landing."],
	"parts":["Sell 2 circuitry for 12 caps",{"circuitry":-2,"caps":12},"One for each bank."],
	"rubber":["Sell 2 rubber for 8 caps",{"rubber":-2,"caps":8},"Plenty of patches left in that."]
}
var who := ""
var speech := ""
var offer := ""
var quoted := false
var first: Vector3
var second: Vector3
var outward := true
var pause := 0.
var rest_yaw := 0.
var animation: AnimationPlayer
var walking := false
var rate := 1.


func start(at: Vector3,end: Vector3,facing: float,height: float,person: Node3D) -> void:
	first = at
	second = end
	position = at
	rest_yaw = deg_to_rad(facing)
	rotation.y = rest_yaw
	name = who.replace(" ","_")
	set_meta("san_antonio_resident",who)
	sync_to_physics = false
	var hit := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .32
	shape.height = height
	hit.shape = shape
	hit.position.y = height*.5
	add_child(hit)
	add_child(person)
	var phase := posmod(who.hash(),97)/97.
	pause = 4.*phase
	rate = .94+.11*phase
	for mesh: MeshInstance3D in person.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end = 105.
		mesh.visibility_range_end_margin = 9.
		mesh.extra_cull_margin = .85
	for clip: AnimationPlayer in person.find_children("*","AnimationPlayer",true,false):
		if clip.has_animation("Watch") and clip.has_animation("March"):
			animation = clip
			play_clip("Watch")
			clip.seek(clip.current_animation_length*phase,true)
			return


func play_clip(action: String) -> void:
	if animation:
		animation.get_animation(action).loop_mode = Animation.LOOP_LINEAR
		animation.play(action,.18,rate)
		animation.advance(0.)


func _physics_process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if not eye:
		return
	var offset := eye.global_position-global_position
	offset.y = 0.
	var distance := offset.length_squared()
	if distance>=25.:
		quoted = false
	if animation:
		animation.active = distance<115.*115.
	if distance>=115.*115.:
		return
	pause = maxf(0.,pause-delta)
	var listen := distance<2.7*2.7 or quoted
	var moving := first!=second and pause==0. and not listen
	if moving!=walking:
		walking = moving
		play_clip("March" if walking else "Watch")
	if moving:
		var end := second if outward else first
		var dir := end-position
		rest_yaw = atan2(dir.x,dir.z)
		position = position.move_toward(end,delta*.94*rate)
		if position.is_equal_approx(end):
			pause = 3.35
			outward = not outward
	var turn := atan2(offset.x,offset.z) if listen else rest_yaw
	rotation.y = lerp_angle(rotation.y,turn,1.-exp(-delta*6.))


func hint() -> String:
	if quoted:
		return OFFERS[offer][0]
	return "Talk to "+who


func use(game) -> bool:
	if not quoted:
		game.modal = who.to_upper()+"\n\n"+speech
		if not offer.is_empty():
			quoted = true
			game.modal += "\n\n"+OFFERS[offer][0]+". Close and interact again to trade."
		return true
	quoted = false
	var row: Array = OFFERS[offer]
	# InventoryState checks ingredients and stack limits before either side changes.
	if game.bag.exchange(row[1]):
		game.notify(who+"   ·   "+row[2])
	else:
		game.notify("No trade   ·   Check supplies and pack space")
	return true
