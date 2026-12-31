class_name EpochMedalManager
extends RefCounted

## BW2-Style Epoch Medals (Achievement Case) Registry, Evaluator & Toast Presenter
## (res://systems/epoch_medal_manager.gd).
## Defines 22 concrete Paleo-Tech milestones across Adventure, Battle & Challenge,
## and Fusion/Expeditions/Arcade categories, with non-blocking obsidian/gold toasts.

const CATEGORY_ADVENTURE: String = "adventure"
const CATEGORY_BATTLE: String = "battle"
const CATEGORY_FUSION_EXTRA: String = "fusion_extra"

const TIER_BRONZE: String = "bronze"
const TIER_SILVER: String = "silver"
const TIER_GOLD: String = "gold"
const TIER_PRISM: String = "prism"

const TIER_COLORS: Dictionary = {
	"bronze": Color(0.84, 0.54, 0.30),
	"silver": Color(0.76, 0.86, 0.96),
	"gold": Color("#FFB020"),
	"prism": Color("#00E5FF"),
}

const CATEGORY_LABELS: Dictionary = {
	"all": "ALL",
	"adventure": "ADVENTURE",
	"battle": "BATTLE",
	"fusion_extra": "FUSION & MORE",
}

const MEDAL_CATALOG: Array[Dictionary] = [
	# --- ADVENTURE (8) ---
	{
		"id": "first_awakening",
		"name": "First Awakening",
		"category": "adventure",
		"tier": "bronze",
		"description": "Obtain your starter and win your first battle against Rival Rory.",
		"hint": "Claim a starter at von Valencius's Lab and defeat Rival Rory.",
		"progress_key": "",
		"target": 1,
		"emblem": "spark",
	},
	{
		"id": "trial_breaker",
		"name": "Trial Breaker",
		"category": "adventure",
		"tier": "bronze",
		"description": "Clear Warden Trial 1 against Warden Monty.",
		"hint": "Challenge and defeat Warden Monty in the first Warden Trial.",
		"progress_key": "",
		"target": 1,
		"emblem": "shield",
	},
	{
		"id": "tri_era_sovereign",
		"name": "Tri-Era Sovereign",
		"category": "adventure",
		"tier": "gold",
		"description": "Clear all 8 Warden Trials across the Triassic, Jurassic, and Cretaceous eras.",
		"hint": "Earn all 8 Warden Trial Emblems across Acts 1-3.",
		"progress_key": "trials_cleared",
		"target": 8,
		"emblem": "crown",
	},
	{
		"id": "fossil_hunter",
		"name": "Fossil Hunter",
		"category": "adventure",
		"tier": "silver",
		"description": "Excavate and revive 5 ancient fossils at the Revival Matrix.",
		"hint": "Dig up fossils in overworld dig spots and revive 5 at the Lab.",
		"progress_key": "fossils_revived",
		"target": 5,
		"emblem": "helix",
	},
	{
		"id": "prime_sovereign",
		"name": "Epoch Champion",
		"category": "adventure",
		"tier": "gold",
		"description": "Conquer the Epoch Citadel and defeat Champion Rory.",
		"hint": "Clear all 4 Epoch Councilors and claim the title of Epoch Champion.",
		"progress_key": "",
		"target": 1,
		"emblem": "crown",
	},
	{
		"id": "archipelago_explorer",
		"name": "Archipelago Explorer",
		"category": "adventure",
		"tier": "silver",
		"description": "Sail across the storm conduit and arrive at Splice Port.",
		"hint": "Board the Conduit Ferry to the Post-Game Fusion Archipelago.",
		"progress_key": "",
		"target": 1,
		"emblem": "compass",
	},
	{
		"id": "grotto_seeker",
		"name": "Amber Hollow Seeker",
		"category": "adventure",
		"tier": "bronze",
		"description": "Discover 3 Hidden Grottos across the Mesozoic Basin.",
		"hint": "Search cracked fissures between volcanic pillars for Amber Hollows.",
		"progress_key": "grottos_discovered",
		"target": 3,
		"emblem": "gem",
	},
	{
		"id": "paleodex_archivist",
		"name": "Paleodex Archivist",
		"category": "adventure",
		"tier": "silver",
		"description": "Register 15 distinct species as Caught in your Paleodex.",
		"hint": "Catch, evolve, or revive 15 unique prehistoric or ported species.",
		"progress_key": "paleodex_caught",
		"target": 15,
		"emblem": "book",
	},

	# --- BATTLE & CHALLENGE (7) ---
	{
		"id": "primal_overclock",
		"name": "Primal Overclock",
		"category": "battle",
		"tier": "silver",
		"description": "Trigger Primal Awakening 10 times in real-time combat.",
		"hint": "Fill the Primal gauge in battle and activate Primal Awakening 10 times.",
		"progress_key": "primal_awakenings",
		"target": 10,
		"emblem": "bolt",
	},
	{
		"id": "perfect_pivot",
		"name": "Perfect Pivot",
		"category": "battle",
		"tier": "silver",
		"description": "Win a battle using the Tactical Slow-Mo Swap without taking a KO.",
		"hint": "Hold [TAB] during battle to execute a Tactical Swap and win with zero KOs.",
		"progress_key": "",
		"target": 1,
		"emblem": "swap",
	},
	{
		"id": "tower_climber",
		"name": "Tower Climber",
		"category": "battle",
		"tier": "gold",
		"description": "Reach a 10-win streak in the Battle Tower.",
		"hint": "Chain 10 consecutive victories in the Battle Tower gauntlet.",
		"progress_key": "tower_best_streak",
		"target": 10,
		"emblem": "tower",
	},
	{
		"id": "mono_type_sovereign",
		"name": "Mono-Type Sovereign",
		"category": "battle",
		"tier": "prism",
		"description": "Clear the Epoch Citadel with a full team sharing a single type.",
		"hint": "Enter the Hall of Epochs with every active party member sharing one element type.",
		"progress_key": "",
		"target": 1,
		"emblem": "star",
	},
	{
		"id": "extinction_survivor",
		"name": "Extinction Survivor",
		"category": "battle",
		"tier": "prism",
		"description": "Become Epoch Champion while playing on Extinction Mode.",
		"hint": "Conquer the Epoch Citadel under Extinction permadeath rules.",
		"progress_key": "",
		"target": 1,
		"emblem": "skull",
	},
	{
		"id": "dojo_challenger",
		"name": "Dojo Challenger",
		"category": "battle",
		"tier": "bronze",
		"description": "Defeat 3 sparring masters inside the Battle Dojo.",
		"hint": "Best 3 different trainers in the Paleo-Tech Battle Dojo.",
		"progress_key": "dojo_wins",
		"target": 3,
		"emblem": "sword",
	},
	{
		"id": "preserve_ranger",
		"name": "Preserve Ace",
		"category": "battle",
		"tier": "silver",
		"description": "Capture 5 creatures in a single Amber Preserve expedition.",
		"hint": "Use bait, mud, and Preserve Orbs to catch 5+ creatures in one run.",
		"progress_key": "best_preserve_catches",
		"target": 5,
		"emblem": "orb",
	},

	# --- FUSION, EXPEDITIONS & ARCADE (7) ---
	{
		"id": "first_splice",
		"name": "First Splice",
		"category": "fusion_extra",
		"tier": "bronze",
		"description": "Perform your first 2-part Fusion at the Fuse Crucible.",
		"hint": "Combine two compatible creatures at the Amber Fuse Crucible.",
		"progress_key": "",
		"target": 1,
		"emblem": "dna",
	},
	{
		"id": "tri_core_architect",
		"name": "Tri-Core Architect",
		"category": "fusion_extra",
		"tier": "prism",
		"description": "Complete a 3-part Triple Fusion (Tri-Core Splice).",
		"hint": "Unlock the Tri-Core Splicer and merge three compatible creatures.",
		"progress_key": "",
		"target": 1,
		"emblem": "trident",
	},
	{
		"id": "flawless_delver",
		"name": "Flawless Delver",
		"category": "fusion_extra",
		"tier": "gold",
		"description": "Complete a Deep-Core Expedition with all 4/4 Amber Hearts intact.",
		"hint": "Defeat the Deep-Core Legendary boss without losing a single Amber Heart.",
		"progress_key": "",
		"target": 1,
		"emblem": "heart",
	},
	{
		"id": "amber_flip_master",
		"name": "Amber Flip Master",
		"category": "fusion_extra",
		"tier": "gold",
		"description": "Reach Level 8 on the Amber Flip cabinet at The Amber Arcade.",
		"hint": "Clear high-multiplier boards on Amber Flip until Level 8.",
		"progress_key": "amber_flip_level",
		"target": 8,
		"emblem": "tile",
	},
	{
		"id": "primal_fever",
		"name": "Primal Fever",
		"category": "fusion_extra",
		"tier": "gold",
		"description": "Hit a 777 Apex Jackpot on Conduit Slots.",
		"hint": "Line up triple 777 Apex symbols on Conduit Slots to trigger Primal Fever.",
		"progress_key": "",
		"target": 1,
		"emblem": "seven",
	},
	{
		"id": "apex_shiny",
		"name": "Apex Shiny",
		"category": "fusion_extra",
		"tier": "prism",
		"description": "Catch, hatch, or obtain a radiant Shiny creature.",
		"hint": "Encounter a rare Shiny variant in the wild, Expeditions, or Fossil Nursery.",
		"progress_key": "",
		"target": 1,
		"emblem": "star",
	},
	{
		"id": "first_hatchling",
		"name": "Cradle of Epochs",
		"category": "fusion_extra",
		"tier": "bronze",
		"description": "Hatch your first Egg from the Fossil Nursery.",
		"hint": "Pair two compatible creatures at Route 1's Fossil Nursery and hatch an Egg.",
		"progress_key": "eggs_hatched",
		"target": 1,
		"emblem": "egg",
	},
]

