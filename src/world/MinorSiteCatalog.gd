class_name MinorSiteCatalog
extends RefCounted

## Authored minor sites between the seven named islands. Positions are fixed
## world offsets (not random) so tests and sea traffic can reason about them.
## Sites start undiscovered — no chart mark until the player physically visits.
##
## Every position was scaled x1.6 when the named ring widened from 300 m to
## IslandLayout.NAMED_RING_RADIUS. Left alone they would have been stranded in
## the empty middle of the map, hundreds of metres from anything. The factor is
## deliberately below the ring's x2.0 so sites keep their own water: named ring
## 600, minor islands 420, sites ~320-460.

const SITES: Dictionary = {
	&"needle_stack": {
		"display_name": "Needle Stack",
		"kind": &"cliff",
		"cue": &"site_needle_stack",
		"position": Vector3(288.0, 0.0, -152.0),
		"discovery_radius": 38.0,
		"reward_gold": 18,
		"hook": &"none",
	},
	&"glass_sandbar": {
		"display_name": "Glass Sandbar",
		"kind": &"sandbar",
		"cue": &"site_glass_sandbar",
		"position": Vector3(152.0, 0.0, 224.0),
		"discovery_radius": 32.0,
		"reward_gold": 22,
		"hook": &"buried_cache",
	},
	&"broken_keel_yard": {
		"display_name": "Broken Keel Yard",
		"kind": &"wreck_field",
		"cue": &"site_broken_keel_yard",
		"position": Vector3(-192.0, 0.0, 264.0),
		"discovery_radius": 42.0,
		"reward_gold": 28,
		"hook": &"wreck_dive",
	},
	&"widow_cave": {
		"display_name": "Widow's Cave",
		"kind": &"cave",
		"cue": &"site_widow_cave",
		"position": Vector3(-336.0, 0.0, 64.0),
		"discovery_radius": 36.0,
		"reward_gold": 24,
		"hook": &"none",
	},
	&"smolder_cone": {
		"display_name": "Smolder Cone",
		"kind": &"volcano",
		"cue": &"site_smolder_cone",
		"position": Vector3(-256.0, 0.0, -272.0),
		"discovery_radius": 48.0,
		"reward_gold": 20,
		"hook": &"none",
	},
	&"hermit_cay": {
		"display_name": "Hermit Cay",
		"kind": &"sandbar",
		"cue": &"site_hermit_cay",
		"position": Vector3(64.0, 0.0, -336.0),
		"discovery_radius": 34.0,
		"reward_gold": 16,
		"hook": &"hermit",
	},
	&"bottle_reef": {
		"display_name": "Bottle Reef",
		"kind": &"rock",
		"cue": &"site_bottle_reef",
		"position": Vector3(352.0, 0.0, 88.0),
		"discovery_radius": 36.0,
		"reward_gold": 26,
		"hook": &"bottle_message",
	},
	&"cannon_teeth": {
		"display_name": "Cannon Teeth",
		"kind": &"rock",
		"cue": &"site_cannon_teeth",
		"position": Vector3(16.0, 0.0, 400.0),
		"discovery_radius": 34.0,
		"reward_gold": 15,
		"hook": &"none",
	},
	&"leeward_grave": {
		"display_name": "Leeward Grave",
		"kind": &"wreck_field",
		"cue": &"site_leeward_grave",
		"position": Vector3(248.0, 0.0, 336.0),
		"discovery_radius": 40.0,
		"reward_gold": 30,
		"hook": &"wreck_dive",
	},
	&"salt_mirror": {
		"display_name": "Salt Mirror",
		"kind": &"sandbar",
		"cue": &"site_salt_mirror",
		"position": Vector3(-88.0, 0.0, -392.0),
		"discovery_radius": 30.0,
		"reward_gold": 14,
		"hook": &"buried_cache",
	},
	&"whisper_arch": {
		"display_name": "Whisper Arch",
		"kind": &"cliff",
		"cue": &"site_whisper_arch",
		"position": Vector3(-384.0, 0.0, -128.0),
		"discovery_radius": 38.0,
		"reward_gold": 19,
		"hook": &"none",
	},
	&"ash_vent": {
		"display_name": "Ash Vent",
		"kind": &"volcano",
		"cue": &"site_ash_vent",
		"position": Vector3(416.0, 0.0, -224.0),
		"discovery_radius": 46.0,
		"reward_gold": 21,
		"hook": &"none",
	},
	&"driftwood_church": {
		"display_name": "Driftwood Church",
		"kind": &"wreck_field",
		"cue": &"site_driftwood_church",
		"position": Vector3(-144.0, 0.0, 408.0),
		"discovery_radius": 35.0,
		"reward_gold": 25,
		"hook": &"buried_cache",
	},
	&"fog_ladder": {
		"display_name": "Fog Ladder",
		"kind": &"cave",
		"cue": &"site_fog_ladder",
		"position": Vector3(208.0, 0.0, -416.0),
		"discovery_radius": 40.0,
		"reward_gold": 17,
		"hook": &"none",
	},
}


static func get_site_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for site_id in SITES.keys():
		result.append(StringName(site_id))
	return result


static func get_site(site_id: StringName) -> Dictionary:
	var site := (SITES.get(site_id, {}) as Dictionary).duplicate(true)
	if not site.is_empty():
		site.flavor = VoyageDialogue.line(site.cue).text
	return site


static func get_all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for site_id in get_site_ids():
		var entry := get_site(site_id)
		entry["id"] = site_id
		result.append(entry)
	return result


static func site_count() -> int:
	return SITES.size()
