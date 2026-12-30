extends RefCounted

# The coal tipple and west water tank in assets/props/yard.py have their
# original beam and tank collisions. Add hardware above track clearance,
# sharing the roundhouse's two metal surfaces and weather response.
const STEEL := Color("474345")
const TAR := Color("292324")
const GALVANIZED := Color("86877e")
const PAINT := Color("943f2480")
const CAUTION := Color("c18b3680")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK


static func build(body, trim, plan: Dictionary) -> void:
	var shifts: Array = plan.yard.shifts if YardMoves.ready() else []
	gantry(body, trim, offset(Vector2(22.5,3.5), shifts))
	tank(body, trim, offset(Vector2(-16.,10.), shifts))


# In the complete optional archive the whole loading bridge and west tower
# relocate before play. Follow the same site bounds as YardMoves.apply.
static func offset(at: Vector2, shifts: Array) -> Vector3:
	for row in shifts:
		if at.x > row[0] and at.y > row[1] and at.x < row[2] and at.y < row[3]:
			return Vector3(row[4],0.,row[5])
	return Vector3.ZERO


static func gantry(body, trim, moved := Vector3.ZERO) -> void:
	var first := moved + Vector3(22.5, 7., -6.)
	var last := first + 19. * Z
	for i in 11:
		var p := first + Z * (i * 1.9)
		for side in [-1.,1.]:
			var flange: Vector3 = p + X * (side * 1.5)
			trim.block(STEEL, flange - .61 * UP, Vector3(.121,1.26,.135))
			if i % 2 == 0:
				trim.block(PAINT, flange - .078 * UP, Vector3(.24,.334,.391))
			if i == 0 or i == 10:
				body.beam(STEEL, flange - UP * 2.34, flange - X * side * 1.02 - 1.2 * UP, .128)
		if i % 2 == 0:
			body.block(STEEL, p, Vector3(3.,.21,.19))
		trim.block(STEEL, p - 1.514 * X + .62 * UP, Vector3(.062,1.11,.063))
		if i < 10:
			trim.block(CAUTION if i in [0,1,2,9] else STEEL,
				p - 1.506 * X + .189 * UP + .95 * Z, Vector3(.057,.175,1.89))
	# Walkway, guard rails, crane beam and lower flange.
	body.beam(TAR, first - 1.24 * X + .14 * UP, last - 1.24 * X + .14 * UP,.72,.093)
	for h in [.61,1.17]:
		trim.beam(STEEL, first - 1.514 * X + h * UP, last - 1.514 * X + h * UP,.047)
	body.beam(STEEL, first - .17 * UP, last - .17 * UP,.17,.34)
	trim.beam(GALVANIZED, first - .34 * UP, last - .34 * UP,.36,.056)
	for i in 6:
		var p := first + Z * (3.8 + i * 1.9) + X * 1.32 - .13 * UP
		trim.cable(TAR, p, p + 1.9 * Z, .31 + .19 * cos(i), .034)
	# Twin sheaves and short reeved wire rope, parked high at the north stop.
	var winch := first + 3.8 * Z - .61 * UP
	body.block(PAINT, winch, Vector3(1.32,.49,1.74))
	body.pipe(STEEL, winch - .79 * X, winch - .42 * X, .26)
	for side in [-1.,1.]:
		var drum: Vector3 = winch + Z * (.56 * side)
		trim.pipe(TAR, drum - .73 * X, drum + .72 * X, .29)
		trim.pipe(CAUTION, drum - .75 * X, drum - .732 * X, .201)
		trim.block(CAUTION, drum - .75 * X, Vector3(.018,.23,.23))
		for x in [-.18,.18]:
			trim.beam(TAR, drum + x * X, winch + x * X + Z * .19 * side - .89 * UP, .038)
	body.block(CAUTION, winch - .91 * UP, Vector3(.51,.32,.71))
	trim.block(TAR, winch - .91 * UP, Vector3(.56,.33,.126))


static func tank(body, trim, moved := Vector3.ZERO) -> void:
	var top := moved + Vector3(-16., 8.12, 10.)
	body.pipe(GALVANIZED, top, top + .73 * UP, 2.23, .31, 18)
	body.pipe(STEEL, top - .092 * UP, top + .04 * UP, 2.248, 2.248, 18)
	body.pipe(TAR, top + .72 * UP, top + .99 * UP, .32)
	body.block(STEEL, top + .99 * UP, Vector3(.75,.075,.75))
	for i in 18:
		var radial := outside(i)
		trim.beam(STEEL, top + .31 * radial + .75 * UP, top + 2.25 * radial, .047)
		if i > 5 and i < 14:
			continue
		# Service gallery wrapping the side of the tank facing the depot.
		var a := top + radial * 2.58 - 3.16 * UP
		var b := top + outside(i + 1) * 2.58 - 3.16 * UP
		trim.block(STEEL, a + .456 * UP, Vector3(.055,.975,.055))
		trim.beam(STEEL, a + .94 * UP, b + .94 * UP, .051)
		trim.beam(TAR, a + .47 * UP, b + .47 * UP, .042)
		body.beam(STEEL, a - .284 * radial, b - .284 * outside(i + 1), .636, .084)
		if i % 2 == 0:
			trim.beam(STEEL, a, top + radial * 1.58 - 3.87 * UP, .091)
	# Fixed ladder, valve handwheel and flanged overflow tied to the deck.
	var ladder := top + outside(16) * 2.354
	var across := outside(16).cross(UP)
	for s: float in [-.233,.233]:
		trim.beam(GALVANIZED, ladder + s * across - 3.16 * UP, ladder + s * across + .42 * UP,.065)
		for h in [.33,1.87,2.94]:
			var foot: Vector3 = ladder + s * across - h * UP
			trim.beam(STEEL, foot, foot - outside(16) * .327,.053)
	for i in 11:
		var p := ladder - UP * (i * .303)
		trim.beam(STEEL, p - .25 * across, p + .25 * across, .055)
	var drain := top + outside(1) * 2.22 - .83 * UP
	body.pipe(PAINT, drain, drain - 2.62 * UP, .125, .125, 8)
	trim.pipe(STEEL, drain - .41 * outside(1), drain, .126)
	for h in [.115,1.69,2.57]:
		trim.pipe(STEEL, drain - UP * h, drain - UP * (h + .064), .184, .184, 8)
	for i in 9:
		var p := drain - 1.71 * UP + .192 * outside(1)
		var u := outside(1).cross(UP)
		if i % 3 == 0:
			trim.beam(PAINT, p, p + .22 * (u * cos(TAU*i/9.) + UP * sin(TAU*i/9.)),.029)
		trim.beam(PAINT, p + .22 * (u * cos(TAU*i/9.) + UP * sin(TAU*i/9.)),
			p + .22 * (u * cos(TAU*(i+1)/9.) + UP * sin(TAU*(i+1)/9.)), .034)
	trim.beam(STEEL, drain - 1.71 * UP, drain - 1.71 * UP + .209 * outside(1), .055)


static func outside(index: int) -> Vector3:
	var angle := TAU * index / 18.
	return Vector3(cos(angle), 0., sin(angle))
