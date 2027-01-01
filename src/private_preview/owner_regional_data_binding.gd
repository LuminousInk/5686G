extends RefCounted

# Public source-neutral optional-data binding. Intentionally no private pack
# identities, paths, catalogs or opt-in feature. A separate exact owner-only
# source overlay may supply an immutable binding after independent qualification.
static func requested()->bool:
	return false

static func trusted()->Dictionary:
	return {}
