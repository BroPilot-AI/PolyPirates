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
		"flavor": "A single basalt spire that pilots use when the chart fails.",
		"position": Vector3(288.0, 0.0, -152.0),
		"discovery_radius": 38.0,
		"reward_gold": 18,
		"hook": &"none",
	},
	&"glass_sandbar": {
		"display_name": "Glass Sandbar",
		"kind": &"sandbar",
		"flavor": "Shallow white sand that scrapes a deep keel if you boast too loud.",
		"position": Vector3(152.0, 0.0, 224.0),
		"discovery_radius": 32.0,
		"reward_gold": 22,
		"hook": &"buried_cache",
	},
	&"broken_keel_yard": {
		"display_name": "Broken Keel Yard",
		"kind": &"wreck_field",
		"flavor": "Ribs of three ships stand in the shallows like black teeth.",
		"position": Vector3(-192.0, 0.0, 264.0),
		"discovery_radius": 42.0,
		"reward_gold": 28,
		"hook": &"wreck_dive",
	},
	&"widow_cave": {
		"display_name": "Widow's Cave",
		"kind": &"cave",
		"flavor": "A dark mouth in the cliff where lanterns go in and fewer come out.",
		"position": Vector3(-336.0, 0.0, 64.0),
		"discovery_radius": 36.0,
		"reward_gold": 24,
		"hook": &"none",
	},
	&"smolder_cone": {
		"display_name": "Smolder Cone",
		"kind": &"volcano",
		"flavor": "A squat cone that smokes on humid nights — a landmark for smugglers.",
		"position": Vector3(-256.0, 0.0, -272.0),
		"discovery_radius": 48.0,
		"reward_gold": 20,
		"hook": &"none",
	},
	&"hermit_cay": {
		"display_name": "Hermit Cay",
		"kind": &"sandbar",
		"flavor": "One palm, one shack, one man who refuses every name you offer.",
		"position": Vector3(64.0, 0.0, -336.0),
		"discovery_radius": 34.0,
		"reward_gold": 16,
		"hook": &"hermit",
	},
	&"bottle_reef": {
		"display_name": "Bottle Reef",
		"kind": &"rock",
		"flavor": "Glass catches in the coral. Some bottles still hold paper.",
		"position": Vector3(352.0, 0.0, 88.0),
		"discovery_radius": 36.0,
		"reward_gold": 26,
		"hook": &"bottle_message",
	},
	&"cannon_teeth": {
		"display_name": "Cannon Teeth",
		"kind": &"rock",
		"flavor": "Jagged rocks painted white by guano and old shot.",
		"position": Vector3(16.0, 0.0, 400.0),
		"discovery_radius": 34.0,
		"reward_gold": 15,
		"hook": &"none",
	},
	&"leeward_grave": {
		"display_name": "Leeward Grave",
		"kind": &"wreck_field",
		"flavor": "A hull on its side, half-swallowed by sand and time.",
		"position": Vector3(248.0, 0.0, 336.0),
		"discovery_radius": 40.0,
		"reward_gold": 30,
		"hook": &"wreck_dive",
	},
	&"salt_mirror": {
		"display_name": "Salt Mirror",
		"kind": &"sandbar",
		"flavor": "A flat bar that turns the sea to glass at noon.",
		"position": Vector3(-88.0, 0.0, -392.0),
		"discovery_radius": 30.0,
		"reward_gold": 14,
		"hook": &"buried_cache",
	},
	&"whisper_arch": {
		"display_name": "Whisper Arch",
		"kind": &"cliff",
		"flavor": "A stone arch that howls when the wind sets right.",
		"position": Vector3(-384.0, 0.0, -128.0),
		"discovery_radius": 38.0,
		"reward_gold": 19,
		"hook": &"none",
	},
	&"ash_vent": {
		"display_name": "Ash Vent",
		"kind": &"volcano",
		"flavor": "Warm rock and a plume that spoils clean laundry at a league.",
		"position": Vector3(416.0, 0.0, -224.0),
		"discovery_radius": 46.0,
		"reward_gold": 21,
		"hook": &"none",
	},
	&"driftwood_church": {
		"display_name": "Driftwood Church",
		"kind": &"wreck_field",
		"flavor": "Masts lashed into a crude cross. Someone still leaves coins.",
		"position": Vector3(-144.0, 0.0, 408.0),
		"discovery_radius": 35.0,
		"reward_gold": 25,
		"hook": &"buried_cache",
	},
	&"fog_ladder": {
		"display_name": "Fog Ladder",
		"kind": &"cave",
		"flavor": "Terraces of rock that rise like steps out of morning mist.",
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
	return (SITES.get(site_id, {}) as Dictionary).duplicate(true)


static func get_all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for site_id in get_site_ids():
		var entry := get_site(site_id)
		entry["id"] = site_id
		result.append(entry)
	return result


static func site_count() -> int:
	return SITES.size()
