class_name OrbArtisan
extends RefCounted

## Canonical Apricorn Ball-Crafting System (Johto Kurt — Kindle Isles Ball-Crafting Workshop).
##
## STRICT DISTRIBUTION RULE:
##   The Ball-Crafting Shop exclusively crafts the 7 canonical Apricorn Balls:
##     1. Fast Ball   <- White Apricorn  (4x on high-Speed targets, Base SPE >= 90)
##     2. Level Ball  <- Red Apricorn    (scales up to 8x when outleveling target)
##     3. Lure Ball   <- Blue Apricorn   (4x on aquatic / fishing encounters)
##     4. Heavy Ball  <- Black Apricorn  (scales up to 4x with target weight)
##     5. Love Ball   <- Pink Apricorn   (8x on same-species opposite-gender targets)
##     6. Friend Ball <- Green Apricorn  (sets starting Loyalty/Friendship to 200)
##     7. Moon Ball   <- Yellow Apricorn (4x on Moon-line / Eclipse species)
##
## Non-Apricorn balls (Core/Situational Mart balls & Master/Dream/Beast special rewards)
## are strictly excluded from the Ball-Crafting Shop.

const APRICORN_BALL_ORDER: Array[String] = [
	"fast_ball",
	"level_ball",
	"lure_ball",
	"heavy_ball",
	"love_ball",
	"friend_ball",
	"moon_ball",
]

const APRICORN_TYPES: Dictionary = {
	"white_apricorn": {
		"display_name": "White Apricorn",
		"color": Color("#F2F0E8"),
		"accent": Color("#EA5826"),
		"ball_id": "fast_ball",
		"description": "Crisp pale Apricorn prized for kinetic Fast Balls.",
	},
	"red_apricorn": {
		"display_name": "Red Apricorn",
		"color": Color("#DC342C"),
		"accent": Color("#F0C028"),
		"ball_id": "level_ball",
		"description": "Fiery scarlet Apricorn hammered into Level Balls.",
	},
	"blue_apricorn": {
		"display_name": "Blue Apricorn",
		"color": Color("#2886D8"),
		"accent": Color("#62D8FF"),
		"ball_id": "lure_ball",
		"description": "Cool tide-tinted Apricorn shaped into Lure Balls.",
	},
	"black_apricorn": {
		"display_name": "Black Apricorn",
		"color": Color("#2A2E3A"),
		"accent": Color("#7A98D8"),
		"ball_id": "heavy_ball",
		"description": "Dense volcanic-shell Apricorn forged into Heavy Balls.",
	},
	"pink_apricorn": {
		"display_name": "Pink Apricorn",
		"color": Color("#F282B4"),
		"accent": Color("#FFF2F8"),
		"ball_id": "love_ball",
		"description": "Sweet rose-blossom Apricorn sculpted into Love Balls.",
	},
	"green_apricorn": {
		"display_name": "Green Apricorn",
		"color": Color("#48A444"),
		"accent": Color("#94F26E"),
		"ball_id": "friend_ball",
		"description": "Fragrant canopy Apricorn woven into Friend Balls.",
	},
	"yellow_apricorn": {
		"display_name": "Yellow Apricorn",
		"color": Color("#F4D032"),
		"accent": Color("#2A3A64"),
		"ball_id": "moon_ball",
		"description": "Luminous crescent-gold Apricorn inlaid into Moon Balls.",
	},
}

## Legacy alias dictionary kept for backward compatibility with older scripts
const RESIN_TYPES: Dictionary = APRICORN_TYPES

