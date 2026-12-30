extends "res://actors/moves/stalker.gd"

# Hephaestus calls it a dog. It circles until it is whistled in.
const KEEN := 260
var keen := 0


func begin() -> void:
	super()
	rhythm = 66
	lead = .7
	patience = 300


func sent() -> void:
	keen = KEEN
	patience = 0
	rest = 0
	haste = 1.25


func act(distance: float) -> bool:
	if keen>0:
		keen -= 1
		patience = 0
		if keen==0:
			haste = 1.0
			patience = 300
	return super(distance)
