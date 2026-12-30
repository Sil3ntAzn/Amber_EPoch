class_name MedBayHealer
extends Node

## Fast, Modern Pokémon-Style Party Orb Healing Coordinator (MedBayHealer).
## Drives the streamlined 1-click Med-Bay Nurse prompt and ~1.8s HealingTray sequence:
##  1. Idle State: All 6 recessed sockets start EMPTY (visible = false).
##  2. Prompt: Single compact "Restore your party?" modal with [Yes] pre-selected / [No].
##  3. Rapid Orb Placement (0.06s stagger per party member, 1..6): pops matching-tier Capture Orbs
##     with crisp rising-pitch SFX_ORB_PLACE pops.
##  4. Snappy Jingle & Synchronized Dual Pulse (~1.2s): brisk 5-note heal_party jingle while all
##     placed orbs flash warm golden-green TWICE in sync with BOTH vital-sign monitors behind counter.
##  5. Instant Return (~1.8s total): clears orbs back to empty, restores 100% HP/PP/cooldowns and
##     cures all statuses while strictly preserving Pokérus, plays Nurse's friendly bow, and
##     releases player movement immediately with a single crisp auto-fading toast ("All healed up!").

signal heal_started(party_count: int)
signal heal_completed(party_count: int, was_already_healthy: bool)

const STAGGER_PER_ORB_SEC: float = HealingTray.ORB_STAGGER_SEC
const PULSE_PHASE_SEC: float = HealingTray.PULSE_DURATION_SEC
const TOTAL_SEQUENCE_SEC: float = HealingTray.HEAL_SEQ_DURATION
const TOAST_HOLD_SEC: float = 1.55

var _busy: bool = false
var _active_toast_layer: CanvasLayer = null


static func get_active_party_count() -> int:
	if GameState == null or GameState.party.is_empty():
		return 0
	var count := 0
	for member in GameState.party:
		if member is Dictionary and not bool(member.get("is_egg", false)):
			count += 1
	return clampi(count, 0, 6)


static func get_party_orb_tiers() -> Array[String]:
	var tiers: Array[String] = []
	if GameState == null:
		return tiers
	for member in GameState.party:
		if not (member is Dictionary):
			continue
		if bool(member.get("is_egg", false)):
			continue
		var tier := ""
		for key in ["caught_ball_id", "caught_orb", "capture_orb", "orb_type", "ball_type"]:
			if member.has(key) and not str(member.get(key, "")).strip_edges().is_empty():
				tier = str(member.get(key, "")).strip_edges().to_lower()
				break
		if tier.is_empty():
			tier = "amber_orb"
		tiers.append(tier)
		if tiers.size() >= 6:
			break
	return tiers


static func is_party_already_healthy() -> bool:
	if GameState == null or GameState.party.is_empty():
		return true
	for member in GameState.party:
		if not (member is Dictionary):
			continue
		if bool(member.get("is_egg", false)):
			continue
		var max_hp := maxi(1, int(member.get("max_hp", member.get("hp", 1))))
		var cur_hp := int(member.get("hp", max_hp))
		if cur_hp < max_hp:
			return false
		if not str(member.get("status", "")).strip_edges().is_empty():
			return false
		var cds: Variant = member.get("move_cooldowns", null)
		if cds is Dictionary and not (cds as Dictionary).is_empty():
			return false
		if cds is Array and not (cds as Array).is_empty():
			return false
		var pp_map: Variant = member.get("move_pp", null)
		var max_pp_map: Variant = member.get("move_max_pp", null)
		if pp_map is Dictionary and max_pp_map is Dictionary:
			for mk in (max_pp_map as Dictionary).keys():
				if int((pp_map as Dictionary).get(mk, 99)) < int((max_pp_map as Dictionary).get(mk, 0)):
					return false
	return true


