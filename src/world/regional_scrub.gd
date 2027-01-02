extends RefCounted

const Survey = preload("res://world/regional_survey.gd")
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")


# Independent stream: never reseed an existing stand or move the next
# cell's trees. Publish through the current woodland and rubble batches.
static func scatter(woods, parent: Node3D, row: Array) -> void:
	var terrain = woods.relief
	var pears := []
	var shrubs := []
	var trees := []
	var dice := RandomNumberGenerator.new()
	var center: Vector2 = row[0]
	var area := Rect2(center-row[1],row[1]*2).grow(-12)
	dice.seed = row[3]+300
	woods.rng.seed = row[3]+400
	var cover := FastNoiseLite.new()
	cover.seed = row[3]
	cover.frequency = .018
	var prairie: bool = row[5]==Survey.PRAIRIE
	for i in 56:
		var group := center+Vector2(dice.randf_range(-90,90),dice.randf_range(-110,110))
		var density := cover.get_noise_2dv(group)
		if density<-.24:
			continue
		for j in (5 if density>.22 else 3):
			var q := group+Vector2(dice.randf_range(-8,8),dice.randf_range(-8,8))
			var p := Vector3(q.x,0,q.y)
			if not area.has_point(q) or not woods.clear_site(p,6):
				continue
			var slope := gradient(terrain,q).length()
			if slope>.47:
				continue
			p.y = woods.ground_range(p).x-.06
			if j<2 or (prairie and density<.36):
				woods.bunchgrass(p,60,dice)
			elif slope>.12:
				woods.plant(p,dice.randf_range(2.2,4.6),dice.randf()<.32)
			elif i%5==0 and not prairie:
				if dice.randf()<.5:
					pears.append(Transform3D(Basis(Vector3.UP,dice.randf()*TAU),p))
			elif i%3==0 or prairie:
				trees.append([p,dice.randf_range(3.2,5.8),6+dice.randi()%2,dice.randf()])
			else:
				shrubs.append(Transform3D(Basis(Vector3.UP,dice.randf()*TAU),p))
	# Broad, broken sweeps of cured grass between the taller stands.
	# Keep this draw stream independent of the pear and scrub layouts.
	var straw := RandomNumberGenerator.new()
	straw.seed = row[3]+610
	woods.rng.seed = row[3]+620
	for z in range(-115,116,10):
		for x in range(-95,96,10):
			var q := center+Vector2(x+straw.randf_range(-5,5),z+straw.randf_range(-5,5))
			if not area.has_point(q):
				continue
			var patch := cover.get_noise_2dv(q+Vector2(66,24))
			if patch<(-.19 if prairie else .04) or gradient(terrain,q).length()>.29:
				continue
			var p := Vector3(q.x,0,q.y)
			if woods.clear_site(p,6):
				woods.bunchgrass(p,60,straw)
	if pears.is_empty() and shrubs.is_empty() and trees.is_empty():
		return
	var wild := YardWilds.new()
	wild.root = parent
	if pears:
		wild.strew("PricklyPear",YardPear.clump(dice),pears,65)
	if shrubs and Landscape.has_scene("res://archive/canyon/shrub_02.gltf"):
		var pieces := YardWilds.parts("res://archive/canyon/shrub_02.gltf","shrub_02_a")
		wild.strew("Creosote",pieces,shrubs,55,Color(1.15,1.12,.84),false)
	if trees and Landscape.has_texture(YardPlants.ROOT+"scrub_cards.webp"):
		parent.add_child(YardFar.stand(trees,dice))


static func gradient(profile, p: Vector2) -> Vector2:
	var dx: float = profile.grade(p.x+4,p.y)-profile.grade(p.x-4,p.y)
	var dz: float = profile.grade(p.x,p.y+4)-profile.grade(p.x,p.y-4)
	return Vector2(dx,dz)/8.


static func talus(rocks, cell: int, span: float) -> void:
	var profile = rocks.landscape.zone.relief
	for row in profile.pastures:
		var center: Vector2 = row[0]
		if row[5]!=Survey.HILLS or floori(-center.y/span)!=cell:
			continue
		rocks.rng.seed = row[3]+500
		for i in 110:
			var p := center+Vector2(rocks.rng.randf_range(-82,82),rocks.rng.randf_range(-90,90))
			var up := gradient(profile,p)
			if up.length()<.245:
				continue
			p -= up.normalized()*rocks.rng.randf_range(1.5,11.)
			var radius := .16+.83*pow(rocks.rng.randf(),3)
			rocks.stone(Vector3(p.x,0,p.y),radius,radius*.58,false)
