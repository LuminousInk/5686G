extends GunPloy

# Slag-armoured gunner. It walks its fire in with slow slugs, then has to vent: double damage while the steam shows.
enum {RAISE,BURST,VENT}
const SLUG := 15.0
var count := 6
var gap := 9
var burst := 0
var steam: CPUParticles3D


func begin() -> void:
	rhythm = 70


func act(distance: float) -> bool:
	super(distance)
	rest = maxi(0,rest-1)
	if not brain.eyes.sees or distance>brain.spec.range:
		return false
	# A blocked ready actor must not park forever in the close hold state.
	if rest==0 and not line():
		return false
	if rest==0 and turn("guns",220):
		brain.enter("attack")
		sound("mag",.6,2)
		phase(RAISE,34)
		return true
	return distance<5 and stand()


func stand() -> bool:
	brain.enter("patrol")
	brain.face(brain.eyes.spot())
	return true


func run() -> void:
	super()
	left -= 1
	if step in [RAISE,BURST] and body.has_meta("rifle_pose"):
		body.get_meta("rifle_pose").sight(brain.eyes.spot()+Vector3.UP*1.05)
	match step:
		RAISE:
			brain.face(brain.eyes.spot())
			shine(.4,Color("ff9a3c"))
			if left<=0:
				shine(0)
				burst = count
				brain.enter("rush")
				phase(BURST,1)
		BURST:
			advance()
			if left<=0:
				slug()
				burst -= 1
				left = gap
				if burst<=0:
					vent()
		VENT:
			brain.posture(Vector2(.12,.05),.06)
			if left<=0:
				step = -1
				rest = randi_range(30,70)
				steam.emitting = false


# Keeps coming while it fires.
func advance() -> void:
	brain.face(brain.eyes.spot(),.045)
	if body.position.distance_to(brain.eyes.spot())>4.5:
		if body.has_meta("rifle_pose") and brain.animator.current_animation=="aim":
			brain.show_clip("run")
		brain.legs.slide(-body.basis.z*brain.spec.speed*.55/60)
		brain.legs.settle()
		brain.legs.gait(brain.spec.speed*.55)
	elif body.has_meta("rifle_pose"):
		brain.show_clip("aim")
	elif brain.animator:
		brain.animator.speed_scale = .25


# Each slug guesses how far ahead of a runner to aim, so a change of direction beats most of them.
func slug() -> void:
	var from := muzzle()
	var at: Vector3 = brain.eyes.spot()+Vector3.UP*1.05
	var far := from.distance_to(at)
	if brain.eyes.prey==game.player:
		at += game.player.velocity*Vector3(1,0,1)*far/SLUG*randf_range(0,.9)
	var loose := .035*far*(1.6 if since_shot>240 else 1.0)
	at += Vector3(randf_range(-loose,loose),randf_range(-loose,loose)*.5,randf_range(-loose,loose))
	since_shot = 0
	Slugs.of(game).fire(brain,from,at,SLUG,int(brain.spec.game_damage),Color("ff8a34"),1.5)
	brain.cooldown = 6
	brain.bang(.62)
	brain.flash_until = 3


func vent() -> void:
	release()
	shine(0)
	brain.enter("patrol")
	brain.say("reloading")
	hiss(1.0)
	brain.expose(2.0,cool())
	phase(VENT,cool())
	if not steam:
		steam = CPUParticles3D.new()
		steam.amount = 14
		steam.lifetime = .9
		steam.mesh = QuadMesh.new()
		steam.mesh.material = Viewmodel.light_paint(Color(1,.8,.6,.35),1.1,.99)
		steam.mesh.material.albedo_texture = ShotFx.star if ShotFx.star else ShotFx.sprite(1,Color.WHITE,1).mesh.material.albedo_texture
		steam.mesh.material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		steam.direction = Vector3.UP
		steam.spread = 40
		steam.gravity = Vector3.UP*1.5
		steam.initial_velocity_min = 1
		steam.initial_velocity_max = 2.4
		steam.scale_amount_min = .5
		steam.scale_amount_max = 1.2
		steam.position = Vector3(0,brain.form.get("height",2.0)*.8,.35)
		body.add_child(steam)
	steam.emitting = true


func cool() -> int:
	return 110


func cancel() -> void:
	super()
	if steam:
		steam.emitting = false
