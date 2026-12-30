extends Node3D

# A pose is a pure sample of the treatment clock. Seeking or skipping a beat
# cannot leave a bullet suspended or a hand gripping an invisible tool.
const Tools = preload("res://first_watch/stage/instruments.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")
const EYE := Vector3(.662,1.044,-1.296)
const CHAIR := Vector3(.114,0,-.661)
const FACE := Vector3(.087,1.233,-.704)
const FIRST := 13.1
const PACE := 1.89
const RELEASE := 11.67
const END := 24.5
const COT := Vector3(-.092,.004,-.194)
const WALK := 1.83
var kit := Tools.new()
var camp
var doctor
var student
var camera := Camera3D.new()
var breath := .0
var elapsed := .0
var gaze := .0
var tray_hit := false
var stand_from := Transform3D.IDENTITY


func admit(place) -> void:
	camp = place
	place.ward.add_child(self)
	name = "Treatment"
	add_child(kit)
	kit.lay(camp.k)
	add_child(camera)
	camera.near = .013
	camera.far = 93.
	camera.fov = 59
	camera.make_current()
	doctor = camp.actors.vance
	student = camp.people.vance
	camp.treating = true
	student.collision_layer = 0
	student.global_position = to_global(CHAIR)
	student.global_rotation.y = global_rotation.y+1.72
	doctor.rotation.y = 0.
	doctor.pose("sit",0.,.336)
	doctor.anim.speed_scale = .47
	camp.k.prop(self,"case",Vector3(-.23,0,-.592),.154,1.081)
	camp.k.lamp(self,Vector3(.512,1.686,-.961),"ffe8c3",.532,1.96)
	var fill := SpotLight3D.new()
	fill.position = Vector3(.678,1.178,-1.316)
	fill.spot_range = 1.47
	fill.spot_angle = 27.
	fill.spot_angle_attenuation = .7
	fill.light_energy = .806
	fill.light_specular = .57
	fill.light_color = Color("ffdfb8")
	fill.light_volumetric_fog_energy = .0
	add_child(fill)
	fill.look_at(to_global(Vector3(.181,1.128,-.712)))
	camp.k.lamp(self,Vector3(-.586,1.521,-.338),"bddcff",.68,2.1)
	sample(0.)


func sample(t: float) -> void:
	elapsed = t
	var moving: bool = not Prefs.options.motion
	breath = sin(t*2.19)*.0053+.0152*smoothstep(6.23,7.97,t)*(1.-smoothstep(8.2,9.93,t))
	if not moving:
		breath *= .15
	kit.torso.position.y = breath
	var spot := Tools.SITE+Vector3.UP*breath
	var attending := smoothstep(3.36,4.29,t)*(1.-smoothstep(19.88,21.14,t))
	var halfway := smoothstep(6.25,6.73,t)*(1.-smoothstep(7.29,7.94,t))
	var lean := .312+attending*.237-.135*halfway-.178*smoothstep(20.05,22.,t)
	doctor.reach.lean = lean
	doctor.reach.attention = .962
	doctor.reach.roll = .057*sin(.92*t)
	var look := EYE.lerp(spot,attending*(1.-halfway))
	look = look.lerp(Tools.REST,smoothstep(10.61,11.49,t)*(1.-smoothstep(12.05,12.83,t)))
	doctor.reach.eyes = to_global(look)
	var swab := _compress(t,spot)
	var hand := _extract(t,spot)
	var sewing := _stitch(t,spot)
	var exchange := smoothstep(12.26,12.57,t)
	hand = hand.lerp(sewing,exchange)
	var open := 1.-smoothstep(19.69,20.87,t)
	doctor.reach.curl.r = lerpf(.88,1.037,exchange)
	doctor.reach.curl.l = .281
	doctor.reach.grip("r",to_global(hand),Vector3(1.,-.18,-.266),Vector3(.21,.72,.68),open)
	doctor.reach.grip("l",to_global(swab),Vector3(1.,-.13,.253),Vector3(.19,.926,-.28),open)
	_frame(t,spot,moving)


func _compress(t: float, spot: Vector3) -> Vector3:
	var edge := spot+Vector3(-.068,.017,-.065)
	var hand := edge+Vector3(.012,.034,-.009)*(1.-smoothstep(2.76,4.26,t))
	hand += Vector3(.014*sin(t*2.6),.0,.006*sin(t*3.7))
	var seal := smoothstep(18.69,19.31,t)
	hand = hand.lerp(spot+Vector3(0,.04,0),seal)
	hand.y += .059*sin(seal*PI)
	kit.pad.position = hand
	kit.pad.rotation.y = -.206
	kit.pad.visible = t<19.22
	kit.tape.visible = not kit.pad.visible
	var depart := smoothstep(19.26,19.93,t)
	return hand+Vector3(-.028,.035,-.009)+Vector3(-.203,.074,-.025)*depart