static func restore_party_preserving_pokerus(scene_path: String = "", respawn_pos: Vector2 = Vector2.ZERO, spot_name: String = "BASALT HAVEN MED-BAY", auto_save: bool = false) -> void:
	## Restores 100% HP, clears all status conditions, resets PP / cooldowns, and STRICTLY preserves
	## pokerus_state and pokerus_days_remaining on every party member!
	if GameState == null:
		return
	var saved_pkrs: Array[Dictionary] = []
	for member in GameState.party:
		if member is Dictionary:
			saved_pkrs.append({
				"state": int(member.get("pokerus_state", 0)),
				"days": int(member.get("pokerus_days_remaining", 0)),
			})
		else:
			saved_pkrs.append({})

	GameState.heal_full_party(false)
	GameState.camp_rest_cooldown_sec = 0.0

	# Restore any PP dictionaries & explicitly guarantee Pokérus fields remain untouched
	for i in range(GameState.party.size()):
		var member: Variant = GameState.party[i]
		if not (member is Dictionary):
			continue
		var d: Dictionary = member as Dictionary
		if d.has("move_max_pp") and d["move_max_pp"] is Dictionary:
			var max_pp: Dictionary = d["move_max_pp"] as Dictionary
			var cur_pp: Dictionary = d.get("move_pp", {}) as Dictionary
			for mk in max_pp.keys():
				cur_pp[mk] = int(max_pp[mk])
			d["move_pp"] = cur_pp
		if d.has("max_pp"):
			d["pp"] = int(d.get("max_pp", d.get("pp", 0)))
		if i < saved_pkrs.size() and not saved_pkrs[i].is_empty():
			d["pokerus_state"] = int(saved_pkrs[i]["state"])
			d["pokerus_days_remaining"] = int(saved_pkrs[i]["days"])

	if not scene_path.is_empty():
		GameState.set_last_heal_point(scene_path, respawn_pos, spot_name, auto_save)


static func find_interior_stage(from_node: Node) -> HD2DInteriorStage:
	if not is_instance_valid(from_node):
		return null
	var cur: Node = from_node
	while cur != null:
		var st_prop: Variant = cur.get("_trial_hd2d_stage")
		if st_prop is HD2DInteriorStage and is_instance_valid(st_prop):
			return st_prop as HD2DInteriorStage
		var direct := cur.find_child("HD2DInteriorStage", true, false)
		if direct is HD2DInteriorStage:
			return direct as HD2DInteriorStage
		cur = cur.get_parent()
	return null


func is_busy() -> bool:
	return _busy


