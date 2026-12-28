extends RefCounted
## One watch per live cargo leg. No entry cost, spawn or reserved quest slot.
const RANGE := 70.0
const SECONDS := 20.0
const PAY := 35
var together := 0.0
var absent := 0.0


func advance(delta: float, alongside: bool, underway: bool) -> void:
	if not alongside:
		absent += delta
		if absent >= 5.0:
			together = 0.0
		return
	absent = 0.0
	if underway:
		together = minf(SECONDS, together + delta)


func label(port: StringName) -> String:
	var status := "Stay alongside" if together >= SECONDS else "Escort %d/%ds" % [int(together), int(SECONDS)]
	return "%s • %s • %dG" % [String(port).capitalize(), status, PAY]


func finish(arrived: bool) -> bool:
	var earned := arrived and together >= SECONDS and absent == 0.0
	together = 0.0
	absent = 0.0
	return earned