static var _active_toast_layer: CanvasLayer = null


static func get_all_medals() -> Array[Dictionary]:
	return MEDAL_CATALOG


static func get_medal_meta(medal_id: String) -> Dictionary:
	var key := medal_id.strip_edges().to_lower()
	for entry in MEDAL_CATALOG:
		if str(entry["id"]) == key:
			return entry
	return {}


static func get_tier_color(tier: String) -> Color:
	return TIER_COLORS.get(tier.strip_edges().to_lower(), Color("#FFB020")) as Color


static func get_medals_by_category(category_id: String) -> Array[Dictionary]:
	var cat := category_id.strip_edges().to_lower()
	if cat.is_empty() or cat == "all":
		return MEDAL_CATALOG.duplicate()
	var out: Array[Dictionary] = []
	for entry in MEDAL_CATALOG:
		if str(entry["category"]) == cat:
			out.append(entry)
	return out


static func get_completion_summary() -> Dictionary:
	var total: int = MEDAL_CATALOG.size()
	var unlocked: int = 0
	var by_cat: Dictionary = {
		CATEGORY_ADVENTURE: { "unlocked": 0, "total": 0 },
		CATEGORY_BATTLE: { "unlocked": 0, "total": 0 },
		CATEGORY_FUSION_EXTRA: { "unlocked": 0, "total": 0 },
	}
	for entry in MEDAL_CATALOG:
		var mid := str(entry["id"])
		var cat := str(entry["category"])
		var bucket: Dictionary = by_cat.get(cat, { "unlocked": 0, "total": 0 }) as Dictionary
		bucket["total"] = int(bucket["total"]) + 1
		if GameState != null and GameState.is_medal_unlocked(mid):
			unlocked += 1
			bucket["unlocked"] = int(bucket["unlocked"]) + 1
		by_cat[cat] = bucket
	var pct: float = (float(unlocked) / float(maxi(1, total))) * 100.0
	return {
		"unlocked": unlocked,
		"total": total,
		"percent": pct,
		"by_category": by_cat,
	}


