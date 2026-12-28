extends RefCounted


static func settle(world) -> bool:
	# These manual ticks all share one Engine process frame. Use the same
	# loading allowance as fast travel or the publish budget never refills.
	var was_travelling: bool = world.budget.travel
	world.budget.travel = true
	for tick in 10000:
		if not world.cities.busy() and not world.sectors.busy():
			break
		world.cities._process(.016)
		world.sectors._process(.016)
		OS.delay_msec(1)
	world.budget.travel = was_travelling
	return not world.cities.busy() and not world.sectors.busy() and not world.sectors.failed