func run_fast_heal_sequence(
	host_node: Node,
	stage: HD2DInteriorStage,
	player: OverworldPlayer,
	spot_name: String = "BASALT HAVEN MED-BAY",
	respawn_pos: Vector2 = Vector2.ZERO,
	callout_font: Font = null,
	skip_visual_wait: bool = false
) -> Dictionary:
	## Runs the complete ~1.8s fast Pokémon-style healing flow (or immediate deterministic completion when
	## skip_visual_wait is true for headless QA). Returns {party_count, was_already_healthy, toast_text, pokerus_alert}.
	if _busy:
		return { "party_count": 0, "was_already_healthy": true, "toast_text": "", "pokerus_alert": false }
	_busy = true

	var was_healthy := is_party_already_healthy()
	var orb_tiers := get_party_orb_tiers()
	var party_cnt := clampi(orb_tiers.size(), 1, 6) if not orb_tiers.is_empty() else 1
	if orb_tiers.is_empty():
		orb_tiers.append("amber_orb")

	if is_instance_valid(player):
		player.set_movement_locked(true)

	heal_started.emit(party_cnt)

	var tray: HealingTray = stage.medbay_healing_tray if (is_instance_valid(stage) and is_instance_valid(stage.medbay_healing_tray)) else null
	if is_instance_valid(stage):
		stage.play_medbay_heal_lights(party_cnt, orb_tiers)
	elif is_instance_valid(tray):
		tray.play_heal_sequence(party_cnt, orb_tiers)

	# Restore party stats + statuses while strictly preserving Pokérus
	var scene_path := ""
	if is_instance_valid(host_node) and host_node.is_inside_tree() and host_node.get_tree().current_scene != null:
		scene_path = host_node.get_tree().current_scene.scene_file_path
	restore_party_preserving_pokerus(scene_path, respawn_pos, spot_name, not skip_visual_wait)

	var pokerus_alert := false
	if GameState != null and GameState.check_and_trigger_medbay_pokerus_alert():
		pokerus_alert = true

	if not skip_visual_wait and is_instance_valid(host_node) and host_node.is_inside_tree():
		# Wait until orbs place (~0.06s * N), jingle plays cleanly synced with 2 golden-green pulses!
		var jingle_delay: float = clampf(float(party_cnt) * STAGGER_PER_ORB_SEC + 0.04, 0.10, 0.40)
		await host_node.get_tree().create_timer(jingle_delay).timeout
		if AudioManager != null:
			AudioManager.play_jingle("heal_party")
		else:
			BattleSFX.play_heal_chime(host_node)

		var remaining_wait: float = maxf(0.15, TOTAL_SEQUENCE_SEC - jingle_delay)
		await host_node.get_tree().create_timer(remaining_wait).timeout
	else:
		# Headless/instant mode: play jingle hook and leave tray clean
		if AudioManager != null:
			AudioManager.play_jingle("heal_party")
		if is_instance_valid(tray) and skip_visual_wait:
			tray.clear_tray()

	# Nurse's quick friendly bow + crisp toast + immediate player release!
	if is_instance_valid(stage):
		stage.play_nurse_bow()

	var toast_txt := "Your partners are already in top shape!" if was_healthy else "All healed up!"
	if not skip_visual_wait and is_instance_valid(host_node) and host_node.is_inside_tree():
		show_crisp_heal_toast(host_node, toast_txt, callout_font)

	if is_instance_valid(player) and not pokerus_alert:
		player.set_movement_locked(false)

	_busy = false
	heal_completed.emit(party_cnt, was_healthy)
	return {
		"party_count": party_cnt,
		"was_already_healthy": was_healthy,
		"toast_text": toast_txt,
		"pokerus_alert": pokerus_alert,
	}


func show_crisp_heal_toast(host_node: Node, text: String, font_override: Font = null) -> void:
	if not is_instance_valid(host_node) or not host_node.is_inside_tree():
		return
	if is_instance_valid(_active_toast_layer):
		_active_toast_layer.queue_free()
		_active_toast_layer = null

	var layer := CanvasLayer.new()
	layer.name = "MedBayHealToastLayer"
	layer.layer = 68
	host_node.add_child(layer)
	_active_toast_layer = layer

	var pill := PanelContainer.new()
	pill.name = "MedBayHealToastPill"
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.anchor_left = 0.5
	pill.anchor_right = 0.5
	pill.anchor_top = 1.0
	pill.anchor_bottom = 1.0
	pill.offset_left = -102.0
	pill.offset_right = 102.0
	pill.offset_top = -48.0
	pill.offset_bottom = -26.0

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.14, 0.92)
	sb.border_color = Color("#96E878")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.anti_aliasing = false
	pill.add_theme_stylebox_override("panel", sb)
	layer.add_child(pill)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fnt: Font = font_override
	if fnt == null and ResourceLoader.exists("res://assets/fonts/pokemon_bw2_bold.ttf"):
		fnt = ResourceLoader.load("res://assets/fonts/pokemon_bw2_bold.ttf") as Font
	if fnt != null:
		lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color("#F5F9EE"))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.06, 1.0))
	lbl.add_theme_constant_override("outline_size", 2)
	pill.add_child(lbl)

	pill.modulate.a = 0.0
	var close_toast := func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
		if _active_toast_layer == layer:
			_active_toast_layer = null
	var tw := layer.create_tween()
	tw.tween_property(pill, "modulate:a", 1.0, 0.14)
	tw.tween_interval(TOAST_HOLD_SEC)
	tw.tween_property(pill, "modulate:a", 0.0, 0.24)
	tw.tween_callback(close_toast)
	HD2DDialogueBox.attach_dismiss_on_confirm(layer, tw, close_toast)