static func get_medal_progress_info(medal_id: String) -> Dictionary:
	var meta := get_medal_meta(medal_id)
	if meta.is_empty():
		return { "current": 0, "target": 1, "unlocked": false }
	var mid := str(meta["id"])
	var target: int = maxi(1, int(meta.get("target", 1)))
	var unlocked: bool = GameState != null and GameState.is_medal_unlocked(mid)
	var cur: int = target if unlocked else 0
	if not unlocked and GameState != null:
		match str(meta.get("progress_key", "")):
			"trials_cleared":
				cur = GameState.cleared_apex_trials.size()
			"fossils_revived":
				cur = GameState.fossils_revived_count
			"grottos_discovered":
				cur = _count_discovered_grottos()
			"paleodex_caught":
				cur = int(GameState.get_paleodex_counts().get("caught", 0))
			"primal_awakenings":
				cur = GameState.get_medal_progress("primal_awakenings")
			"tower_best_streak":
				cur = GameState.tower_best_streak
			"dojo_wins":
				cur = GameState.dojo_defeated_ids.size()
			"best_preserve_catches":
				cur = GameState.best_preserve_catch_run
			"amber_flip_level":
				cur = GameState.amber_flip_level
			"eggs_hatched":
				cur = GameState.get_medal_progress("eggs_hatched")
			_:
				cur = 0
	return {
		"current": mini(cur, target),
		"target": target,
		"unlocked": unlocked,
	}


