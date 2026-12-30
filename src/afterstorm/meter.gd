extends RefCounted

# A charge meter only reads the committed magazine. It can't spend any rounds.
# Spring travel is solved analytically so a hitch can't throw the needle off its stop.
var view
var dial: Node3D
var at_rest: Basis
var trigger: Node3D
var drum: Node3D
var lamps: Array[BaseMaterial3D] = []
var position := 0.
var velocity := 0.
var rotation := 0.
var held := 0.
var step := 0.
var lights := -1
var skin: BaseMaterial3D
var rain := 0.


func setup(held_view, model: Node3D) -> void:
	view = held_view
	dial = model.find_child("Needle",true,false)
	at_rest = dial.basis
	drum = model.find_child("Rotor",true,false)
	trigger = model.find_child("Pawl",true,false)
	skin = model.find_child("Housing",true,false).get_active_material(0)
	for i in 3:
		var lens: BaseMaterial3D = model.find_child("Lamp%d" % i,true,false).get_active_material(0)
		lens.metallic = .08
		lens.roughness = .23
		lens.emission_enabled = true
		lens.emission = Color("ff5a19") if i==0 else Color("ffad38")
		lamps.append(lens)
	position = charge()
	tick(0.)


func charge() -> float:
	if view.shown.y>.4:
		return 0.
	return clampf(float(view.game.rounds-view.unseated())/view.game.armory.capacity(),0.,1.)


func pull() -> void:
	velocity = -1.83
	held = .105
	step += TAU/8.


func tick(delta: float) -> void:
	var ratio := charge()
	var travel := position-ratio
	var decay := exp(-15.*delta)
	var c := cos(16.*delta)
	var s := sin(16.*delta)/16.
	position = ratio+decay*(travel*c+(velocity+15.*travel)*s)
	velocity = decay*(velocity*c-(15.*velocity+481.*travel)*s)
	dial.basis = at_rest*Basis(Vector3.BACK,deg_to_rad(128.-256.*clampf(position,-.02,1.02)))
	held = maxf(held-delta,0.)
	trigger.rotation.x = .25*smoothstep(0.,.073,held)
	if drum:
		rotation = lerpf(rotation,step,1.-exp(-32.*delta))
		drum.rotation.z = rotation
	var dots := ceili(ratio*3.)
	if dots!=lights:
		lights = dots
		for i in 3:
			lamps[i].albedo_color = Color("a54913" if i<dots else "341909")
			lamps[i].emission_energy_multiplier = .95 if i<dots else .014


func weather(wet: float) -> void:
	if absf(rain-wet)>.015:
		rain = wet
		skin.roughness = lerpf(1.,.52,wet)
		skin.albedo_color = Color.WHITE.lerp(Color("cbcace"),wet)
