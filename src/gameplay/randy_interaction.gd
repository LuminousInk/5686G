extends RefCounted
# Optional source-only helper. Only Interact.gd's actual ray-hit branch calls this.
const TAG := "npc.mr_handy_randy"
const QUEST := "act1_randy_recovery"
const INSPECT := "randy_inspect"
const REPAIR := "randy_reactivate"

static func is_randy(body: Node) -> bool:
	return body != null and body.get_meta("asset_tag","")==TAG

# After the real signed/legacy repair, only the actual Mr. Handy hit may
# preempt the broad First Watch camp work-order cone for his diagnostic.
static func diagnostic_target(game,body: Node) -> bool:
	return is_randy(body) and game.ticket.quest.stage=="inspect" and game.story.engine_diagnostic_ready() and (game.watch==null or not game.watch.busy())


static func hint(game) -> String:
	if not game.story.quests.has(QUEST):
		return "Inspect Randy"
	if game.story.has("randy_online"):
		return "Ask Randy to inspect No. 6" if game.ticket.quest.stage=="inspect" and game.story.engine_diagnostic_ready() else "Check Randy status"
	if game.story.can(INSPECT):
		return "Inspect Randy"
	return "Wake Randy (3 circuitry, you have %d)" % game.bag.count("circuitry")

static func use(game, body: Node) -> bool:
	if not is_randy(body) or game.hp<=0 or game.modal or game.car.driving or game.yard.selected>=0 or game.yard.defense.active:
		return false
	if not game.story.quests.has(QUEST):
		game.notify("Randy offline")
		return true
	if game.story.has("randy_online"):
		if diagnostic_target(game,body):
			return game.ticket.randy_diagnostic(body)
		game.news.say("Randy","Maintenance Unit #06-SFP online. No. 6 is holding for now, boss. The reactor still needs work.")
		return true
	if game.story.can(INSPECT):
		if not game.story.apply(INSPECT):
			return false
		game.notify("Randy offline   ·   E  Fit 3 circuitry")
		return true
	if not game.story.can(REPAIR):
		return false
	if game.bag.count("circuitry")<3:
		game.notify("Need 3 Circuitry to reactivate Randy · %d carried" % game.bag.count("circuitry"))
		return false
	if not game.story.apply(REPAIR):
		return false
	game.news.say("Randy","Santa Fe Maintenance Unit #06-SFP online. Good to have a crew again, boss.")
	return true
