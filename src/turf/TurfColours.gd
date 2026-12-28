class_name TurfColours
extends RefCounted
## The mast in the middle of a street, flying the colors of whoever holds it.

const MAST := preload("res://Assets/models/flags/flag_mast.tscn")
const PENNANT_HEIGHT := 3.5
const PENNANT_SCALE := 0.6
const SIGN_HEIGHT := 2.7
const SIGN_RANGE := 35.0
const SIGN_OFFSET := 40.0


## A mast for street `id` under `holder`'s colors, not yet placed in the world.
static func make(world: WorldGame, id: StringName, holder: StringName) -> Node3D:
	var root := Node3D.new()
	root.name = "TurfMast_%s" % String(id).replace("/", "_")
	root.set_meta("turf_holder", holder)
	root.add_child(MAST.instantiate())
	world.get_node("FactionWarDirector")._attach_banner_visual(root, holder)
	if holder == TurfLedger.PLAYER:
		# Free Captains fly the same skull, so yours has a green pennant under it.
		var pennant := GarrisonLoadout.make_colored_flag(GarrisonLoadout.owner_chart_color(holder))
		pennant.position.y = PENNANT_HEIGHT
		pennant.scale = Vector3.ONE * PENNANT_SCALE
		root.add_child(pennant)
	root.add_child(_make_sign(id, holder))
	return root


static func _make_sign(id: StringName, holder: StringName) -> Label3D:
	var board := Label3D.new()
	board.name = "StreetSign"
	board.text = "%s\n%s" % [TurfCatalog.DISTRICTS[id].name, TurfCatalog.GANGS[holder].name]
	board.modulate = GarrisonLoadout.owner_chart_color(holder).lightened(LandEncounterCast.LABEL_LIGHTEN)
	board.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	board.font_size = 40
	board.outline_size = 10
	board.position.y = SIGN_HEIGHT
	# Beside the pole, which would otherwise cut through the words.
	board.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	board.offset.x = SIGN_OFFSET
	board.visibility_range_end = SIGN_RANGE
	return board