const APRICORN_TREES: Dictionary = {
	"apricorn_tree_r1_white": {
		"zone_id": "route_1",
		"apricorn_id": "white_apricorn",
		"resin_id": "white_apricorn",
		"yield_min": 1,
		"yield_max": 2,
		"label": "Cycad Trail White Apricorn Tree",
	},
	"apricorn_tree_ochre_red": {
		"zone_id": "ochrebasin",
		"apricorn_id": "red_apricorn",
		"resin_id": "red_apricorn",
		"yield_min": 1,
		"yield_max": 2,
		"label": "Ochre Town Red Apricorn Tree",
	},
	"apricorn_tree_bogstilt_blue": {
		"zone_id": "bogstilt",
		"apricorn_id": "blue_apricorn",
		"resin_id": "blue_apricorn",
		"yield_min": 1,
		"yield_max": 2,
		"label": "Bogstilt Blue Apricorn Tree",
	},
	"apricorn_tree_caldera_black": {
		"zone_id": "caldera_flats",
		"apricorn_id": "black_apricorn",
		"resin_id": "black_apricorn",
		"yield_min": 1,
		"yield_max": 2,
		"label": "Caldera Flats Black Apricorn Tree",
	},
	"apricorn_tree_fernhollow_pink": {
		"zone_id": "fernhollow",
		"apricorn_id": "pink_apricorn",
		"resin_id": "pink_apricorn",
		"yield_min": 1,
		"yield_max": 2,
		"label": "Fernhollow Pink Apricorn Tree",
	},
	"apricorn_tree_canopy_green": {
		"zone_id": "fernwood_canopy",
		"apricorn_id": "green_apricorn",
		"resin_id": "green_apricorn",
		"yield_min": 1,
		"yield_max": 2,
		"label": "Fernwood Canopy Green Apricorn Tree",
	},
	"apricorn_tree_spine_yellow": {
		"zone_id": "amber_spine_pass",
		"apricorn_id": "yellow_apricorn",
		"resin_id": "yellow_apricorn",
		"yield_min": 1,
		"yield_max": 2,
		"label": "Amber Spine Yellow Apricorn Tree",
	},
}

const LEGACY_TREE_ALIASES: Dictionary = {
	"resin_tree_r1_north": "apricorn_tree_r1_white",
	"resin_tree_fernhollow_east": "apricorn_tree_canopy_green",
	"resin_tree_bogstilt_dock": "apricorn_tree_bogstilt_blue",
	"resin_tree_amber_spine": "apricorn_tree_spine_yellow",
	"resin_tree_caldera_rim": "apricorn_tree_caldera_black",
}

const RESIN_TREES: Dictionary = APRICORN_TREES

## STRICTLY THE 7 CANONICAL APRICORN BALL RECIPES (Zero non-Apricorn balls!)
const CUSTOM_ORB_RECIPES: Dictionary = {
	"fast_ball": {
		"display_name": "Fast Ball",
		"apricorn_id": "white_apricorn",
		"resin_id": "white_apricorn",
		"apricorn_label": "White Apricorn",
		"resin_cost": 1,
		"fee_gold": 150,
		"workshop_hub": "fernhollow",
		"description": "Crafted from a White Apricorn. 4x catch rate on high-Speed targets (Base SPE >= 90).",
	},
	"level_ball": {
		"display_name": "Level Ball",
		"apricorn_id": "red_apricorn",
		"resin_id": "red_apricorn",
		"apricorn_label": "Red Apricorn",
		"resin_cost": 1,
		"fee_gold": 150,
		"workshop_hub": "fernhollow",
		"description": "Crafted from a Red Apricorn. Scales up to 8x when your active fighter outlevels the target.",
	},
	"lure_ball": {
		"display_name": "Lure Ball",
		"apricorn_id": "blue_apricorn",
		"resin_id": "blue_apricorn",
		"apricorn_label": "Blue Apricorn",
		"resin_cost": 1,
		"fee_gold": 150,
		"workshop_hub": "bogstilt",
		"description": "Crafted from a Blue Apricorn. 4x catch rate on aquatic and fishing encounters.",
	},
	"heavy_ball": {
		"display_name": "Heavy Ball",
		"apricorn_id": "black_apricorn",
		"resin_id": "black_apricorn",
		"apricorn_label": "Black Apricorn",
		"resin_cost": 1,
		"fee_gold": 150,
		"workshop_hub": "bogstilt",
		"description": "Crafted from a Black Apricorn. Scales up to 4x on heavy titan & sauropod species.",
	},
	"love_ball": {
		"display_name": "Love Ball",
		"apricorn_id": "pink_apricorn",
		"resin_id": "pink_apricorn",
		"apricorn_label": "Pink Apricorn",
		"resin_cost": 1,
		"fee_gold": 150,
		"workshop_hub": "fernhollow",
		"description": "Crafted from a Pink Apricorn. 8x catch rate on same-species opposite-gender targets.",
	},
	"friend_ball": {
		"display_name": "Friend Ball",
		"apricorn_id": "green_apricorn",
		"resin_id": "green_apricorn",
		"apricorn_label": "Green Apricorn",
		"resin_cost": 1,
		"fee_gold": 150,
		"workshop_hub": "fernhollow",
		"description": "Crafted from a Green Apricorn. Immediately sets starting Loyalty/Friendship to 200.",
	},
	"moon_ball": {
		"display_name": "Moon Ball",
		"apricorn_id": "yellow_apricorn",
		"resin_id": "yellow_apricorn",
		"apricorn_label": "Yellow Apricorn",
		"resin_cost": 1,
		"fee_gold": 150,
		"workshop_hub": "bogstilt",
		"description": "Crafted from a Yellow Apricorn. 4x catch rate on Moon-line, nocturnal & Eclipse species.",
	},
}

