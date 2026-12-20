class_name SecretBaseManager
extends RefCounted

## Secret Bases System (Hoenn RSE / ORAS — Kindle Isles Prehistoric Hideouts).
##
## - Unlock via Key Item KEY_AMBER_DRILL (StoryFlags.HAS_AMBER_DRILL).
## - Players can claim 1 personal Secret Base tucked inside a hollow giant cycad
##   or hidden cliff nook along Kindle Isles routes.
## - Simple 10x8 grid decoration editor for furniture, plushies, glowing amber lamps,
##   sparring mats, fossil display pedestals, working Camp Bed (free party heal on routes!),
##   and Trophy Room / Battle Tower / Warden Cup plaques.
## - Full state persisted cleanly in GameState.secret_base_data.

const GRID_W: int = 10
const GRID_H: int = 8

const SECRET_BASE_SITES: Dictionary = {
	"cycad_hollow_r1": {
		"display_name": "Cycad Trail Giant Trunk",
		"zone_id": "route_1",
		"biome_style": "cycad_hollow",
		"floor_color": Color("#4A3B2B"),
		"wall_color": Color("#2E241C"),
	},
	"amber_spine_alcove": {
		"display_name": "Amber Spine Cliff Alcove",
		"zone_id": "amber_spine_pass",
		"biome_style": "amber_cavern",
		"floor_color": Color("#3D363A"),
		"wall_color": Color("#272128"),
	},
	"fernhollow_canopy_nook": {
		"display_name": "Fernhollow Canopy Hollow",
		"zone_id": "fernhollow",
		"biome_style": "fern_den",
		"floor_color": Color("#394632"),
		"wall_color": Color("#222C1F"),
	},
	"caldera_basalt_cave": {
		"display_name": "Caldera Basalt Sanctuary",
		"zone_id": "caldera_flats",
		"biome_style": "volcanic_nook",
		"floor_color": Color("#3C2E2C"),
		"wall_color": Color("#241B1A"),
	},
	"worldhearth_cliff_sanctuary": {
		"display_name": "Worldhearth Ridge Overlook",
		"zone_id": "worldhearth_ridge",
		"biome_style": "ancient_stone",
		"floor_color": Color("#383E4A"),
		"wall_color": Color("#21252F"),
	},
}

const DECORATION_CATALOG: Dictionary = {
	"camp_bed": {
		"display_name": "Camp Bed",
		"category": "utility",
		"color": Color("#C84C3E"),
		"accent": Color("#F4EFE6"),
		"size": Vector2i(2, 1),
		"is_heal_bed": true,
		"price": 0,
		"description": "A cozy travel cot. Rest here anytime to fully heal your party on long routes!",
	},
	"amber_lamp": {
		"display_name": "Glowing Amber Lamp",
		"category": "lighting",
		"color": Color("#F4AE38"),
		"accent": Color("#FFF0A6"),
		"size": Vector2i(1, 1),
		"price": 450,
		"description": "Casts warm Triassic sunlight across your hideout.",
	},
	"kindlony_plush": {
		"display_name": "Kindlony Plush",
		"category": "plushie",
		"color": Color("#E05A34"),
		"accent": Color("#FFD060"),
		"size": Vector2i(1, 1),
		"price": 600,
		"description": "A soft hand-stitched plush of Kindlony.",
	},
	"finnyx_plush": {
		"display_name": "Finnyx Plush",
		"category": "plushie",
		"color": Color("#3A8AD6"),
		"accent": Color("#8CF0FF"),
		"size": Vector2i(1, 1),
		"price": 600,
		"description": "A soft hand-stitched plush of Finnyx.",
	},
	"cycylo_plush": {
		"display_name": "Cycylo Plush",
		"category": "plushie",
		"color": Color("#48A84E"),
		"accent": Color("#D2F478"),
		"size": Vector2i(1, 1),
		"price": 600,
		"description": "A soft hand-stitched plush of Cycylo.",
	},
	"sparring_mat": {
		"display_name": "Dojo Sparring Mat",
		"category": "furniture",
		"color": Color("#9A7848"),
		"accent": Color("#E0BE7C"),
		"size": Vector2i(2, 2),
		"price": 800,
		"description": "Woven reed training mat inspired by the Basalt Dojo.",
	},
	"fossil_pedestal": {
		"display_name": "Fossil Display Pedestal",
		"category": "display",
		"color": Color("#6C7484"),
		"accent": Color("#F0B848"),
		"size": Vector2i(1, 1),
		"price": 750,
		"description": "Showcases excavated Kindle Isles fossils under an amber dome.",
	},
	"trophy_plaque": {
		"display_name": "Trophy Room Plaque",
		"category": "trophy",
		"color": Color("#D8A642"),
		"accent": Color("#FFF2B8"),
		"size": Vector2i(1, 1),
		"price": 0,
		"description": "Commemorative crest synced from your Kindle Isles Trophy Room.",
	},
	"battle_tower_plaque": {
		"display_name": "Battle Tower Plaque",
		"category": "trophy",
		"color": Color("#58B2E8"),
		"accent": Color("#FFF0A2"),
		"size": Vector2i(1, 1),
		"price": 0,
		"description": "Awarded for reaching a 7+ win streak at the Rimwatch Battle Tower.",
	},
	"warden_cup_trophy": {
		"display_name": "Warden Cup Trophy",
		"category": "trophy",
		"color": Color("#F2B834"),
		"accent": Color("#FFF8CE"),
		"size": Vector2i(1, 1),
		"price": 0,
		"description": "Champion trophy awarded for winning the 8-Trainer Warden Tournament!",
	},
	"apex_legend_statue": {
		"display_name": "Apex Legend Statue",
		"category": "trophy",
		"color": Color("#FFD658"),
		"accent": Color("#FFFBE0"),
		"size": Vector2i(2, 2),
		"price": 0,
		"description": "Golden commemorative statue earned by defeating the silent First Accord Champion atop Worldhearth Ridge!",
	},
}


