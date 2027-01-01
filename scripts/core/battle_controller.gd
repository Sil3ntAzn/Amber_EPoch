class_name BattleController
extends Node2D

## Orchestrates ArenaBattler battles with GameState rewards, weather resets, EXP/level-up
## and Everstone callouts, BattleHUD synchronization, and white-out triggers on wipe.

signal battle_victory(exp_result: Dictionary, prize_result: Dictionary)
signal battle_defeat(wiped: bool)
signal baton_pass_completed(is_player: bool, new_party_index: int)
signal pivot_switch_completed(is_player: bool, new_party_index: int)
signal manual_switch_completed(is_player: bool, new_party_index: int)
signal forced_switch_completed(is_player: bool, new_party_index: int)
signal enemy_forced_switch_requested(target_battler: ArenaBattler, move_id: String)
signal enemy_pivot_or_baton_requested(outgoing: ArenaBattler, move_id: String, baton_payload: Dictionary)
signal player_pivot_choice_requested(outgoing: ArenaBattler, move_id: String, baton_payload: Dictionary)

@export var fallback_scene_path: String = "res://scenes/overworld.tscn"
@export var base_exp_reward: int = 120
var roster_xp_kind: String = ""
@export var base_prize_money: int = 0
@export var player_battler_path: NodePath
@export var enemy_battler_path: NodePath
@export var battle_hud_path: NodePath
@export var banner_font: Font

var player_battler: ArenaBattler = null
var enemy_battler: ArenaBattler = null
var battle_hud: BattleHUD = null
var is_simulated_bout: bool = false
# Drills commit earned rewards together with restored party vitals on exit.
var defer_reward_save: bool = false
var route_moves_through_pb_engine: bool = false
var suppress_auto_faint_end: bool = false
var defer_player_pivot_to_classic: bool = false
var enemy_roster_remaining: int = 0
var last_switched_battler: ArenaBattler = null
var _battle_ended: bool = false
var _simulated_held_items_backup: Array[String] = []


func _ready() -> void:
	if not player_battler_path.is_empty():
		player_battler = get_node_or_null(player_battler_path) as ArenaBattler
	if not enemy_battler_path.is_empty():
		enemy_battler = get_node_or_null(enemy_battler_path) as ArenaBattler
	if not battle_hud_path.is_empty():
		battle_hud = get_node_or_null(battle_hud_path) as BattleHUD

	_connect_signals()
	start_battle()


func _exit_tree() -> void:
	if GameState.party_leveled_up.is_connected(_on_party_leveled_up):
		GameState.party_leveled_up.disconnect(_on_party_leveled_up)
	if GameState.party_evolution_prevented.is_connected(_on_party_evolution_prevented):
		GameState.party_evolution_prevented.disconnect(_on_party_evolution_prevented)


func _connect_signals() -> void:
	if not GameState.party_leveled_up.is_connected(_on_party_leveled_up):
		GameState.party_leveled_up.connect(_on_party_leveled_up)
	if not GameState.party_evolution_prevented.is_connected(_on_party_evolution_prevented):
		GameState.party_evolution_prevented.connect(_on_party_evolution_prevented)

	if enemy_battler != null and not enemy_battler.fainted.is_connected(_on_enemy_fainted):
		enemy_battler.fainted.connect(_on_enemy_fainted)
	if enemy_battler != null and not enemy_battler.baton_pass_requested.is_connected(_on_baton_pass_requested):
		enemy_battler.baton_pass_requested.connect(_on_baton_pass_requested)
	if enemy_battler != null and not enemy_battler.pivot_switch_requested.is_connected(_on_pivot_switch_requested):
		enemy_battler.pivot_switch_requested.connect(_on_pivot_switch_requested)
	if enemy_battler != null and not enemy_battler.forced_switch_requested.is_connected(_on_forced_switch_requested):
		enemy_battler.forced_switch_requested.connect(_on_forced_switch_requested)
	if player_battler != null and not player_battler.fainted.is_connected(_on_player_fainted):
		player_battler.fainted.connect(_on_player_fainted)
	if player_battler != null and not player_battler.baton_pass_requested.is_connected(_on_baton_pass_requested):
		player_battler.baton_pass_requested.connect(_on_baton_pass_requested)
	if player_battler != null and not player_battler.pivot_switch_requested.is_connected(_on_pivot_switch_requested):
		player_battler.pivot_switch_requested.connect(_on_pivot_switch_requested)
	if player_battler != null and not player_battler.forced_switch_requested.is_connected(_on_forced_switch_requested):
		player_battler.forced_switch_requested.connect(_on_forced_switch_requested)
	if battle_hud != null and not battle_hud.move_selected.is_connected(_on_hud_move_selected):
		battle_hud.move_selected.connect(_on_hud_move_selected)


