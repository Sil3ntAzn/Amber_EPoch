class_name BattleConfig
extends RefCounted

## Authoritative Battle Format Configuration & Strict Story-Gating Rules for Amber Epoch.
##
## Formats:
##  - SINGLES_1V1: 1 active player fighter vs. 1 active opponent fighter.
##  - DOUBLES_2V2: 2 active player fighters vs. 2 active opponent fighters.
##  - STORY_TRIO_BOSS_1V3: Strictly gated to scripted story Trio Fusion encounters
##    (`is_story_trio_boss == true`). Never allowed in random wilds, standard trainers,
##    or Battle Tower matches.

enum BattleFormat {
	SINGLES_1V1 = 0,
	DOUBLES_2V2 = 1,
	STORY_TRIO_BOSS_1V3 = 2,
}

const TRIO_SLOT_ROLES: Array[String] = ["LEFT HEAD", "CENTER CORE", "RIGHT HEAD"]
const TRIO_SLOT_KEYS: Array[String] = ["left_head", "center_core", "right_head"]


static func is_story_trio_boss_allowed(context: Dictionary) -> bool:
	## Strict gate: 1v3 Trio Boss encounters may ONLY activate in scripted story encounters
	## explicitly flagged with `is_story_trio_boss == true`, and NEVER in Battle Tower,
	## random wild encounters, or standard non-story trainer bouts.
	if context.is_empty():
		return false
	if not bool(context.get("is_story_trio_boss", false)):
		return false
	if bool(context.get("is_battle_tower", false)) or bool(context.get("is_dojo_training", false)):
		return false
	if bool(context.get("is_random_wild", false)):
		return false
	return true


static func resolve_battle_format(
	context: Dictionary,
	alive_player_count: int = 1,
	enemy_roster_count: int = 1
) -> int:
	## Resolves the legally permitted BattleFormat for the given encounter context.
	var raw_fmt: Variant = context.get("battle_format", "")
	var requested_trio: bool = bool(context.get("is_story_trio_boss", false))
	var requested_doubles: bool = bool(context.get("is_doubles", false))

	if raw_fmt is int:
		var fi := int(raw_fmt)
		if fi == BattleFormat.STORY_TRIO_BOSS_1V3:
			requested_trio = true
		elif fi == BattleFormat.DOUBLES_2V2:
			requested_doubles = true
	else:
		var fs := str(raw_fmt).strip_edges().to_lower()
		if fs in ["story_trio_boss_1v3", "trio_boss_1v3", "1v3", "trio_1v3"]:
			requested_trio = true
		elif fs in ["doubles_2v2", "doubles", "2v2"]:
			requested_doubles = true

	# 1. Story-only 1v3 Trio Fusion Boss (strictly gated!)
	if requested_trio:
		if is_story_trio_boss_allowed(context):
			return BattleFormat.STORY_TRIO_BOSS_1V3
		# Blocked outside scripted story encounters: fall back cleanly to 1v1 (or 2v2 if explicitly doubles)
		push_warning("[BattleConfig] Blocked STORY_TRIO_BOSS_1V3 outside scripted story encounter; falling back to standard format.")

	# 2. 2v2 Doubles (requires at least 2 alive player creatures and 2 opposing creatures)
	if requested_doubles and alive_player_count >= 2 and enemy_roster_count >= 2:
		return BattleFormat.DOUBLES_2V2

	return BattleFormat.SINGLES_1V1


static func build_default_trio_boss_nodes(context: Dictionary) -> Array[Dictionary]:
	## Builds 3 synchronized boss node definitions (Left Head, Center Core, Right Head)
	## from `context["trio_boss_nodes"]` or derives them from `triple_species_ids` / `trio_id`.
	var explicit_nodes: Variant = context.get("trio_boss_nodes", [])
	var out: Array[Dictionary] = []
	if explicit_nodes is Array and (explicit_nodes as Array).size() >= 3:
		for i in range(3):
			var raw_d: Variant = (explicit_nodes as Array)[i]
			if raw_d is Dictionary:
				var d := (raw_d as Dictionary).duplicate(true)
				d["trio_part_role"] = str(d.get("trio_part_role", TRIO_SLOT_ROLES[i]))
				d["trio_part_key"] = str(d.get("trio_part_key", TRIO_SLOT_KEYS[i]))
				d["trio_part_index"] = i
				out.append(d)
		if out.size() == 3:
			return out

	var sp_ids: Array[String] = []
	var raw_sp: Variant = context.get("triple_species_ids", [])
	if raw_sp is Array:
		for s in (raw_sp as Array):
			var cs := str(s).strip_edges().to_lower()
			if not cs.is_empty():
				sp_ids.append(cs)
	if sp_ids.size() < 3:
		var enc: Variant = context.get("encounter", context.get("enemy_creature", {}))
		if enc is Dictionary:
			var esp: Variant = (enc as Dictionary).get("triple_species_ids", [])
			if esp is Array:
				for s in (esp as Array):
					var cs := str(s).strip_edges().to_lower()
					if not cs.is_empty():
						sp_ids.append(cs)
	if sp_ids.size() < 3:
		sp_ids = ["ignition_fossil", "conduit_fossil", "extinction_fossil"]

	var boss_lv: int = clampi(int(context.get("level", context.get("boss_level", 45))), 10, 95)
	var role_labels := ["LEFT HEAD", "CENTER CORE", "RIGHT HEAD"]
	var role_hp_mults: Array[float] = [0.88, 1.22, 0.88]
	for i in range(3):
		var sp := sp_ids[i]
		var mon := GameState.create_creature(sp, boss_lv) if GameState != null else {
			"species_id": sp,
			"display_name": sp.replace("_", " ").capitalize(),
			"level": boss_lv,
			"types": ["Dragon"],
			"max_hp": 140,
			"hp": 140,
			"moves": ["ember", "tackle"],
		}
		var base_name := str(mon.get("display_name", sp.replace("_", " ").capitalize()))
		mon["display_name"] = "%s (%s)" % [base_name, role_labels[i].capitalize()]
		mon["trio_short_name"] = base_name
		mon["trio_part_role"] = role_labels[i]
		mon["trio_part_key"] = TRIO_SLOT_KEYS[i]
		mon["trio_part_index"] = i
		var scaled_hp := maxi(40, int(round(float(int(mon.get("max_hp", 120))) * role_hp_mults[i])))
		mon["max_hp"] = scaled_hp
		mon["hp"] = scaled_hp
		out.append(mon)
	return out


static func format_to_string(format: int) -> String:
	match format:
		BattleFormat.DOUBLES_2V2:
			return "doubles_2v2"
		BattleFormat.STORY_TRIO_BOSS_1V3:
			return "story_trio_boss_1v3"
		_:
			return "singles_1v1"