func _extract(t: float, spot: Vector3) -> Vector3:
	var ready := spot+Vector3(-.127,.119,.126)
	var enter := smoothstep(4.381,6.39,t)
	var tip := ready.lerp(spot+Vector3(0,.033,.004),enter)
	tip += Vector3(-.059,-.014,.091)*(1.-smoothstep(.74,3.49,t))
	tip.y -= .032*smoothstep(7.839,8.67,t)
	var pull := smoothstep(9.08,9.86,t)
	tip += Vector3(-.036,.184,.005)*pull
	tip.y += .014*sin(PI*pull)
	var across := smoothstep(10.37,11.532,t)
	var above := Tools.REST+Vector3(.031,.151,-.012)
	tip = tip.lerp(above,across)
	tip.y += .047*sin(PI*across)
	var down := smoothstep(11.84,12.379,t)
	tip = tip.lerp(Tools.REST+Vector3(.119,-.009,0),down)
	var slope := Vector3(-.568,.811,.237).lerp(Vector3(-.994,.051,.035),down)
	var spread := 1.-smoothstep(8.607,8.889,t)+smoothstep(11.55,11.71,t)
	var hand := kit.seize(tip,slope,spread)
	kit.slug.visible = t>9.146
	if t<RELEASE:
		kit.slug.position = tip-Vector3.UP*.009
		kit.slug.rotation = Vector3(-.27,.0,.372-.451*pull)
	else:
		var fall := minf(.181,t-RELEASE)
		var bounce := minf(.114,maxf(0,t-RELEASE-.181))
		var roll := smoothstep(RELEASE,RELEASE+.294,t)
		kit.slug.position = above+Vector3(-.029*roll,-.009-4.53*fall*fall+.38*bounce-3.34*bounce*bounce,-.02*roll)
		kit.slug.rotation = Vector3(.691,-.23,roll*PI*.5)
	return hand


func _stitch(t: float, spot: Vector3) -> Vector3:
	var step := clampf((t-FIRST)/PACE,.0,3.)
	var index := mini(2,int(step))
	var u := clampf(step-index,0,1)
	var anchor := spot+Vector3(-.015,.004,(index-1)*.021)
	var cross := smoothstep(.16,.427,u)
	var pull := smoothstep(.41,.866,u)
	var arc := sin(PI*cross)
	var work := anchor+Vector3(.031*cross-.078*pull,.008-.008*arc+.122*pull,.007*arc+.065*pull)
	var rest := anchor+Vector3(-.079,.116,.055)
	work = work.lerp(rest,1.-smoothstep(.0,.17,u)+smoothstep(.89,1.,u))
	var lifting := smoothstep(12.53,FIRST,t)*(1.-smoothstep(18.75,19.48,t))
	var bed := Tools.REST+Vector3(.095,-.014,.038)
	kit.point.position = bed.lerp(work,lifting)+Vector3.UP*.086*sin(PI*lifting)
	kit.point.rotation.y = lerpf(.0,-.27+arc*1.088,lifting)
	kit.point.rotation.z = lerpf(2.922,1.41+cross*.713,lifting)
	kit.point.visible = true
	kit.sew(anchor,work+Vector3(0,.034,.009),pull)
	for thread in kit.lines:
		thread.visible = thread.visible and u>.142 and step<2.944
	for i in kit.stitches.size():
		kit.stitches[i].visible = step>i+.571
	kit.mark.scale.x = .016*(1.-.847*(step/3.))
	var ret := kit.point.transform*Vector3(.09,.029,.027)+Vector3(.011,.013,.021)
	return ret+Vector3(-.09,.115,-.09)*smoothstep(19.52,19.98,t)


func _frame(t: float, spot: Vector3, moving: bool) -> void:
	var eye := EYE
	var face := FACE+Vector3(.059,-.018,0)
	var target := face.lerp(spot,.46)
	if moving:
		var wound := smoothstep(4.79,6.67,t)*(1.-smoothstep(19.874,21.139,t))
		var follow := smoothstep(10.266,11.87,t)*(1.-smoothstep(12.71,13.9,t))
		var seek := spot+Vector3(-.056,.037,.03)
		seek = seek.lerp(kit.slug.position,smoothstep(9.109,9.821,t)*.61*(1.-smoothstep(10.381,11.518,t)))
		seek = seek.lerp(Tools.REST+Vector3(.051,.108,0),follow*.92)
		target = face.lerp(seek,wound)
		eye += Vector3(.011*sin(.83*t),breath*.82+follow*.031,.012*absf(sin(.52*t)))
	camera.position = eye
	camera.look_at(to_global(target))
	camera.fov = 56.+(.0 if not moving else 2.41*(1.-smoothstep(.98,2.146,t))-
		6.41*smoothstep(6.,8.174,t)*(1.-smoothstep(19.17,20.343,t)))
	stand_from = camera.transform


func stand(t: float) -> void:
	kit.patient.visible = t<.42
	var here := COT+Vector3.UP*1.65
	var focus := to_local(camp.aim_at("ticket"))
	var finish := Transform3D(Basis.looking_at(here.direction_to(focus),Vector3.UP),here)
	var progress := smoothstep(0.,WALK,t)
	if Prefs.options.motion:
		progress = 0. if t<.71 else 1.
	camera.transform = stand_from.interpolate_with(finish,progress)
	camera.position.y += .164*sin(progress*PI)
	camera.fov = lerpf(56.,GameSettings.fov,progress)


func leave() -> void:
	student.global_position = camp.to_global(camp.xy("vance"))
	student.global_rotation.y = camp.heading("vance")
	student.collision_layer = 1
	doctor.reach.release()
	doctor.pose("rest",0.)
	doctor.anim.speed_scale = .78
	doctor.talking = 0.
	camp.treating = false
	if camp.game:
		var p: FPSController = camp.game.player
		p.global_position = to_global(COT)
		p.velocity = Vector3.ZERO
		p.rotation.y = PI-.052
		p.camera.rotation = Vector3(-.081,0,0)
		p.camera.fov = GameSettings.fov
		p.camera.make_current()
	queue_free()