func start_battle(p_battler: ArenaBattler = null, e_battler: ArenaBattler = null, hud: BattleHUD = null) -> void:
	if p_battler != null:
		player_battler = p_battler
	if e_battler != null:
		enemy_battler = e_battler
	if hud != null:
		battle_hud = hud

	_connect_signals()
	_battle_ended = false
	GameState.clear_battle_knocked_off_items()
	snapshot_simulated_held_items()
	GameState.reset_battle_rewards()
	GameState.clear_weather()
	GameState.clear_terrain()
	GameState.reset_battle_field_effects()

	var leads: Array[ArenaBattler] = []
	if player_battler != null:
		if not player_battler.is_in_group("player_battlers"):
			player_battler.add_to_group("player_battlers")
		if player_battler.party_index >= 0:
			player_battler.sync_from_party(player_battler.party_index)
		leads.append(player_battler)
		if not player_battler.species_id.is_empty():
			GameState.mark_species_caught(player_battler.species_id, player_battler.is_shiny, false)
	if enemy_battler != null:
		if not enemy_battler.is_in_group("enemy_battlers"):
			enemy_battler.add_to_group("enemy_battlers")
		leads.append(enemy_battler)
		if not enemy_battler.species_id.is_empty():
			GameState.mark_species_seen(enemy_battler.species_id, enemy_battler.is_shiny, false)

	leads.sort_custom(func(a: ArenaBattler, b: ArenaBattler) -> bool: return a.spd > b.spd)
	for battler in leads:
		battler.on_switch_in()

	if battle_hud != null:
		battle_hud.bind_battlers(player_battler, enemy_battler)


func _on_hud_move_selected(move_data: MoveVFXData) -> void:
	if _battle_ended or player_battler == null or enemy_battler == null or route_moves_through_pb_engine:
		return
	player_battler.use_move(move_data, enemy_battler)
	if battle_hud != null:
		battle_hud.refresh_move_buttons()


func register_extra_battler(b: ArenaBattler) -> void:
	## Connects switch/pivot/Roar signals for 2v2 Doubles / 1v3 Trio auxiliary active battlers.
	if not is_instance_valid(b):
		return
	if not b.baton_pass_requested.is_connected(_on_baton_pass_requested):
		b.baton_pass_requested.connect(_on_baton_pass_requested)
	if not b.pivot_switch_requested.is_connected(_on_pivot_switch_requested):
		b.pivot_switch_requested.connect(_on_pivot_switch_requested)
	if not b.forced_switch_requested.is_connected(_on_forced_switch_requested):
		b.forced_switch_requested.connect(_on_forced_switch_requested)


func _on_baton_pass_requested(outgoing: ArenaBattler, payload: Dictionary) -> void:
	if _battle_ended or not is_instance_valid(outgoing):
		return
	var is_player := outgoing.is_in_group("player_battlers")
	if not is_player:
		enemy_pivot_or_baton_requested.emit(outgoing, "baton_pass", payload)
		return
	var eligible := get_eligible_player_switch_indices(outgoing)
	if eligible.is_empty():
		outgoing.show_callout("NO ALLY TO PASS TO!", Color(0.85, 0.45, 0.45))
		return
	if defer_player_pivot_to_classic and eligible.size() >= 2:
		player_pivot_choice_requested.emit(outgoing, "baton_pass", payload.duplicate(true))
		return
	complete_player_pivot_or_baton(outgoing, eligible[0], payload, true)


func _is_battle_over() -> bool:
	if _battle_ended:
		return true
	if suppress_auto_faint_end and is_inside_tree():
		var p_alive := false
		for n in get_tree().get_nodes_in_group("player_battlers"):
			if n is ArenaBattler and is_instance_valid(n) and (n as ArenaBattler).hp > 0:
				p_alive = true
				break
		var e_alive := false
		for n in get_tree().get_nodes_in_group("enemy_battlers"):
			if n is ArenaBattler and is_instance_valid(n) and (n as ArenaBattler).hp > 0:
				e_alive = true
				break
		return (not p_alive) or (not e_alive)
	if is_instance_valid(player_battler) and (player_battler.state == ArenaBattler.State.FAINT or player_battler.hp <= 0):
		return true
	if is_instance_valid(enemy_battler) and (enemy_battler.state == ArenaBattler.State.FAINT or enemy_battler.hp <= 0):
		return true
	return false


