class_name FrontWords
extends RefCounted

# What the title, death and end pages say. A line that starts "Key) " is a choice.
const HEADS := {"title":"FALLOUT: LONE STAR","dead":"YOU DIED","won":"THE YARD HOLDS","credits":"CREDITS"}
# Licences ask for these wherever the game goes, so they are inside it and not only in a file beside it.
const CREDITS := ["Fan-made. Not affiliated with or endorsed by Bethesda.",
	"Creatures, heavy, their moves, gloves and four guns: Unvanquished (unvanquished.net).",
	"Tyrant: Daniel McCarthy, gavlig, Gregstein. CC BY-SA 4.0",
	"Skitter: Gregstein, DandoomBuggy, gavlig. Stalker: Sewer Hrehorowicz, Cupside, Stannum",
	"Dragoon: Khaos, RXMT, Enneract, Viech, gavlig. Heavy: PhilZero, lhdc, Stannum, gavlig, Ishq",
	"Rattler: AlexBo, Vlad Hristev, Burning Ice, Enneract. Gloves: Angelo, RXMT, Stannum",
	"Sundog: Unvanquished team. Arcwell: Stannum, Ishq. Zenith: Stannum. All CC BY-SA 3.0",
	"Marauder: Sewer Hrehorowicz, Osiris, Russ Briggeman Jr. CC BY-SA 2.5",
	"All converted, renamed and resized. Our versions keep the same licences: share alike.",
	"creativecommons.org/licenses/by-sa/4.0 (also /3.0 and /2.5)",
	"Laser rifle: AER9 by Sergey Khanin, adapted. CC BY 4.0","creativecommons.org/licenses/by/4.0",
	"Hands: Handcraft by kevintngo, MIT. Laser sound: Lentikula, CC0. Font: Share Tech Mono, OFL","Temple: Poly Haven, CC0. Robots: Quaternius, CC0. People: over MakeHuman CC0 work. Godot Engine, LimboAI and Terrain3D, MIT","","Enter) Back"]


static func lines(front) -> Array:
	var list := []
	if front.state=="credits":
		return CREDITS
	match front.state:
		"title":
			list = ["Fan-made beta. Hold the rail yard for six waves.","",
				"WASD  Move      Mouse  Look      Shift  Sprint","Left click  Fire      Right click  Aim      R  Reload","V  Start a wave      E  Interact      Tab  Field Pad","",
				"Enter) Start"]
			if front.saved_game():
				list.append("C) Continue")
			list.append("K) Credits")
		"dead": list = ["Wave %d got through." % (front.game.yard.defense.completed+1),"","Enter) Try again"]
		"won": list = ["That is the end of the beta. Thanks for playing.","","Enter) Stay in the yard"]
	list.append("Q) Quit")
	if front.touch and front.state=="title":
		list[2] = "Left thumb  Move      Right thumb  Look"
		list[3] = "Hold FIRE to shoot. Tap AIM for the sights."
		list[4] = "Tap WAVE when you are ready."
	return list
