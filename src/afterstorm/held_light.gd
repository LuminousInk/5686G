extends RefCounted

# The hands are drawn with a different field of view. Match their existing
# fill pair to the open sky, overhead shade and location of each discharge.
const DAY := Color("ffe2bd")
const GREY := Color("bbcce9")
const ELECTRIC := Color("c5e0ff")
const RIM := Vector3(.55,.35,-.5)
var cover := 0.
var damp := 0.
var applied := 0.
var flash_strength := 0.


func tick(host, delta: float) -> void:
	var tool = host.game.armory.view
	if not tool is Viewmodel or tool.lamps.size()!=2:
		return
	var eye: Vector3 = host.game.player.camera.global_position
	var inside: float = maxf(host.sound.room.shelter,1.-host.skyline.exposure_at(eye))
	cover = lerpf(cover,inside,1.-exp(-4.4*delta))
	var water: float = host.rain*host.skyline.exposure_at(eye,Vector2(host.wind.x,host.wind.z)*.021)
	damp = clampf(damp+delta*(water*.37*(1.-damp)-.014*(1.-water)),0.,1.)
	if host.wetness==0. and host.rain==0.:
		damp = 0.
	if tool.meter:
		tool.meter.weather(damp)
	var day: float = host.daylight
	var shadow: float = clampf((host.cloud-.08)/.92,0.,1.)
	var pulse: float = host.flash*(1.-.76*cover)
	var sky := (.45+.55*day)*(1.-.31*shadow)*(1.-.29*cover)
	var warm: OmniLight3D = tool.lamps[0]
	var cold: OmniLight3D = tool.lamps[1]
	var direction := RIM
	if pulse>.002:
		var source: Vector3 = host.skyline.flash_origin
		direction = tool.global_basis.inverse()*eye.direction_to(source)
		direction = RIM.lerp(direction*.72,smoothstep(.002,.3,pulse))
	var projected := clampf(shadow*.66+(1.-day)*.41+.71*pulse,0.,1.)
	warm.light_color = DAY.lerp(GREY,projected).lerp(ELECTRIC,pulse)
	warm.light_energy = lerpf(2.,4.6,tool.aim)*(sky+1.21*pulse)
	cold.position = direction
	cold.light_color = GREY.lerp(ELECTRIC,pulse)
	cold.light_specular = .05+.39*pulse
	cold.light_energy = .7*sky+3.6*pulse
	applied = sky
	flash_strength = pulse