func _on_pivot_switch_requested(outgoing: ArenaBattler, _move_id: String = "") -> void:
	if not is_instance_valid(outgoing) or outgoing.state == ArenaBattler.State.FAINT or outgoing.hp <= 0:
		return

	# Skip switching if the pivot move just ended the battle
	if _is_battle_over():
		return

	var is_player := outgoing.is_in_group("player_battlers")
	if not is_player:
		enemy_pivot_or_baton_requested.emit(outgoing, _move_id, {})
		return
	var eligible := get_eligible_player_switch_indices(outgoing)
	if eligible.is_empty():
		return # Last creature standing: damage/debuff still applied, stay on field
	if defer_player_pivot_to_classic and eligible.size() >= 2:
		player_pivot_choice_requested.emit(outgoing, _move_id, {})
		return
	complete_player_pivot_or_baton(outgoing, eligible[0], {}, false)


func get_eligible_player_switch_indices(outgoing: ArenaBattler = null) -> Array[int]:
	var out: Array[int] = []
	if GameState == null or GameState.party.size() <= 1:
		return out
	var cur_idx: int = outgoing.party_index if is_instance_valid(outgoing) else (player_battler.party_index if is_instance_valid(player_battler) else 0)
	var active_indices: Array[int] = [cur_idx]
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("player_battlers"):
			if n is ArenaBattler and is_instance_valid(n):
				var ab := n as ArenaBattler
				if ab.hp > 0 and ab.party_index >= 0 and not active_indices.has(ab.party_index):
					active_indices.append(ab.party_index)
	for offset in range(1, GameState.party.size()):
		var candidate: int = (cur_idx + offset) % GameState.party.size()
		if active_indices.has(candidate):
			continue
		if bool(GameState.party[candidate].get("is_egg", false)):
			continue
		if int(GameState.party[candidate].get("hp", 0)) > 0:
			out.append(candidate)
	return out


func complete_player_pivot_or_baton(
	outgoing: ArenaBattler,
	target_party_index: int,
	baton_payload: Dictionary = {},
	is_baton: bool = false
) -> bool:
	if _battle_ended or not is_instance_valid(outgoing):
		return false
	if target_party_index < 0 or target_party_index >= GameState.party.size():
		return false
	if bool(GameState.party[target_party_index].get("is_egg", false)) or int(GameState.party[target_party_index].get("hp", 0)) <= 0:
		return false
	var incoming := _swap_active_battler(true, target_party_index, outgoing)
	if is_instance_valid(incoming):
		if battle_hud != null and incoming == player_battler:
			battle_hud.bind_battlers(player_battler, enemy_battler)
		incoming.on_switch_in(baton_payload)
		if is_baton or not baton_payload.is_empty():
			baton_pass_completed.emit(true, target_party_index)
		else:
			pivot_switch_completed.emit(true, target_party_index)
		return true
	return false


func can_manual_switch(is_player: bool, target_party_index: int) -> bool:
	var active := player_battler if is_player else enemy_battler
	if not is_instance_valid(active) or active.state == ArenaBattler.State.FAINT or active.hp <= 0:
		return false
	if is_player:
		if target_party_index < 0 or target_party_index >= GameState.party.size():
			return false
		if target_party_index == active.party_index:
			return false
		if bool(GameState.party[target_party_index].get("is_egg", false)):
			return false
		if int(GameState.party[target_party_index].get("hp", 0)) <= 0:
			return false

	var trap_source := active.get_trapping_ability_name()
	if trap_source != "":
		active.show_callout("TRAPPED BY %s!" % trap_source, Color(0.95, 0.40, 0.45))

		if is_inside_tree():
			var sfx := get_tree().get_first_node_in_group("battle_sfx") as BattleSFX
			if sfx:
				sfx.play(BattleSFX.Cue.PARRY, 0.02, 0.72)

		return false

	return true