static func _count_discovered_grottos() -> int:
	if GameState == null:
		return 0
	var count := 0
	for raw_entry in GameState.grotto_states.values():
		if raw_entry is Dictionary and bool((raw_entry as Dictionary).get("discovered", false)):
			count += 1
	return count


static func _is_party_mono_type(members: Array) -> bool:
	var eligible: Array[Dictionary] = []
	for raw_m in members:
		if raw_m is Dictionary:
			var m := raw_m as Dictionary
			if bool(m.get("is_egg", false)):
				continue
			eligible.append(m)
	if eligible.is_empty():
		return false

	# Intersect normalized types across every active party member
	var common_types: Array[String] = []
	var first_types: Variant = eligible[0].get("types", [])
	if first_types is Array:
		for raw_t in (first_types as Array):
			var t := str(raw_t).strip_edges().to_lower()
			if not t.is_empty() and not common_types.has(t):
				common_types.append(t)
	if common_types.is_empty():
		return false

	for i in range(1, eligible.size()):
		var mem_types: Array[String] = []
		var raw_arr: Variant = eligible[i].get("types", [])
		if raw_arr is Array:
			for raw_t in (raw_arr as Array):
				var t := str(raw_t).strip_edges().to_lower()
				if not t.is_empty() and not mem_types.has(t):
					mem_types.append(t)
		var next_common: Array[String] = []
		for ct in common_types:
			if mem_types.has(ct):
				next_common.append(ct)
		common_types = next_common
		if common_types.is_empty():
			return false

	return not common_types.is_empty()


static func _has_any_shiny_record() -> bool:
	if GameState == null:
		return false
	if int(GameState.get_paleodex_counts().get("shiny", 0)) > 0:
		return true
	for m in GameState.party:
		if bool(m.get("is_shiny", false)) and not bool(m.get("is_egg", false)):
			return true
	for m in GameState.storage_box:
		if bool(m.get("is_shiny", false)) and not bool(m.get("is_egg", false)):
			return true
	return false


