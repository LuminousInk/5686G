extends RefCounted

const LIMIT_US := 1500
const TRAVEL_US := 8500
var travel := false
var pump_deadline := 0
var travel_pumps := 0
var travel_over := 0
var travel_peak := 0
var travel_sector_peak := 0
var travel_city_peak := 0
var frame := -1
var spent := 0
var sector_peak := 0
var city_peak := 0
var peak := 0
var over := 0
var updates := 0
var counted := false

# Both publishers share one wall-clock window on the loading screen. Manual
# capture ticks outside the desk can still advance within one engine frame.
func start_pump() -> void:
	pump_deadline = Time.get_ticks_usec()+TRAVEL_US


func end_pump() -> void:
	var elapsed := Time.get_ticks_usec()-pump_deadline+TRAVEL_US
	pump_deadline = 0
	travel_pumps += 1
	travel_peak = maxi(travel_peak,elapsed)
	travel_over += int(elapsed>TRAVEL_US)


func begin() -> int:
	if travel:
		return maxi(0,pump_deadline-Time.get_ticks_usec()) if pump_deadline else TRAVEL_US
	var current := Engine.get_process_frames()
	if current!=frame:
		frame = current
		spent = 0
		counted = false
	return maxi(0,LIMIT_US-spent)

func finish(elapsed: int, city: bool) -> void:
	if travel:
		if city:
			travel_city_peak = maxi(travel_city_peak,elapsed)
		else:
			travel_sector_peak = maxi(travel_sector_peak,elapsed)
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