func request_manual_switch(is_player: bool, target_party_index: int) -> bool:
	if not can_manual_switch(is_player, target_party_index):
		return false
	var incoming := _swap_active_battler(is_player, target_party_index)
	if is_instance_valid(incoming):
		if battle_hud != null:
			battle_hud.bind_battlers(player_battler, enemy_battler)
		incoming.on_switch_in()
		incoming.grant_swap_invulnerability(0.4)
		manual_switch_completed.emit(is_player, target_party_index)
		return true

	return false


func _choose_switch_target(is_player: bool) -> int:
	if is_player:
		if GameState.party.size() <= 1:
			return -1
		var cur_idx: int = player_battler.party_index if is_instance_valid(player_battler) else 0
		var active_indices: Array[int] = [cur_idx]
		if is_inside_tree():
			for n in get_tree().get_nodes_in_group("player_battlers"):
				if n is ArenaBattler and is_instance_valid(n):
					var ab := n as ArenaBattler
					if ab.hp > 0 and ab.party_index >= 0 and not active_indices.has(ab.party_index):
						active_indices.append(ab.party_index)
		for offset in range(1, GameState.party.size()):
			var candidate: int = (cur_idx + offset) % GameState.party.size()
			if active_indices.has(candidate):
				continue
			if bool(GameState.party[candidate].get("is_egg", false)):
				continue
			if int(GameState.party[candidate].get("hp", 0)) > 0:
				return candidate
	return -1


func _on_forced_switch_requested(target_battler: ArenaBattler, move_id: String = "") -> void:
	if _battle_ended or not is_instance_valid(target_battler) or target_battler.hp <= 0:
		return
	var is_player := target_battler.is_in_group("player_battlers")
	if not is_player:
		enemy_forced_switch_requested.emit(target_battler, move_id)
		return
	var next_index := _choose_switch_target(true)
	if next_index < 0:
		return
	var incoming := _swap_active_battler(true, next_index, target_battler)
	if is_instance_valid(incoming):
		if battle_hud != null and incoming == player_battler:
			battle_hud.bind_battlers(player_battler, enemy_battler)
		incoming.on_switch_in()
		forced_switch_completed.emit(true, next_index)


func _swap_active_battler(is_player: bool, next_index: int, target_battler: ArenaBattler = null) -> ArenaBattler:
	var swap_b: ArenaBattler = target_battler if (is_player and is_instance_valid(target_battler)) else (player_battler if is_player else null)
	if is_player and is_instance_valid(swap_b) and next_index >= 0 and next_index < GameState.party.size():
		swap_b.on_switch_out()
		swap_b.reset_primal_awakening()
		swap_b.party_index = next_index
		swap_b.sync_from_party(next_index)
		swap_b.reset_move_cooldowns()
		last_switched_battler = swap_b
		return swap_b
	last_switched_battler = null
	return null


func _on_enemy_fainted(_battler: ArenaBattler) -> void:
	if suppress_auto_faint_end:
		return
	handle_victory()


func _on_player_fainted(_battler: ArenaBattler) -> void:
	if suppress_auto_faint_end:
		return
	handle_defeat()


func snapshot_simulated_held_items() -> void:
	_simulated_held_items_backup.clear()
	for member in GameState.party:
		_simulated_held_items_backup.append(str(member.get("held_item", "")))


func restore_simulated_held_items() -> bool:
	if not is_simulated_bout or _simulated_held_items_backup.is_empty():
		return false
	var restored_any := false
	for i in range(mini(_simulated_held_items_backup.size(), GameState.party.size())):
		var orig_item := _simulated_held_items_backup[i]
		if not orig_item.is_empty() and str(GameState.party[i].get("held_item", "")).is_empty():
			GameState.party[i]["held_item"] = orig_item
			restored_any = true
	if restored_any:
		if is_instance_valid(player_battler) and player_battler.party_index >= 0 and player_battler.party_index < GameState.party.size():
			player_battler.held_item = str(GameState.party[player_battler.party_index].get("held_item", ""))
			player_battler.held_item_changed.emit(player_battler.held_item)
		GameState.party_changed.emit()
	return restored_any


# A trainer can change the active opponent between KOs. Evaluate the
# defeated opponent here, including after switches and chained phases.
func victory_exp(override_amount: int = -1) -> int:
	if override_amount >= 0:
		return override_amount
	if not roster_xp_kind.is_empty() and enemy_battler != null and not is_simulated_bout:
		return BalanceConfig.get_active().compute_battle_base_xp(enemy_battler.level, roster_xp_kind)
	return base_exp_reward