const HEAVY_SPECIES_IDS: PackedStringArray = [
	"pyrodon", "ignisaur", "ignisaur_prime", "titanosaurus", "brontocrag",
	"ashenmaw", "gildodon", "resinmaw", "monsoodon", "tectonadon",
	"tyrantrum", "tyranitar", "aggron", "bastiodon", "aurorus", "snorlax",
	"metagross", "steelix", "rhyperior", "golem", "wailord", "heatran",
	"regigigas", "avalugg", "melmetal", "copperajah", "celesteela", "cosmoem",
	"groudon", "kyogre", "lugia", "rayquaza", "dialga", "palkia", "giratina",
	"kyurem", "zekrom", "reshiram",
]

const DARK_OR_CAVE_ZONE_KEYWORDS: PackedStringArray = [
	"cave", "cavern", "pass", "ridge", "spine", "caldera", "tunnel", "vault", "crypt", "ruin", "worldhearth",
]


static func get_all_recipes() -> Dictionary:
	return CUSTOM_ORB_RECIPES.duplicate(true)


static func get_ordered_apricorn_recipes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bid in APRICORN_BALL_ORDER:
		var r: Dictionary = (CUSTOM_ORB_RECIPES[bid] as Dictionary).duplicate(true)
		r["ball_id"] = bid
		out.append(r)
	return out


static func resolve_craftable_ball_id(raw_id: String) -> String:
	var cid := PokeBallDatabase.normalize_ball_id(raw_id)
	return cid if CUSTOM_ORB_RECIPES.has(cid) else ""


static func _resolve_tree_id(raw_tree_id: String) -> String:
	var key := raw_tree_id.strip_edges().to_lower()
	if APRICORN_TREES.has(key):
		return key
	if LEGACY_TREE_ALIASES.has(key):
		return str(LEGACY_TREE_ALIASES[key])
	return ""


static func is_resin_tree_ready(tree_id: String) -> bool:
	var resolved := _resolve_tree_id(tree_id)
	if resolved.is_empty():
		return false
	return not bool(GameState.resin_trees_harvested_day.get(resolved, false))


static func harvest_resin_tree(tree_id: String, fixed_qty: int = -1, auto_save: bool = false) -> Dictionary:
	var resolved := _resolve_tree_id(tree_id)
	if resolved.is_empty():
		return { "ok": false, "reason": "unknown_tree" }
	if not is_resin_tree_ready(resolved):
		return { "ok": false, "reason": "already_harvested_today", "tree_id": resolved }

	var spec: Dictionary = APRICORN_TREES[resolved] as Dictionary
	var apricorn_id: String = str(spec.get("apricorn_id", "black_apricorn"))
	var qty: int = fixed_qty if fixed_qty > 0 else randi_range(int(spec.get("yield_min", 1)), int(spec.get("yield_max", 2)))
	GameState.bag[apricorn_id] = int(GameState.bag.get(apricorn_id, 0)) + qty
	GameState.resin_trees_harvested_day[resolved] = true
	if auto_save:
		GameState.save_game()
	var disp_name := str((APRICORN_TYPES.get(apricorn_id, {}) as Dictionary).get("display_name", apricorn_id))
	return {
		"ok": true,
		"tree_id": resolved,
		"apricorn_id": apricorn_id,
		"resin_id": apricorn_id,
		"qty": qty,
		"bag_total": int(GameState.bag.get(apricorn_id, 0)),
		"message": "Harvested %dx %s!" % [qty, disp_name],
	}


