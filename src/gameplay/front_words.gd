class_name FrontWords
extends RefCounted

# What the title, death and end pages say. A line that starts "Key) " is a choice.
const HEADS := {"title":"FALLOUT: LONE STAR","dead":"YOU DIED","won":"THE YARD HOLDS"}


static func lines(front) -> Array:
	var list := []
	match front.state:
		"title":
			list = ["Fan-made beta. Hold the rail yard for five waves.","",
				"WASD  Move      Mouse  Look      Shift  Sprint","Left click  Fire      Right click  Aim      R  Reload","V  Start a wave      E  Interact      Tab  Field Pad","",
				"Enter) Start"]
			if front.saved_game():
				list.append("C) Continue")
		"dead": list = ["Wave %d got through." % (front.game.yard.defense.completed+1),"","Enter) Try again"]
		"won": list = ["That is the end of the beta. Thanks for playing.","","Enter) Stay in the yard"]
	list.append("Q) Quit")
	if front.touch and front.state=="title":
		list[2] = "Left thumb  Move      Right thumb  Look"
		list[3] = "Hold FIRE to shoot. Tap AIM for the sights."
		list[4] = "Tap WAVE when you are ready."
	return list