static func _has_any_fusion_record(triple_only: bool = false) -> bool:
	if GameState == null:
		return false
	if not triple_only and not GameState.fusion_dex_entries.is_empty():
		return true
	for m in GameState.party:
		if triple_only and bool(m.get("is_triple_fused", false)):
			return true
		if not triple_only and bool(m.get("is_fused", false)):
			return true
	for m in GameState.storage_box:
		if triple_only and bool(m.get("is_triple_fused", false)):
			return true
		if not triple_only and bool(m.get("is_fused", false)):
			return true
	return false


static func _award_if_new(medal_id: String, show_toast: bool, newly_unlocked: Array[String]) -> void:
	if GameState == null:
		return
	var meta := get_medal_meta(medal_id)
	if meta.is_empty():
		return
	if GameState.unlock_medal(medal_id, false):
		newly_unlocked.append(medal_id)
		if show_toast:
			show_medal_toast(meta)


static func evaluate_all_medals(show_toast: bool = true) -> Array[String]:
	var newly_unlocked: Array[String] = []
	if GameState == null:
		return newly_unlocked

	# Adventure
	if bool(GameState.get_flag("starter_chosen", false)) and (
		GameState.is_trainer_defeated("rival_vex_lab")
		or GameState.is_trainer_defeated("rival_vex_01")
		or bool(GameState.get_flag("rival_vex_first_battle_won", false))
	):
		_award_if_new("first_awakening", show_toast, newly_unlocked)

	if GameState.cleared_apex_trials.has("trial_01_taro") or GameState.cleared_apex_trials.size() >= 1:
		_award_if_new("trial_breaker", show_toast, newly_unlocked)

	if GameState.cleared_apex_trials.size() >= GameState.APEX_TRIALS.size() and GameState.APEX_TRIALS.size() >= 8:
		_award_if_new("tri_era_sovereign", show_toast, newly_unlocked)

	if GameState.fossils_revived_count >= 5:
		_award_if_new("fossil_hunter", show_toast, newly_unlocked)

	if GameState.is_prime_sovereign:
		_award_if_new("prime_sovereign", show_toast, newly_unlocked)

	if GameState.is_zone_visited("splice_port") or GameState.is_zone_visited("fusion_splice_port"):
		_award_if_new("archipelago_explorer", show_toast, newly_unlocked)

	if _count_discovered_grottos() >= 3:
		_award_if_new("grotto_seeker", show_toast, newly_unlocked)

	if int(GameState.get_paleodex_counts().get("caught", 0)) >= 15:
		_award_if_new("paleodex_archivist", show_toast, newly_unlocked)

	# Battle & Challenge
	if GameState.get_medal_progress("primal_awakenings") >= 10:
		_award_if_new("primal_overclock", show_toast, newly_unlocked)

	if GameState.tower_best_streak >= 10:
		_award_if_new("tower_climber", show_toast, newly_unlocked)

	for hrec in GameState.hall_of_epochs_records:
		if hrec is Dictionary:
			var hd := hrec as Dictionary
			if bool(hd.get("is_extinction_mode", false)):
				_award_if_new("extinction_survivor", show_toast, newly_unlocked)
			var snap: Variant = hd.get("party_snapshot", [])
			if snap is Array and _is_party_mono_type(snap as Array):
				_award_if_new("mono_type_sovereign", show_toast, newly_unlocked)

	if GameState.is_prime_sovereign and GameState.is_extinction_mode:
		_award_if_new("extinction_survivor", show_toast, newly_unlocked)

	if GameState.dojo_defeated_ids.size() >= 3:
		_award_if_new("dojo_challenger", show_toast, newly_unlocked)

	if GameState.best_preserve_catch_run >= 5:
		_award_if_new("preserve_ranger", show_toast, newly_unlocked)

	# Fusion, Expeditions & Arcade
	if _has_any_fusion_record(false):
		_award_if_new("first_splice", show_toast, newly_unlocked)

	if _has_any_fusion_record(true):
		_award_if_new("tri_core_architect", show_toast, newly_unlocked)

	if GameState.amber_flip_level >= 8:
		_award_if_new("amber_flip_master", show_toast, newly_unlocked)

	if _has_any_shiny_record():
		_award_if_new("apex_shiny", show_toast, newly_unlocked)

	if GameState.get_medal_progress("eggs_hatched") >= 1:
		_award_if_new("first_hatchling", show_toast, newly_unlocked)

	return newly_unlocked