static func reset_daily_resin_trees(auto_save: bool = false) -> void:
	GameState.resin_trees_harvested_day.clear()
	if auto_save:
		GameState.save_game()


static func can_craft_orb(orb_id: String, qty: int = 1) -> Dictionary:
	var ball_key := resolve_craftable_ball_id(orb_id)
	var count := maxi(1, qty)
	if ball_key.is_empty():
		return { "ok": false, "reason": "apricorn_only" }
	var recipe: Dictionary = CUSTOM_ORB_RECIPES[ball_key] as Dictionary
	var apricorn_id: String = str(recipe.get("apricorn_id", ""))
	var need_apricorn: int = int(recipe.get("resin_cost", 1)) * count
	var need_gold: int = int(recipe.get("fee_gold", 150)) * count
	var have_apricorn: int = int(GameState.bag.get(apricorn_id, 0))
	if have_apricorn < need_apricorn:
		return {
			"ok": false,
			"reason": "insufficient_apricorn",
			"apricorn_id": apricorn_id,
			"resin_id": apricorn_id,
			"have": have_apricorn,
			"need": need_apricorn,
		}
	if GameState.wallet < need_gold:
		return {
			"ok": false,
			"reason": "insufficient_gold",
			"have": GameState.wallet,
			"need": need_gold,
		}
	return {
		"ok": true,
		"orb_id": ball_key,
		"ball_id": ball_key,
		"apricorn_id": apricorn_id,
		"resin_id": apricorn_id,
		"resin_cost": need_apricorn,
		"gold_cost": need_gold,
	}


static func craft_custom_orb(orb_id: String, qty: int = 1, auto_save: bool = false) -> Dictionary:
	var check := can_craft_orb(orb_id, qty)
	if not bool(check.get("ok", false)):
		return check
	var key: String = str(check["ball_id"])
	var count: int = maxi(1, qty)
	var apricorn_id: String = str(check["apricorn_id"])
	var need_apricorn: int = int(check["resin_cost"])
	var gold_cost: int = int(check["gold_cost"])

	GameState.bag[apricorn_id] = maxi(0, int(GameState.bag.get(apricorn_id, 0)) - need_apricorn)
	if int(GameState.bag[apricorn_id]) <= 0:
		GameState.bag.erase(apricorn_id)
	GameState.wallet = maxi(0, GameState.wallet - gold_cost)
	GameState.wallet_changed.emit(GameState.wallet)
	GameState.bag[key] = int(GameState.bag.get(key, 0)) + count
	if auto_save:
		GameState.save_game()

	var recipe: Dictionary = CUSTOM_ORB_RECIPES[key] as Dictionary
	return {
		"ok": true,
		"orb_id": key,
		"ball_id": key,
		"display_name": str(recipe.get("display_name", PokeBallDatabase.get_display_name(key))),
		"qty_crafted": count,
		"bag_total": int(GameState.bag.get(key, 0)),
		"gold_spent": gold_cost,
		"wallet_left": GameState.wallet,
	}


static func get_custom_orb_catch_multiplier(
	orb_id: String,
	target_species_id: String,
	target_level: int = 10,
	battle_context: Dictionary = {},
	is_first_throw: bool = false
) -> float:
	## Delegates cleanly to PokeBallDatabase so all 23 canonical catch formulas remain in sync.
	return PokeBallDatabase.compute_ball_multiplier(
		orb_id,
		target_species_id,
		target_level,
		ArenaBattler.StatusCondition.NONE,
		battle_context,
		is_first_throw
	)