func handle_victory(exp_override: int = -1, prize_override: int = -1) -> Dictionary:
	if _battle_ended:
		return {}
	_battle_ended = true
	var is_final_enemy: bool = (enemy_roster_remaining <= 0)
	if is_final_enemy:
		GameState.clear_battle_knocked_off_items()
		if GameState.has_method("apply_post_battle_natural_cure"):
			GameState.call("apply_post_battle_natural_cure")
		restore_simulated_held_items()

	var exp_amt := victory_exp(exp_override)
	var prize_amt: int = prize_override if prize_override >= 0 else base_prize_money
	var p_idx: int = player_battler.party_index if (player_battler != null and player_battler.party_index >= 0) else 0

	var exp_result: Dictionary = {}
	var shared_exp_results: Dictionary = {}
	var ev_result: Dictionary = {}
	if (not is_simulated_bout or exp_amt > 0) and p_idx >= 0 and p_idx < GameState.party.size() and (not player_battler or player_battler.exhibition_level==0):
		if enemy_battler != null:
			var yield_dict: Dictionary = GameState.SPECIES_EV_YIELDS.get(enemy_battler.species_id.to_lower(), { "atk": 1 })
			ev_result = GameState.award_party_evs(p_idx, yield_dict, false)
		var enemy_lv_for_exp: int = enemy_battler.level if enemy_battler != null else -1
		var dist_res := EncounterQoL.distribute_battle_exp(p_idx, exp_amt, not defer_reward_save, enemy_lv_for_exp)
		exp_result = dist_res.get("active_result", {}) as Dictionary
		shared_exp_results = dist_res.get("shared_results", {}) as Dictionary
		exp_result["exp_share_enabled"] = bool(dist_res.get("exp_share_enabled", true))
		exp_result["shared_results"] = shared_exp_results
		if player_battler != null:
			player_battler.sync_from_party(p_idx)
			player_battler.show_exp_gain_callout(
				int(exp_result.get("total", 0)),
				bool(exp_result.get("boosted", false))
			)

	var prize_result: Dictionary = { "total": 0, "doubled": false }
	if is_final_enemy:
		prize_result = GameState.award_battle_prize(prize_amt, not defer_reward_save)
		if player_battler != null and int(prize_result.get("total", 0)) > 0:
			var prize_txt := "+%dG (AMULET COIN x2!)" % int(prize_result["total"]) if bool(prize_result.get("doubled", false)) else "+%dG" % int(prize_result["total"])
			player_battler.show_callout(prize_txt, Color(1.0, 0.88, 0.30))

	battle_victory.emit(exp_result, prize_result)
	return { "exp": exp_result, "prize": prize_result, "evs": ev_result }


func handle_defeat() -> bool:
	if _battle_ended:
		return false
	_battle_ended = true
	GameState.clear_battle_knocked_off_items()
	restore_simulated_held_items()

	if player_battler != null and player_battler.party_index >= 0 and player_battler.party_index < GameState.party.size():
		GameState.party[player_battler.party_index]["hp"] = 0

	var wiped: bool = GameState.is_party_wiped()
	battle_defeat.emit(wiped)
	if wiped and not is_simulated_bout and not GameState.is_blackout_in_progress():
		GameState.trigger_white_out(fallback_scene_path, banner_font)
	return wiped


func _on_party_leveled_up(party_index: int, new_level: int, _stat_gains: Dictionary) -> void:
	if player_battler != null and (player_battler.party_index == party_index or (player_battler.party_index < 0 and party_index == 0)):
		player_battler.show_callout("LEVEL UP! LV.%d!" % new_level, Color(0.50, 0.98, 0.78))
		# Official Pokémon level_up fanfare is timed to the EXP bar hitting 100% inside LevelUpUI
		# (avoid firing a premature duplicate chime on KO frame 0 over the faint cry).


func _on_party_evolution_prevented(party_index: int, reason: String) -> void:
	if player_battler != null and (player_battler.party_index == party_index or (player_battler.party_index < 0 and party_index == 0)):
		var msg := "EVERSTONE PREVENTED EVOLUTION!" if reason == "everstone" else "EVOLUTION PREVENTED!"
		player_battler.show_callout(msg, Color(0.84, 0.86, 0.96))
