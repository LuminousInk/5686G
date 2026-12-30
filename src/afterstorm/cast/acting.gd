extends RefCounted

# Dialogue cues for the two people at the trading post. The studio takes
# have long pauses. Keep the performance alive through those silences.
# Face = inner brow lift, knitted brow, corner pull, asymmetry.
enum Beat { LISTEN, BROOM, LEDGER, CONVOY, SEAT, CARDS, QUESTION, DRY, GRAVE }
var beat := Beat.LISTEN
var attitude := Vector4.ZERO
var nod := Vector3.ZERO
var glance := Vector2.ZERO
var blink := 0.
var side := 1.
var player: AnimationPlayer


func _init(dealer: bool) -> void:
	side = -1. if dealer else 1.


func line(reading: String) -> void:
	if reading.contains("broom out"):
		beat = Beat.BROOM
	elif reading.contains("trade ledger") and reading.contains("blankets"):
		beat = Beat.LEDGER
	elif reading.contains("body from a convoy"):
		beat = Beat.CONVOY
	elif reading.contains("worst part"):
		beat = Beat.SEAT
	elif reading.contains("deal cards"):
		beat = Beat.CARDS
	elif reading.contains("?"):
		beat = Beat.QUESTION
	elif reading.contains("sorry") or reading.contains("dead") or reading.contains("killed"):
		beat = Beat.GRAVE
	elif not reading.is_empty():
		beat = Beat.DRY
	else:
		beat = Beat.LISTEN


func _hold(t: float, a: float, b: float, edge: float) -> float:
	return smoothstep(a,a+edge,t)*(1.-smoothstep(b-edge,b,t))


func pace(rate: float, attentive: bool, done: bool) -> void:
	if not player:
		return
	if attentive and player.current_animation.begins_with("talk"):
		if done or beat==Beat.LISTEN:
			player.play("listen",.48)
		else:
			player.speed_scale = rate
			return
	player.speed_scale = 1.


func tick(dt: float, progress: float, attentive: bool) -> void:
	var next := Vector4.ZERO
	var tilt := Vector3.ZERO
	var eyes := Vector2.ZERO
	blink = 0.
	var t := progress
	if attentive and progress<1.:
		match beat:
			Beat.BROOM:
				t *= 6.36
				var study := _hold(t,.20,2.90,.50)
				var approval := _hold(t,3.34,3.94,.23)
				var aside := _hold(t,3.91,4.67,.12)
				var joke := _hold(t,4.47,6.51,.54)
				next = Vector4(.37*study+.6*approval,.75*study,.92*joke+.35*approval,.7*joke)
				tilt = Vector3(.089*approval-.035*joke,.062*aside,-.038*study+.057*joke)
				eyes = Vector2(.129,-.049)*aside
				blink = _hold(t,3.99,4.18,.075)
			Beat.LEDGER:
				t *= 19.405
				var intro := _hold(t,.08,1.46,.31)
				var engine := _hold(t,5.58,7.12,.48)
				var loss := _hold(t,11.11,17.44,.84)
				var sorry := _hold(t,15.58,17.52,.39)
				var blankets := _hold(t,17.74,19.60,.67)
				next = Vector4(.35*intro+.56*sorry,.82*loss,.42*intro-.56*loss+.68*blankets,.56*blankets)
				tilt = Vector3(.082*sorry,-.115*engine,.055*blankets-.042*loss)
				eyes = Vector2(-.156,.036)*_hold(t,5.43,6.85,.15)
				eyes += Vector2(.047,-.133)*_hold(t,15.51,16.83,.17)
				blink = _hold(t,15.58,15.77,.075)
			Beat.CONVOY:
				t *= 6.93
				var doubt := _hold(t,.23,6.18,.87)
				var pause := _hold(t,2.65,5.32,.62)
				var news := _hold(t,5.06,7.04,.64)
				next = Vector4(.43*pause+.57*news,.89*doubt,-.76*doubt+.44*news,-.54*news)
				tilt = Vector3(.126*pause-.043*news,.074*pause,-.032*pause+.081*news)
				eyes = Vector2(.078,-.176)*_hold(t,2.58,4.92,.18)
				blink = _hold(t,2.71,2.94,.096)
			Beat.SEAT:
				t *= 5.405
				var seat := _hold(t,.18,1.23,.41)
				var doubt := _hold(t,1.88,4.46,.76)
				var irony := _hold(t,3.82,5.69,.66)
				next = Vector4(.46*seat,.52*doubt,.88*irony,-.9*doubt)
				tilt = Vector3(.111*seat,-.059*seat,.072*doubt-.051*irony)
				eyes = Vector2(-.057,-.152)*_hold(t,.10,1.07,.17)
				blink = _hold(t,.91,1.09,.07)
			Beat.CARDS:
				t *= 5.68
				var listen := _hold(t,1.58,3.94,.45)
				var grin := _hold(t,4.2,5.89,.51)
				next = Vector4(.48*listen,0.,.94*grin,-.81*grin)
				tilt = Vector3(.054*grin,.034*listen,-.069*grin)
				eyes = Vector2(.075,-.067)*_hold(t,3.51,4.24,.13)
			Beat.QUESTION:
				var ask := _hold(t,.14,1.09,.26)
				next = Vector4(.58,.23,.12,.53*side)*ask
				tilt = Vector3(-.037,0.,.042*side)*ask
			Beat.GRAVE:
				var lower := _hold(t,.04,1.12,.38)
				next = Vector4(.57,.82,-.53,0.)*lower
				tilt = Vector3(.056,0.,-.036*side)*lower
			Beat.DRY:
				var hint := _hold(t,.46,1.09,.31)
				next = Vector4(0.,.28,.39,.53*side)*hint
				tilt = Vector3(-.012,0.,.029*side)*hint
	# Quicker eye onset and slower head follow. A new line replaces all cues
	# while these filters preserve continuity if the player skips a reply.
	attitude = attitude.lerp(next,1.-exp(-dt*13.))
	nod = nod.lerp(tilt,1.-exp(-dt*9.))
	glance = glance.lerp(eyes,1.-exp(-dt*31.))
