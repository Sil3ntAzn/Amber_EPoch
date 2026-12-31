extends RefCounted

# One signature per family, retained across starter evolution stages.
const KITS := {
	"fossil_tricore_sovereign": {"ability":"bone_memory","move":"fault_line","title":"Fault Line","type":"Dragon","physical":true,"power":95,"level":55,"opts":{"target_stat_changes":{"def":-1},"stat_change_chance":0.3,"description":"A buried jaw closes. May lower Defense.","vfx_style":"slash"}},
	"tri_epoch_sovereign": {"ability":"nestmates","move":"first_footprints","title":"First Footprints","type":"Grass","physical":true,"power":85,"level":50,"opts":{"drain_percent":0.3,"is_contact":true,"description":"New shoots spring up in the tracks. Drains 30% of damage.","vfx_style":"slash"}},
	"zapmolcuno": {"ability":"crosswind","move":"thunderhead","title":"Thunderhead","type":"Flying","physical":false,"power":80,"level":50,"opts":{"target_stat_changes":{"spd":-1},"stat_change_chance":0.5,"description":"A downdraft has a 50% chance to lower Speed.","vfx_style":"burst"}},
	"enraicune": {"ability":"fire_brigade","move":"boiling_rain","title":"Boiling Rain","type":"Water","physical":false,"power":90,"level":52,"opts":{"clears_hazards":true,"description":"Steam scours the ground and clears hazards.","vfx_style":"burst"}},
	"regiregi": {"ability":"keystone","move":"lintel_drop","title":"Lintel Drop","type":"Rock","physical":true,"power":90,"level":54,"opts":{"self_stat_changes":{"def":1},"stat_change_chance":0.3,"description":"A falling arch may raise Defense.","vfx_style":"slash"}},
	"mewlebichi": {"ability":"second_spring","move":"orchard_wish","title":"Orchard Wish","type":"Grass","physical":false,"power":80,"level":55,"opts":{"drain_percent":0.4,"description":"Harvest tomorrow's fruit. Drains 40% of damage.","vfx_style":"burst"}},
	"mewdeosect": {"ability":"test_flight","move":"signal_jam","title":"Signal Jam","type":"Psychic","physical":false,"power":85,"level":56,"opts":{"target_stat_changes":{"sp_atk":-1},"stat_change_chance":0.5,"description":"Scrambles commands. May lower Special Attack.","vfx_style":"burst"}},
	"kyodonquaza": {"ability":"breakwater","move":"undertow","title":"Undertow","type":"Water","physical":true,"power":95,"level":58,"opts":{"self_stat_changes":{"spd":-1},"is_contact":true,"description":"Pulls against the tide. Lowers your Speed.","vfx_style":"slash"}},
	"paldiatina": {"ability":"lost_minute","move":"borrowed_hour","title":"Borrowed Hour","type":"Dragon","physical":false,"power":85,"level":58,"opts":{"target_stat_changes":{"spd":-1},"description":"Takes a moment from the foe. Lowers Speed.","vfx_style":"burst"}},
	"zekyushiram": {"ability":"banked_heat","move":"winter_furnace","title":"Winter Furnace","type":"Ice","physical":false,"power":105,"level":60,"opts":{"self_stat_changes":{"sp_atk":-1},"description":"Melts the vault. Lowers your Special Attack.","vfx_style":"burst"}},
	"kanto_starters": {"ability":"seed_coat","move":"canopy_rush","title":"Canopy Rush","type":"Grass","physical":true,"power":80,"level":42,"opts":{"is_contact":true,"crit_stage_bonus":1,"description":"A charge under cover with a high critical-hit rate.","vfx_style":"slash"}},
	"johto_starters": {"ability":"warm_burrow","move":"kiln_sprint","title":"Kiln Sprint","type":"Fire","physical":true,"power":70,"level":42,"opts":{"is_contact":true,"priority":1,"description":"Leap from a warm burrow with priority.","vfx_style":"slash"}},
	"hoenn_starters": {"ability":"mud_flats","move":"mud_skipper","title":"Mud Skipper","type":"Ground","physical":true,"power":85,"level":42,"opts":{"target_stat_changes":{"spd":-1},"stat_change_chance":0.3,"description":"Kicks up mud that may lower Speed.","vfx_style":"slash"}},
	"sinnoh_starters": {"ability":"iron_bark","move":"iron_orchard","title":"Iron Orchard","type":"Steel","physical":true,"power":85,"level":42,"opts":{"self_stat_changes":{"def":1},"stat_change_chance":0.3,"description":"Iron fruit may raise Defense.","vfx_style":"slash"}},
	"kalos_starters": {"ability":"stage_fright","move":"curtain_call","title":"Curtain Call","type":"Dark","physical":false,"power":60,"level":42,"opts":{"clears_screens":true,"description":"Brings down opposing screens.","vfx_style":"burst"}},
	"eeveelution_trio": {"ability":"static_coat","move":"live_wire","title":"Live Wire","type":"Electric","physical":false,"power":80,"level":42,"opts":{"crit_stage_bonus":1,"description":"A spark skips along wet fur. High critical-hit rate.","vfx_style":"burst"}},
	"kanto_fossils_trio": {"ability":"shell_bed","move":"shell_quarry","title":"Shell Quarry","type":"Rock","physical":true,"power":90,"level":45,"opts":{"is_contact":true,"crit_stage_bonus":1,"description":"Piercing shells land critical hits more often.","vfx_style":"slash"}},
	"pseudo_titan_trio": {"ability":"heavy_steps","move":"mountain_march","title":"Mountain March","type":"Dragon","physical":true,"power":95,"level":50,"opts":{"is_contact":true,"recoil_percent":0.2,"description":"An avalanche charge with 20% recoil.","vfx_style":"slash"}},
	"tower_guardian_trio": {"ability":"bell_choir","move":"belfry_song","title":"Belfry Song","type":"Psychic","physical":false,"power":85,"level":50,"opts":{"target_stat_changes":{"sp_def":-1},"stat_change_chance":0.3,"description":"A ringing chord may lower Special Defense.","vfx_style":"burst"}},
}


static func family(trio_id: String) -> String:
	var boss := TriCoreRegistry.resolve_triple_fusion_id(trio_id)
	if not boss.is_empty():
		return boss
	for suffix in ["_base", "_mid", "_final"]:
		if trio_id.ends_with(suffix):
			return trio_id.trim_suffix(suffix)
	return trio_id


static func unlocked(trio_id: String) -> Dictionary:
	var key := family(trio_id)
	if TriCoreRegistry.TEN_TRIPLE_BOSS_SPECS.has(key) and not GameState.completed_quests.has("guardian_" + key):
		return {}
	return KITS.get(key, {})


static func for_member(mon: Dictionary) -> Dictionary:
	if not mon.get("is_triple_fused", false) or mon.get("is_unstable_chimera", false):
		return {}
	var trio := TriCoreRegistry.find_trio(mon.get("triple_species_ids", []))
	return unlocked(str(trio.get("trio_id", "")))


static func can_learn(mon: Dictionary, move: String) -> bool:
	for kit in KITS.values():
		if kit.move == move:
			return for_member(mon).get("move", "") == move and int(mon.get("level", 1)) >= kit.level
	return true


static func add_choices(trio_id: String, level: int, moves: Array, abilities: Array) -> void:
	var kit := unlocked(trio_id)
	if kit.is_empty():
		return
	if level >= kit.level and not moves.has(kit.move):
		moves.push_front(kit.move)
	if not abilities.has(kit.ability):
		abilities.push_front(kit.ability)
