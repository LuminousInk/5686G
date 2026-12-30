extends RefCounted

# A deputy, a story lead and a survivor in the yard all resolve to the same ID.
const LOOKS := {
	"ticket":{"brow":0.68,"warmth":0.0,"body":1,"skin":2,"hair":0,"tint":0,"dye":3,"band":1,"coat":true,"scarf":true},
	"vance":{"gloves":true,"brow":0.912,"warmth":0.14,"body":1,"skin":4,"hair":2,"tint":0,"dye":5,"band":1,"scarf":false},
	"pilar":{"brow":0.4,"warmth":0.2,"body":1,"skin":3,"hair":1,"tint":2,"dye":1,"band":4,"coat":true,"scarf":false},
	"deacon":{"brow":0.3,"warmth":0.01,"body":0,"skin":5,"hair":1,"tint":0,"dye":2,"band":0,"beard":1,"plates":true},
	"lyle":{"brow":0.51,"warmth":0.38,"body":0,"skin":1,"hair":3,"tint":3,"dye":0,"band":5,"scarf":false,"coat":true},
	"nettie":{"brow":0.745,"warmth":0.53,"body":1,"skin":0,"hair":3,"tint":4,"dye":2,"band":1,"scarf":true}
}
const PITCH := {
	"ticket":"Kept the books through the ambush. Every name, even the missing.",
	"vance":"Patched up your chest with the last sterile needle in the kit.",
	"pilar":"Drove the truck in on three good wheels and a bare rim.",
	"deacon":"Walked behind the last rig to cover its tracks in the dust.",
	"lyle":"Pulled a live fuse out of a burning dashboard with his teeth.",
	"nettie":"Ladled out seven bowls before she knew if you would wake up."
}
const CLAIMS := {
	"ticket":["Half-Life Syndicate","Fort Worth Stockyards","Northwest","A stolen ledger"],
	"vance":["Order of the Ashen Rose","Mission San José","Mission road","A sealed letter"],
	"pilar":["Asphalt Comanches","Nuk-ee’s, Hillsboro","North","A tow chain"],
	"deacon":["Texas Rangers","New Austin Capitol","South","A missing patrol"],
	"lyle":["Wattz Electronics","Taylor fabrication plant","Southeast","A live signal"],
	"nettie":["Eden","Canyon Dam","Southwest","A green cutting"]
}
