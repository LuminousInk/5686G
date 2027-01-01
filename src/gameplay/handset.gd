class_name Handset
extends RefCounted

# Phones report real pixels, so a 2340x1080 screen looks larger than a desktop
# window. Phone layouts compare and draw in density-independent units instead:
# 160 to the inch, the size a thumb and an eye actually meet.
const BASE := 160.0
# Tests name a screen here. Zero asks the platform.
static var pretend_dpi := 0


static func density(window: Window) -> float:
	var found := 1.0
	if pretend_dpi>0:
		found = pretend_dpi/BASE
	elif OS.get_name()=="Android":
		found = DisplayServer.screen_get_dpi(window.current_screen)/BASE
	elif OS.get_name() in ["iOS","Web"]:
		found = DisplayServer.screen_get_scale(window.current_screen)
	# Never report a window larger than its own pixels.
	return maxf(1.0,found) if is_finite(found) else 1.0


static func units(window: Window) -> Vector2:
	return Vector2(window.size)/density(window)