static func notify_event(event_id: String, payload: Dictionary = {}, show_toast: bool = true) -> Array[String]:
	var newly_unlocked: Array[String] = []
	if GameState == null:
		return newly_unlocked

	var ev := event_id.strip_edges().to_lower()
	match ev:
		"rival_vex_win":
			GameState.set_flag("rival_vex_first_battle_won", true, false)
			_award_if_new("first_awakening", show_toast, newly_unlocked)
		"primal_awakening":
			var count := GameState.increment_medal_progress("primal_awakenings", 1, false)
			if count >= 10:
				_award_if_new("primal_overclock", show_toast, newly_unlocked)
		"perfect_pivot_win":
			if bool(payload.get("used_tactical_swap", false)) and int(payload.get("player_kos", 0)) == 0:
				_award_if_new("perfect_pivot", show_toast, newly_unlocked)
		"first_splice":
			_award_if_new("first_splice", show_toast, newly_unlocked)
		"triple_splice":
			_award_if_new("first_splice", show_toast, newly_unlocked)
			_award_if_new("tri_core_architect", show_toast, newly_unlocked)
		"expedition_cleared":
			var victory := bool(payload.get("victory", false))
			var lives_left := int(payload.get("lives_left", 0))
			var max_lives := int(payload.get("max_lives", 4))
			if victory and lives_left >= max_lives:
				_award_if_new("flawless_delver", show_toast, newly_unlocked)
		"slots_777":
			_award_if_new("primal_fever", show_toast, newly_unlocked)
		"shiny_obtained":
			_award_if_new("apex_shiny", show_toast, newly_unlocked)
		"egg_hatched":
			GameState.increment_medal_progress("eggs_hatched", 1, false)
			_award_if_new("first_hatchling", show_toast, newly_unlocked)
			if bool(payload.get("is_shiny", false)):
				_award_if_new("apex_shiny", show_toast, newly_unlocked)
		"champion_cleared":
			_award_if_new("prime_sovereign", show_toast, newly_unlocked)
			if bool(payload.get("is_extinction_mode", GameState.is_extinction_mode)):
				_award_if_new("extinction_survivor", show_toast, newly_unlocked)
			var party_snap: Variant = payload.get("party_snapshot", GameState.party)
			if party_snap is Array and _is_party_mono_type(party_snap as Array):
				_award_if_new("mono_type_sovereign", show_toast, newly_unlocked)

	# Also sweep state-driven thresholds without re-toasting already-unlocked medals
	var extra := evaluate_all_medals(show_toast)
	for mid in extra:
		if not newly_unlocked.has(mid):
			newly_unlocked.append(mid)
	return newly_unlocked


static func dismiss_active_toast() -> void:
	if is_instance_valid(_active_toast_layer):
		_active_toast_layer.queue_free()
	_active_toast_layer = null