static func make_default_data() -> Dictionary:
	return {
		"claimed_site_id": "",
		"base_name": "Secret Hideout",
		"owned_decorations": {
			"camp_bed": 1,
			"amber_lamp": 2,
			"kindlony_plush": 1,
			"fossil_pedestal": 1,
		},
		"placed_items": [],
	}


static func _ensure_data() -> Dictionary:
	if not (GameState.secret_base_data is Dictionary) or GameState.secret_base_data.is_empty():
		GameState.secret_base_data = make_default_data()
	if not GameState.secret_base_data.has("owned_decorations"):
		GameState.secret_base_data["owned_decorations"] = { "camp_bed": 1, "amber_lamp": 2, "kindlony_plush": 1, "fossil_pedestal": 1 }
	if not GameState.secret_base_data.has("placed_items"):
		GameState.secret_base_data["placed_items"] = []
	return GameState.secret_base_data


static func has_amber_drill() -> bool:
	return bool(GameState.get_flag(StoryFlags.HAS_AMBER_DRILL, false)) or int(GameState.bag.get(StoryFlags.KEY_AMBER_DRILL, 0)) > 0


static func grant_amber_drill(auto_save: bool = false) -> void:
	GameState.set_flag(StoryFlags.HAS_AMBER_DRILL, true, false)
	GameState.bag[StoryFlags.KEY_AMBER_DRILL] = maxi(1, int(GameState.bag.get(StoryFlags.KEY_AMBER_DRILL, 0)))
	_ensure_data()
	if auto_save:
		GameState.save_game()


static func unlock_decoration(item_id: String, qty: int = 1, auto_save: bool = false) -> bool:
	var key := item_id.strip_edges().to_lower()
	if not DECORATION_CATALOG.has(key):
		return false
	var data := _ensure_data()
	var owned: Dictionary = data["owned_decorations"] as Dictionary
	owned[key] = int(owned.get(key, 0)) + maxi(1, qty)
	data["owned_decorations"] = owned
	if auto_save:
		GameState.save_game()
	return true


static func sync_trophy_plaques(auto_save: bool = false) -> Array[String]:
	var unlocked: Array[String] = []
	var data := _ensure_data()
	var owned: Dictionary = data["owned_decorations"] as Dictionary
	if GameState.tower_best_streak >= 7 and int(owned.get("battle_tower_plaque", 0)) <= 0:
		owned["battle_tower_plaque"] = 1
		unlocked.append("battle_tower_plaque")
	if GameState.warden_cups_won >= 1 and int(owned.get("warden_cup_trophy", 0)) <= 0:
		owned["warden_cup_trophy"] = 1
		unlocked.append("warden_cup_trophy")
	if GameState.cleared_apex_trials.size() >= 1 and int(owned.get("trophy_plaque", 0)) <= 0:
		owned["trophy_plaque"] = 1
		unlocked.append("trophy_plaque")
	data["owned_decorations"] = owned
	if auto_save and not unlocked.is_empty():
		GameState.save_game()
	return unlocked


