class_name TruckEngine
extends RefCounted

# Torque curve, slipping clutch and an automatic box. Gear -1 is reverse, 0 is neutral.
var spec: Dictionary
var gear := 1
var rpm := 750.0
var load := 0.0
var throttle := 0.0
var shifting := 0.0
var hold := 0.0
var shifted := false


func _init(config: Dictionary) -> void:
	spec = config
	rpm = spec.idle


func reset() -> void:
	gear = 1
	rpm = spec.idle
	throttle = 0
	load = 0
	shifting = 0
	hold = 0


func ratio() -> float:
	return -spec.reverse if gear<0 else 0.0 if gear==0 else spec.gears[gear-1]


func torque(at: float) -> float:
	var curve: Array = spec.torque
	for i in range(1,curve.size()):
		if at<curve[i][0]:
			return lerpf(curve[i-1][1],curve[i][1],clampf(inverse_lerp(curve[i-1][0],curve[i][0],at),0,1))
	return 0.0 if at>spec.redline*1.04 else curve[-1][1]


# Tread speed of the driven wheels in, total drive force at the treads out.
func turn(pedal: float, tread: float, radius: float, delta: float) -> float:
	throttle = move_toward(throttle,pedal,delta*(6 if pedal<throttle else 4.5))
	shifting = maxf(0,shifting-delta)
	hold = maxf(0,hold-delta)
	shifted = false
	var wheel := tread/radius*60/TAU
	var geared := wheel*ratio()
	if gear>0 and shifting==0 and hold==0:
		var up := lerpf(2250,3950,throttle)
		var down := lerpf(1050,2050,throttle)
		if geared>up and gear<spec.gears.size():
			change(gear+1)
		elif geared<down and gear>1 and wheel*spec.gears[gear-2]<up*.96:
			change(gear-1)
		geared = wheel*ratio()
	# The converter lets the engine run ahead of a slow truck.
	var stall := lerpf(spec.idle,1900,throttle)
	var goal := maxf(geared,stall) if shifting==0 else maxf(geared,spec.idle)
	rpm = lerpf(rpm,clampf(goal,spec.idle*.9,spec.redline*1.05),1-exp(-delta*(14 if shifting==0 else 9)))
	if shifting>0 or gear==0:
		load = 0
		return 0
	var pull := torque(maxf(geared,stall))*throttle
	var drag: float = spec.drag*(1-throttle)*clampf((geared-spec.idle*.6)/1800,0,1.6)
	var fade := clampf((spec.limit-absf(tread))/1.6,0,1) if gear>0 else clampf((8.5-absf(tread))/1.5,0,1)
	load = throttle*fade
	return (pull*fade-drag)*ratio()*spec.efficiency/radius


func change(to: int) -> void:
	gear = to
	shifting = spec.shift
	hold = .75
	shifted = true


# Engine parts turned by each driven wheel.
func carried() -> float:
	return 0.0 if shifting>0 or gear==0 else spec.inertia*ratio()*ratio()/4