static func show_medal_toast(medal_meta: Dictionary, tree_override: SceneTree = null) -> CanvasLayer:
	var tree: SceneTree = tree_override
	if tree == null:
		var loop := Engine.get_main_loop()
		if loop is SceneTree:
			tree = loop as SceneTree
	if tree == null or tree.root == null:
		return null

	if is_instance_valid(_active_toast_layer):
		_active_toast_layer.queue_free()
		_active_toast_layer = null
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_toast"):
		HUDToastManager.dismiss_toast()
	if SideStoryManager != null and SideStoryManager.has_method("dismiss_side_story_banner"):
		SideStoryManager.dismiss_side_story_banner()

	var tier: String = str(medal_meta.get("tier", TIER_GOLD)).strip_edges().to_lower()
	var accent: Color = get_tier_color(tier)
	var medal_name: String = str(medal_meta.get("name", "EPOCH MEDAL")).to_upper()
	var emblem_id: String = str(medal_meta.get("emblem", "star"))

	var layer := CanvasLayer.new()
	layer.name = "EpochMedalToast"
	layer.layer = 95
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(layer)
	_active_toast_layer = layer

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var card := PanelContainer.new()
	card.name = "MedalToastCard"
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size = Vector2(160.0, 32.0)
	# Reserve both top corners for battlers and the lower third for commands.
	var in_arena := tree.current_scene is ArenaBattleScene
	card.position = Vector2(392.0, 108.0 if in_arena else 8.0)

	var tex_sb := StyleBoxTexture.new()
	var f_tex := ResourceLoader.load("res://assets/ui/paleo_tech/frame_bronze_outer.png") as Texture2D
	if f_tex != null:
		tex_sb.texture = f_tex
		tex_sb.texture_margin_left = 10.0
		tex_sb.texture_margin_right = 10.0
		tex_sb.texture_margin_top = 10.0
		tex_sb.texture_margin_bottom = 10.0
		tex_sb.content_margin_left = 8.0
		tex_sb.content_margin_right = 8.0
		tex_sb.content_margin_top = 5.0
		tex_sb.content_margin_bottom = 5.0
		card.add_theme_stylebox_override("panel", tex_sb)
	root.add_child(card)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 5)
	card.add_child(hbox)

	var icon := MedalEmblemBadge.new()
	icon.custom_minimum_size = Vector2(22.0, 22.0)
	icon.configure(tier, emblem_id, true)
	hbox.add_child(icon)

	var text_col := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 1)
	hbox.add_child(text_col)

	var top_lbl := Label.new()
	top_lbl.text = "★ MEDAL UNLOCKED (%s)" % tier.to_upper()
	top_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_lbl.add_theme_font_size_override("font_size", 6)
	top_lbl.add_theme_color_override("font_color", accent)
	text_col.add_child(top_lbl)

	var name_lbl := Label.new()
	name_lbl.text = medal_name
	name_lbl.clip_text = true
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_size_override("font_size", 7)
	name_lbl.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	text_col.add_child(name_lbl)

	if AudioManager != null:
		AudioManager.play_jingle("item_get")

	var tw := layer.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(card, "position:x", 218.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.45 if in_arena else 2.6)
	tw.tween_property(card, "position:x", 392.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if _active_toast_layer == layer:
			_active_toast_layer = null
		if is_instance_valid(layer):
			layer.queue_free()
	)
	return layer


# ==============================================================================
# Procedural Pixel Medal Emblem Badge (Bronze / Silver / Gold / Prism)
# ==============================================================================

