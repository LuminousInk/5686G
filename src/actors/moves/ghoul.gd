extends Ploy

const Rig = preload("res://actors/humanoid.gd")

# A lurching rush in fits and starts, then a lunge along a fixed line. Sidestep the lunge and it lies open.
enum {COIL,SPRING,SPRAWL}
var mood := 0
var recovery_clip := &""


func begin() -> void:
	weave = 1.0


func act(distance: float) -> bool:
	rest = maxi(0,rest-1)
	mood -= 1
	if mood<=0:
		mood = randi_range(22,60)
		haste = [.65,1.0,1.3,1.45].pick_random()*(1.15 if brain.rage else 1.0)
	if not brain.eyes.sees:
		return false
	if distance<6 and distance>2.6 and rest==0 and absf(brain.eyes.spot().y-body.position.y)<1.2 and turn("claws",120):
		brain.enter("attack")
		phase(COIL,20)
		sound("dirt",.6)
		return true
	if distance<5 and brain.squad and not turn("claws",60):
		return circle(5,.8)
	return false


func run() -> void:
	left -= 1
	match step:
		COIL:
			brain.face(brain.eyes.spot(),.09)
			brain.posture(Vector2(-.28,.2))
			if left<=0:
				var way := -body.basis.z
				var gap := body.position.distance_to(brain.eyes.spot())
				brain.swing()
				step = SPRING
				brain.legs.leap(body.position+way*minf(gap+.7,6),20,.35)
		SPRAWL:
			brain.posture(Vector2(.3,.14))
			# Resume the original idle when the real authored attack finishes;
			# the remaining physical recovery stays exactly as before.
			if recovery_clip!=&"" and is_instance_valid(brain.animator):
				if brain.animator.assigned_animation!=recovery_clip:
					recovery_clip=&""
				elif not brain.animator.is_playing():
					brain.show_clip(brain.form.get("stand","idle"))
					recovery_clip=&""
			if left<=0:
				step = -1
				rest = randi_range(80,170)
				if recovery_clip!=&"" and is_instance_valid(brain.animator) and brain.animator.assigned_animation==recovery_clip:
					brain.show_clip(brain.form.get("stand","idle"))
				recovery_clip = &""
				release()


# Only an actually playing authored, non-looping, pose-only attack can own
# the recovery visual. Missing/unknown assets keep the original idle path.
func active_source_attack() -> StringName:
	var player: AnimationPlayer = brain.animator
	if not is_instance_valid(player) or not player.is_playing() or not Rig.is_city_ghoul_player(body,player):
		return &""
	var clip := player.current_animation
	if clip!=&"attack" or not player.has_animation(clip):
		return &""
	var take := player.get_animation(clip)
	if take.loop_mode!=Animation.LOOP_NONE or take.get_track_count()==0:
		return &""
	for track in take.get_track_count():
		if take.track_get_type(track) not in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D,Animation.TYPE_SCALE_3D,Animation.TYPE_BLEND_SHAPE]:
			return &""
	return clip


func cancel() -> void:
	recovery_clip = &""
	super()


func landed(on: Object) -> void:
	if caught(on,1.15):
		brain.harm(brain.eyes.prey,int(brain.spec.game_damage))
	recovery_clip = active_source_attack() if step==SPRING else &""
	brain.enter("patrol",recovery_clip!=&"")
	brain.expose(1.5,34)
	phase(SPRAWL,34)
