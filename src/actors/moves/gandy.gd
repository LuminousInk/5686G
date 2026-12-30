extends Ploy

# A track hand the size of a shed. From range it heaves a fuel barrel in a slow arc; hurt it enough while the
# barrel is over its head and it goes off up there. Close to, it brings both fists down: jump, or be elsewhere.
enum {HEAVE,RAISE,GASP}
const LIFT := 74
const SLAM := 3.7
const HANDS := 3.15
const SPOIL := 40
var mark := Vector3.INF
var ring: MeshInstance3D
var barrel: Node3D
var supply := 50
var taken := 0
var last := 0


func begin() -> void:
	weight = 2.0
	rhythm = 80
	last = int(brain.spec.max_hp)
	supply = randi_range(30,120)
	rest = 90
	# The dye of the works: sallow green and grey, and no two quite the same.
	var tint := Color(.5,.66,.42).lerp(Color(.62,.63,.55),randf())
	var finishes: Array[Material] = []
	body.set_meta("patina",finishes)
	for part in body.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count() if part.mesh else 0:
			var paint: Material = part.mesh.surface_get_material(i)
			if paint is BaseMaterial3D and i==0:
				paint = paint.duplicate()
				paint.albedo_color *= tint
				paint.roughness = .82
				finishes.append(paint)
				part.set_surface_override_material(i,paint)


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	supply = maxi(0,supply-1)
	if not brain.eyes.sees:
		return false
	if rest==0 and distance<4.0 and turn("claws",150):
		brain.enter("attack")
		brain.show_clip("attack2",true,.72)
		mark = body.position
		phase(RAISE,52)
		return true
	if supply==0 and distance>8 and distance<25 and turn("guns",120):
		mark = brain.legs.landing(brain.eyes.spot())
		if mark!=Vector3.INF:
			brain.enter("attack")
			brain.say("charge")
			brain.show_clip("attack2",true,.5)
			taken = 0
			barrel = Keg.model(1.15)
			body.add_child(barrel)
			sound("steel",.6,2)
			phase(HEAVE,LIFT)
			return true
	return false


func run() -> void:
	left -= 1
	match step:
		HEAVE:
			brain.face(brain.eyes.spot(),.08)
			var up := smoothstep(0,.55,1-left/float(LIFT))
			if barrel:
				barrel.position = carry(up)
				barrel.rotation = Vector3(0,0,PI*.5*up)
			# It throws where you were a moment ago, a little ahead if you run in a straight line.
			if left>20:
				var lead: Vector3 = game.player.velocity*Vector3(1,0,1)*.45 if brain.eyes.prey==game.player else Vector3.ZERO
				var seen: Vector3 = brain.legs.landing(brain.eyes.spot()+lead)
				mark = seen if seen!=Vector3.INF else mark
			shine(.3,Color("ffb040"))
			if left<=12:
				shine(0)
				var at: Vector3 = body.position+body.basis*Vector3(0,HANDS,-.4)
				var held := body.has_meta("hoist") and is_instance_valid(barrel)
				if held:
					at = barrel.global_position
				drop()
				var thrown := Keg.throw(brain,at,mark)
				if held:
					thrown.global_basis = body.global_basis*Basis(Vector3.BACK,PI*.5)
				supply = randi_range(200,320) if not brain.rage else 150
				rest = maxi(rest,30)
				step = -1
				release()
		RAISE:
			target(1-left/52.0)
			shine(.34,Color("ff3a20"))
			if left<=0:
				shine(0)
				target(-1)
				game.shake.blast(body.position,.75,16)
				sound("blast",.7,3)
				game.armory.vfx.burst("dirt",body.position-body.basis.z*1.4,Vector3.UP)
				# The shock runs along the ground. Anyone off it is spared.
				if caught(null,SLAM) and (brain.eyes.prey!=game.player or game.player.is_on_floor()):
					brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
				brain.expose(1.6,70)
				release()
				phase(GASP,70)
		GASP:
			# Let the plated hands come off the dirt before leaning the
			# whole body and blending back to the guard stance.
			var posed := body.has_meta("hoist")
			if not posed or left<=56:
				brain.posture(Vector2(.16,.1),.08)
			if left==(46 if posed else 68):
				brain.enter("patrol")
			if left<=0:
				step = -1
				rest = randi_range(120,200) if not brain.rage else 80


# Track the actual wrists throughout the lift, preserving the legacy timing.
func carry(up: float) -> Vector3:
	if not body.has_meta("hoist"):
		return Vector3(0,lerpf(.3,HANDS,up),lerpf(-1.3,-.25,up))
	var rig: Skeleton3D = body.get_meta("hoist")
	var l := rig.get_bone_global_pose(rig.find_bone("LeftHand")).origin
	var r := rig.get_bone_global_pose(rig.find_bone("RightHand")).origin
	var center: Vector3 = body.to_local(rig.to_global((l+r)*.5))
	center.y = maxf(.529,center.y+.456*up)
	center.z -= .158*(1.-up)
	return center


func struck(remaining: int) -> void:
	taken += last-remaining
	last = remaining
	if step==HEAVE and barrel and taken>=SPOIL:
		# Never carry anything over your head that somebody is shooting at.
		var at: Vector3 = barrel.global_position
		drop()
		step = -1
		shine(0)
		release()
		supply = 260
		Keg.burst(game,at,60,null,body)
		brain.reel(60)
		if remaining>0:
			game.hurt.call_deferred(body,90)


func cancel() -> void:
	super()
	target(-1)
	drop()


func drop() -> void:
	if barrel:
		barrel.queue_free()
		barrel = null


func target(done: float) -> void:
	if done<0:
		if ring:
			ring.queue_free()
			ring = null
		return
	if not ring:
		ring = Rings.make(Color("ff4a24"))
		game.add_child(ring)
		body.tree_exiting.connect(ring.queue_free)
	ring.global_position = mark+Vector3.UP*.06
	ring.scale = Vector3.ONE*lerpf(SLAM*1.5,SLAM,done)
