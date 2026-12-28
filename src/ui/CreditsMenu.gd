class_name CreditsMenu extends InfoScreen

## Who made what is in the game. Opened from the title screen.

const CREDITS := {
	"Buildings, ships, people and props": "POLYGON Pirates by Synty Studios, and PolyPirates",
	"Animals and fish": "Quaternius",
	"Coral, kelp and seashore": "MiniPoly and Poly by Google, from Poly Pizza (CC-BY 3.0, recoloured)",
	"Character animation": "Adobe Mixamo and PolyPirates",
	"Interface art": "Kenney",
	"Music": "Blackmoor Tides by Matthew Pablo (CC-BY 3.0), RandomMind, Thimras, Spring Spring, TAD,\nyd, Tozan, the Old Guard Fife and Drum Corps, U.S. Naval Academy Glee Club",
	"Sound effects": "Pirate Pack Vol 1 by JC Sounds (CC-BY 4.0), Kenney, rubberduck, untamedpixels, StarNinjas,\nqubodup, Thimras, yorgen and others",
	"Water reflections": "Based on Godot SSR Water by Marcel Bankmann",
	"Debug overlay": "Debug Menu by Hugo Locurcio",
	"Engine": "Godot Engine, by Juan Linietsky, Ariel Manzur and contributors; logo by Andrea Calabró (CC BY 4.0)",
}


func _fill(box: VBoxContainer) -> void:
	box.add_child(_label("CREDITS", 30, PirateTheme.GOLD))
	var rows := GridContainer.new()
	rows.columns = 2
	rows.add_theme_constant_override("h_separation", 28)
	rows.add_theme_constant_override("v_separation", 10)
	box.add_child(rows)
	for subject: String in CREDITS:
		rows.add_child(_label(subject, 16, PirateTheme.GOLD))
		rows.add_child(_label(CREDITS[subject], 16, PirateTheme.PARCHMENT))
	box.add_child(_label("The full licences are in THIRD_PARTY_NOTICES.md and LICENSE.godot.txt, next to the game.", 14, PirateTheme.PARCHMENT))
