class_name Creatures
extends RefCounted

# Body and timing of each imported creature. Its health, damage and speed are in content/enemies.
# radius, height, up: the collider. rear: a sphere for what trails behind (radius, height, distance).
# bulk: room beyond a person's, and marks one too heavy to flinch. windup and length: ticks to the hit and of the swing.
# nerve: ticks before the next hit can stop it again, so a light body is not held still by a fast trigger.
# stride: ground speed the run clip was made for, measured at the planted foot; below nought plays it backwards. swing: clip speed. die: clip. scale: the model's own size times this.
const FORMS := {
	"tyrant":{"radius":.95,"height":2.7,"up":1.36,"rear":[.7,1.05,1.05],"bulk":.95,"reach":3.1,"windup":20,"length":74,"stride":3.5,"swing":1.0,"die":"die2"},
	"skitter":{"radius":.42,"height":.86,"up":.44,"bulk":0.0,"reach":1.9,"windup":14,"length":48,"stride":3.0,"swing":2.6,"die":"die"},
	"radroach":{"radius":.42,"height":.85,"up":.44,"bulk":0.0,"reach":1.9,"windup":12,"length":30,"stride":2.4,"swing":1.2,"die":"die"},
	"stalker":{"radius":.52,"height":1.25,"up":.64,"bulk":0.0,"reach":2.2,"windup":14,"length":44,"stride":4.4,"swing":1.0,"die":"die"},
	"marauder":{"radius":.72,"height":1.7,"up":.87,"bulk":.5,"reach":2.7,"windup":12,"length":50,"stride":7.4,"swing":.75,"die":"die"},
	"dragoon":{"radius":.85,"height":2.1,"up":1.07,"rear":[.6,1.1,.95],"bulk":.8,"reach":3.0,"windup":18,"length":60,"stride":2.3,"swing":.9,"die":"die"},
	"heavy":{"radius":.5,"height":2.1,"up":1.06,"bulk":.3,"reach":2.45,"windup":22,"length":70,"stride":2.95,"swing":1.0,"die":"die","muzzle":Vector3(-.165,1.687,1.15)},
	"gandy":{"radius":.72,"height":2.4,"up":1.21,"bulk":.7,"reach":3.0,"windup":24,"length":80,"stride":4.3,"swing":1.0,"die":"die","eye":2.2},
	"conductor":{"radius":.63,"height":2.62,"up":1.32,"bulk":.5,"reach":2.8,"windup":26,"length":84,"stride":2.95,"swing":1.0,"die":"die","muzzle":Vector3(-.165,1.687,1.15),"scale":1.25}
}

# The Horde's people: they shout, and they stamp.
const HORDE := ["heavy","gandy"]

# Robots by other makers: only their size, stride and where the barrels end.
const MACHINES := {"security_bot":{"radius":.62,"height":1.56,"up":.79,"stride":1.9,"muzzle":Vector3(-.23,1.14,.86)}}


static func form(id: String) -> Dictionary:
	return FORMS.get(id,MACHINES.get(id,{}))


static func collide(body: CharacterBody3D, shape: CollisionShape3D, id: String) -> void:
	var spec := form(id)
	if spec.is_empty():
		return
	shape.shape.radius = spec.radius
	shape.shape.height = spec.height
	shape.position.y = spec.up
	if spec.has("rear"):
		var rear := CollisionShape3D.new()
		rear.shape = SphereShape3D.new()
		rear.shape.radius = spec.rear[0]
		rear.position = Vector3(0,spec.rear[1],spec.rear[2])
		body.add_child(rear)


# The middle of a body, low for the small ones. Guns aim here.
static func middle(body: CharacterBody3D) -> Vector3:
	return body.global_position+Vector3.UP*minf(1,form(body.get_meta("enemy","")).get("up",1.0))
