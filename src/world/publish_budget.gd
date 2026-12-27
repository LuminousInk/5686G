extends RefCounted

const LIMIT_US := 1500
var travel := false
var frame := -1
var spent := 0
var sector_peak := 0
var city_peak := 0
var peak := 0
var over := 0
var updates := 0
var counted := false

func begin() -> int:
	if travel:
		return 1000000
	var current := Engine.get_process_frames()
	if current!=frame:
		frame = current
		spent = 0
		counted = false
	return maxi(0,LIMIT_US-spent)

func finish(elapsed: int, city: bool) -> void:
	if travel:
		return
	updates += 1
	spent += elapsed
	if city:
		city_peak = maxi(city_peak,elapsed)
	else:
		sector_peak = maxi(sector_peak,elapsed)
	peak = maxi(peak,spent)
	if spent>LIMIT_US and not counted:
		over += 1
		counted = true