static func claim_secret_base(site_id: String, auto_save: bool = false) -> Dictionary:
	if not has_amber_drill():
		return { "ok": false, "reason": "missing_amber_drill" }
	var key := site_id.strip_edges().to_lower()
	if not SECRET_BASE_SITES.has(key):
		return { "ok": false, "reason": "unknown_site" }

	var data := _ensure_data()
	data["claimed_site_id"] = key
	var site_meta: Dictionary = SECRET_BASE_SITES[key] as Dictionary
	data["base_name"] = str(site_meta.get("display_name", "Secret Hideout"))

	# Ensure the player's new hideout starts with a working Camp Bed placed cleanly
	var placed: Array = data["placed_items"] as Array
	if placed.is_empty():
		placed.append({ "item_id": "camp_bed", "x": 1, "y": 1 })
		placed.append({ "item_id": "amber_lamp", "x": 4, "y": 1 })
		data["placed_items"] = placed

	sync_trophy_plaques(false)
	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"site_id": key,
		"base_name": str(data["base_name"]),
		"placed_count": placed.size(),
	}


static func get_claimed_site_id() -> String:
	var data := _ensure_data()
	return str(data.get("claimed_site_id", ""))


static func get_placed_count(item_id: String) -> int:
	var key := item_id.strip_edges().to_lower()
	var data := _ensure_data()
	var cnt: int = 0
	for raw_p in (data.get("placed_items", []) as Array):
		if raw_p is Dictionary and str((raw_p as Dictionary).get("item_id", "")) == key:
			cnt += 1
	return cnt


static func get_available_count(item_id: String) -> int:
	var key := item_id.strip_edges().to_lower()
	var data := _ensure_data()
	var owned: Dictionary = data.get("owned_decorations", {}) as Dictionary
	return maxi(0, int(owned.get(key, 0)) - get_placed_count(key))


static func place_decoration(item_id: String, grid_pos: Vector2i, auto_save: bool = false) -> Dictionary:
	var key := item_id.strip_edges().to_lower()
	if get_claimed_site_id().is_empty():
		return { "ok": false, "reason": "no_claimed_base" }
	if not DECORATION_CATALOG.has(key):
		return { "ok": false, "reason": "unknown_item" }
	if get_available_count(key) <= 0:
		return { "ok": false, "reason": "none_available" }

	var spec: Dictionary = DECORATION_CATALOG[key] as Dictionary
	var sz: Vector2i = spec.get("size", Vector2i.ONE) as Vector2i
	if grid_pos.x < 0 or grid_pos.y < 0 or grid_pos.x + sz.x > GRID_W or grid_pos.y + sz.y > GRID_H:
		return { "ok": false, "reason": "out_of_bounds" }

	var data := _ensure_data()
	var placed: Array = data.get("placed_items", []) as Array
	var new_rect := Rect2i(grid_pos, sz)
	for raw_p in placed:
		if not (raw_p is Dictionary):
			continue
		var p: Dictionary = raw_p as Dictionary
		var other_id := str(p.get("item_id", ""))
		var other_sz: Vector2i = (DECORATION_CATALOG.get(other_id, {}) as Dictionary).get("size", Vector2i.ONE) as Vector2i
		var other_rect := Rect2i(Vector2i(int(p.get("x", 0)), int(p.get("y", 0))), other_sz)
		if new_rect.intersects(other_rect):
			return { "ok": false, "reason": "tile_occupied" }

	placed.append({ "item_id": key, "x": grid_pos.x, "y": grid_pos.y })
	data["placed_items"] = placed
	if auto_save:
		GameState.save_game()
	return { "ok": true, "item_id": key, "pos": grid_pos, "placed_count": placed.size() }


static func remove_decoration(grid_pos: Vector2i, auto_save: bool = false) -> Dictionary:
	var data := _ensure_data()
	var placed: Array = data.get("placed_items", []) as Array
	for i in range(placed.size() - 1, -1, -1):
		if not (placed[i] is Dictionary):
			continue
		var p: Dictionary = placed[i] as Dictionary
		var other_id := str(p.get("item_id", ""))
		var other_sz: Vector2i = (DECORATION_CATALOG.get(other_id, {}) as Dictionary).get("size", Vector2i.ONE) as Vector2i
		var rect := Rect2i(Vector2i(int(p.get("x", 0)), int(p.get("y", 0))), other_sz)
		if rect.has_point(grid_pos):
			placed.remove_at(i)
			data["placed_items"] = placed
			if auto_save:
				GameState.save_game()
			return { "ok": true, "removed_item_id": other_id, "placed_count": placed.size() }
	return { "ok": false, "reason": "nothing_at_tile" }


static func has_working_camp_bed() -> bool:
	if get_claimed_site_id().is_empty():
		return false
	return get_placed_count("camp_bed") > 0


static func use_camp_bed(auto_save: bool = false) -> Dictionary:
	if not has_working_camp_bed():
		return { "ok": false, "reason": "no_camp_bed_placed" }
	GameState.heal_full_party(auto_save)
	if AudioManager != null:
		AudioManager.play_jingle("heal")
	return {
		"ok": true,
		"healed": true,
		"message": "Rested in your Secret Base Camp Bed! Your party is completely restored!",
	}