class MedalEmblemBadge extends Control:
	var tier: String = "gold"
	var emblem: String = "star"
	var unlocked: bool = true
	var _t: float = 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(24.0, 24.0)

	func configure(p_tier: String, p_emblem: String, p_unlocked: bool) -> void:
		tier = p_tier.strip_edges().to_lower()
		emblem = p_emblem.strip_edges().to_lower()
		unlocked = p_unlocked
		queue_redraw()

	func _process(delta: float) -> void:
		if unlocked and tier == "prism":
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var s := size
		var cx := s.x * 0.5
		var cy := s.y * 0.54
		var r := minf(s.x, s.y) * 0.36

		# Top ribbon tabs
		var ribbon_col: Color = Color(0.18, 0.22, 0.30)
		if unlocked:
			match tier:
				"bronze":
					ribbon_col = Color(0.58, 0.26, 0.20)
				"silver":
					ribbon_col = Color(0.24, 0.44, 0.72)
				"gold":
					ribbon_col = Color(0.78, 0.24, 0.26)
				"prism":
					ribbon_col = Color(0.16, 0.56, 0.86)
		draw_rect(Rect2(cx - 5.0, 1.0, 4.0, 7.0), ribbon_col)
		draw_rect(Rect2(cx + 1.0, 1.0, 4.0, 7.0), ribbon_col.darkened(0.15))

		# Octagonal pixel medallion body
		var body_col := Color(0.12, 0.15, 0.21)
		var rim_col := Color(0.28, 0.34, 0.44)
		var shine_col := Color(0.40, 0.46, 0.56)
		if unlocked:
			if tier == "prism":
				var hue := fmod(_t * 0.35 + 0.52, 1.0)
				body_col = Color.from_hsv(hue, 0.72, 0.88)
				rim_col = Color("#00E5FF")
				shine_col = Color(0.95, 1.0, 1.0)
			else:
				var base := EpochMedalManager.get_tier_color(tier)
				body_col = base.darkened(0.18)
				rim_col = base.lightened(0.20)
				shine_col = base.lightened(0.45)

		var pts := PackedVector2Array()
		for i in range(8):
			var ang := (float(i) / 8.0) * TAU + PI / 8.0
			pts.append(Vector2(cx + cos(ang) * r, cy + sin(ang) * r))
		draw_colored_polygon(pts, body_col)
		pts.append(pts[0])
		draw_polyline(pts, rim_col, 1.5, false)

		if not unlocked:
			# Recessed pixel lock icon
			draw_rect(Rect2(cx - 3.0, cy - 1.0, 6.0, 5.0), Color(0.32, 0.38, 0.48))
			draw_arc(Vector2(cx, cy - 1.5), 2.2, PI, TAU, 8, Color(0.42, 0.48, 0.58), 1.2)
			return

		# Crisp inner pixel glyph
		match emblem:
			"crown":
				var crown_pts := PackedVector2Array([
					Vector2(cx - 4.0, cy + 2.5), Vector2(cx - 4.0, cy - 2.0),
					Vector2(cx - 1.8, cy + 0.2), Vector2(cx, cy - 3.2),
					Vector2(cx + 1.8, cy + 0.2), Vector2(cx + 4.0, cy - 2.0),
					Vector2(cx + 4.0, cy + 2.5),
				])
				draw_colored_polygon(crown_pts, shine_col)
			"dna", "helix", "trident":
				draw_line(Vector2(cx - 3.0, cy - 3.0), Vector2(cx + 3.0, cy + 3.0), shine_col, 1.5)
				draw_line(Vector2(cx + 3.0, cy - 3.0), Vector2(cx - 3.0, cy + 3.0), shine_col, 1.5)
				if emblem == "trident":
					draw_line(Vector2(cx, cy - 4.0), Vector2(cx, cy + 3.5), Color("#FFB020"), 1.5)
			"egg":
				draw_circle(Vector2(cx, cy + 1.0), 3.2, shine_col)
				draw_circle(Vector2(cx, cy - 1.2), 2.3, shine_col)
				draw_line(Vector2(cx - 2.0, cy), Vector2(cx + 2.0, cy - 1.0), rim_col, 1.0)
			"heart":
				draw_circle(Vector2(cx - 1.8, cy - 1.0), 2.0, shine_col)
				draw_circle(Vector2(cx + 1.8, cy - 1.0), 2.0, shine_col)
				draw_colored_polygon(PackedVector2Array([
					Vector2(cx - 3.6, cy - 0.2), Vector2(cx + 3.6, cy - 0.2), Vector2(cx, cy + 3.8)
				]), shine_col)
			_:
				# Crisp 4-point Paleo-Tech star diamond
				var star := PackedVector2Array([
					Vector2(cx, cy - 4.0), Vector2(cx + 1.4, cy - 1.4),
					Vector2(cx + 4.0, cy), Vector2(cx + 1.4, cy + 1.4),
					Vector2(cx, cy + 4.0), Vector2(cx - 1.4, cy + 1.4),
					Vector2(cx - 4.0, cy), Vector2(cx - 1.4, cy - 1.4),
				])
				draw_colored_polygon(star, shine_col)
