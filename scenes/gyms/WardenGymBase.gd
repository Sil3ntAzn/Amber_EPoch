class_name WardenGymBase
extends BuildingInterior

## Reusable Pokémon-Style Warden Gym Base Class (res://scenes/gyms/WardenGymBase.gd).
## Shared across all 8 Kindle Isles Warden Trial Gyms:
##  1. Indoor Elemental Crest Header: hides outdoor weather/sun/raindrop icons in OverworldHUD
##     and shows the Gym's Elemental Crest emblem beside the arena title.
##  2. Classic Gym Lobby: Trial Guide NPC (type-matchup hint + free Amber Tonic on first visit)
##     and twin Carved Trial Statues listing certified challengers (auto-updating with player name!).
##  3. Persistent Puzzle Architecture: saves puzzle_switches_solved in StoryFlags, plays stone-rumble
##     SFX + micro camera shake when bridges/gates unlock, supports pushable boulders & pressure sockets,
##     provides a softlock-proof [R] Reset Puzzle pedestal & hotkey, and supports Trainer [!] alerts.

signal gym_switch_solved(switch_id: String, solved_count: int, total_count: int)
signal gym_puzzle_reset
signal gym_guide_gift_claimed(item_id: String)

@export var gym_title: String = "TECTONIC QUARRY GYM"
@export var gym_subtitle: String = "WARDEN MONTY - ROCK / GROUND"
@export var gym_element: String = "rock"
@export var warden_display_name: String = "Warden Monty"
@export var trial_badge_name: String = "Basalt Emblem"
@export var guide_gift_item_id: String = "amber_tonic"
@export var guide_gift_display_name: String = "Amber Tonic"
@export var guide_type_hint: String = "Water, Grass, and Fighting moves shatter Rock and Ground foes! Push the cracked basalt boulders onto the recessed Amber Plates to raise the stone bridges!"
@export var prior_challengers: PackedStringArray = PackedStringArray(["Rival Rory"])
@export var puzzle_progress_verb: String = "PLATES LOCKED"
@export var puzzle_cleared_verb: String = "BRIDGES RAISED"
@export var puzzle_total_switches: int = 3

var gym_guide_npc: Node2D = null
var trial_statues: Array[Node2D] = []
var reset_pedestal: Node2D = null
var push_boulders: Array[Node2D] = []
var puzzle_bridges: Dictionary = {} # bridge_id -> Dictionary { "body": StaticBody2D, "col": CollisionShape2D, "raised": bool, "rect": Rect2 }
var puzzle_switches_solved: Dictionary = {} # switch_id -> bool

var _gym_dlg_layer: CanvasLayer = null
var _gym_dlg_lines: PackedStringArray = PackedStringArray()
var _gym_dlg_speaker: String = ""
var _gym_dlg_portrait: String = ""
var _gym_dlg_idx: int = 0
var _gym_dlg_typing: bool = false
var _gym_dlg_chars: float = 0.0
var _gym_dlg_lockout: float = 0.0
var _gym_dlg_body_lbl: Label = null
var _gym_dlg_speaker_lbl: Label = null
var _gym_dlg_caret: Control = null
var _gym_progress_pill: PanelContainer = null
var _gym_progress_lbl: Label = null
var _shake_timer: float = 0.0
var _shake_strength: float = 0.0


func _ready() -> void:
	interior_preset = "trial_arena"
	allow_follower = true
	_load_persisted_puzzle_switches()
	super._ready()
	_refresh_gym_progress_pill(puzzle_total_switches)
	if WeatherManager != null:
		WeatherManager.on_interior_entered()
	call_deferred("trigger_overleveled_flex_check")


func _exit_tree() -> void:
	_close_gym_dialogue()
	if GagEncounterManager != null and GagEncounterManager.has_method("dismiss_npc_reaction_banner"):
		GagEncounterManager.dismiss_npc_reaction_banner()


func trigger_overleveled_flex_check() -> Dictionary:
	## Systemic overleveled_flex gag: entering Trial #1 with a Lv.25+ creature triggers a one-time
	## break-character Trial Guide Clyde reaction banner without locking movement or breaking QA sims.
	if GagEncounterManager == null:
		return { "triggered": false }
	var res := GagEncounterManager.check_trial_1_overleveled_flex(trial_id)
	if bool(res.get("triggered", false)):
		var lines: PackedStringArray = res.get("lines", PackedStringArray()) as PackedStringArray
		var msg := " ".join(lines) if not lines.is_empty() else "Did you clear out the entire Triassic Basin before coming here?!"
		GagEncounterManager.show_npc_reaction_banner("TRIAL GUIDE CLYDE", msg, "trial_guide", 4.5)
	return res


func _get_extra_diorama_refs() -> Dictionary:
	var out: Dictionary = {
		"gym_ref": self,
		"gym_boulders": push_boulders,
		"gym_bridges": puzzle_bridges,
	}
	if has_method("get_activated_plate_count"):
		out["gym_plates"] = get("pressure_plates")
	return out


func _mount_interior_zone_ribbon() -> void:
	## Overrides BuildingInterior ribbon to guarantee ZERO outdoor sun/raindrop weather icons indoors,
	## displaying the Trial's crisp pixel-art Elemental Crest icon right beside the Gym title!
	if get_node_or_null("InteriorRibbonHUD") != null:
		return
	var hud := CanvasLayer.new()
	hud.name = "InteriorRibbonHUD"
	hud.layer = 36
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hud.add_child(root)

	var ribbon := ZoneBannerRibbon.new()
	ribbon.name = "ZoneLocationRibbon"
	root.add_child(ribbon)
	ribbon.setup_banner(gym_title, gym_subtitle, ZoneBannerRibbon.DEFAULT_ACCENT, true, gym_element)

	var hint_bar := ZoneBannerRibbon.create_control_hint_bar(
		"[WASD] Move • [E] Interact • [R] Reset Puzzle • [ESC] Menu",
		player,
		ZoneBannerRibbon.DEFAULT_ACCENT
	)
	root.add_child(hint_bar)

	# Carved-Basalt Top-Right Gym Switch Progress Pill (gives crisp live switch/bridge feedback!)
	_gym_progress_pill = PanelContainer.new()
	_gym_progress_pill.name = "GymPuzzleProgressPill"
	_gym_progress_pill.anchor_left = 1.0
	_gym_progress_pill.anchor_right = 1.0
	_gym_progress_pill.offset_left = -128.0
	_gym_progress_pill.offset_right = -8.0
	_gym_progress_pill.offset_top = 8.0
	_gym_progress_pill.offset_bottom = 26.0
	_gym_progress_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	_gym_progress_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MesozoicUIStyle.apply_carved_basalt_pill(_gym_progress_pill, MesozoicUIStyle.COL_AMBER_GOLD, 8.0, 3.0)
	root.add_child(_gym_progress_pill)

	_gym_progress_lbl = Label.new()
	_gym_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gym_progress_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gym_progress_lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	_gym_progress_lbl.add_theme_font_size_override("font_size", 6)
	_gym_progress_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	_gym_progress_pill.add_child(_gym_progress_lbl)
	_refresh_gym_progress_pill(puzzle_total_switches)


func _refresh_gym_progress_pill(total_switches: int = -1) -> void:
	if not is_instance_valid(_gym_progress_lbl):
		return
	var target_n: int = total_switches if total_switches > 0 else maxi(1, puzzle_total_switches)
	var solved := puzzle_switches_solved.size()
	if solved >= target_n:
		_gym_progress_lbl.text = "★ WARDEN ACCESS" if chamber_complete() else "↑ INNER CHAMBER"
		_gym_progress_lbl.add_theme_color_override("font_color", Color("#76F0A4"))
	else:
		_gym_progress_lbl.text = "%s: %d / %d" % [puzzle_progress_verb, solved, target_n]
		_gym_progress_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)


func _load_persisted_puzzle_switches() -> void:
	puzzle_switches_solved.clear()
	if GameState == null or trial_id.is_empty():
		return
	var raw: Variant = GameState.get_flag(StoryFlags.get_gym_puzzle_flag(trial_id), {})
	if raw is Dictionary:
		for k in (raw as Dictionary).keys():
			if bool((raw as Dictionary)[k]):
				puzzle_switches_solved[str(k)] = true
	elif raw is Array:
		for item in (raw as Array):
			puzzle_switches_solved[str(item)] = true


func _persist_puzzle_switches() -> void:
	if GameState == null or trial_id.is_empty():
		return
	GameState.set_flag(StoryFlags.get_gym_puzzle_flag(trial_id), puzzle_switches_solved.duplicate(true), false)


func mark_puzzle_switch_solved(switch_id: String, total_switches: int = 3) -> bool:
	var key := switch_id.strip_edges().to_lower()
	if key.is_empty() or bool(puzzle_switches_solved.get(key, false)):
		return false
	puzzle_switches_solved[key] = true
	_persist_puzzle_switches()
	_refresh_gym_progress_pill(total_switches)
	trigger_stone_rumble_feedback(0.24, 0.14)
	gym_switch_solved.emit(key, puzzle_switches_solved.size(), total_switches)
	return true


func is_puzzle_switch_solved(switch_id: String) -> bool:
	return bool(puzzle_switches_solved.get(switch_id.strip_edges().to_lower(), false))


func trigger_stone_rumble_feedback(duration: float = 0.24, strength: float = 0.14) -> void:
	## Plays tactile stone-rumble SFX + micro HD-2D camera shake when a bridge or stone gate unlocks!
	_shake_timer = maxf(_shake_timer, duration)
	_shake_strength = maxf(_shake_strength, strength)
	if AudioManager != null:
		AudioManager.play_sfx("sfx_wall_crack_warn", 0.03, -2.5)
	else:
		BattleSFX.play_cue("hit_heavy", self)


func get_statue_challenger_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for base_n in prior_challengers:
		names.append(base_n)
	if GameState != null and _is_this_gym_cleared():
		var p_name := GameState.trainer_name if not GameState.trainer_name.strip_edges().is_empty() else "Aurora"
		if not names.has(p_name):
			names.append(p_name)
	return names


func _is_this_gym_cleared() -> bool:
	if GameState == null or trial_id.is_empty():
		return false
	if GameState.is_trial_cleared(trial_id):
		return true
	if trial_id == "trial_01_taro" and bool(GameState.get_flag(StoryFlags.APEX_TRIAL_1_CLEARED, false)):
		return true
	return false


func build_trial_guide_npc(pos: Vector2, parent_node: Node) -> Node2D:
	var npc := _GymGuideNPC.new()
	npc.name = "GymTrialGuideNPC"
	npc.position = pos
	npc.owner_gym = self
	npc.set_meta("character_role", "trial_guide")
	npc.set_meta("base_facing", Vector2.RIGHT)
	parent_node.add_child(npc)
	gym_guide_npc = npc
	return npc


func build_trial_statue(statue_name: String, pos: Vector2, parent_node: Node) -> Node2D:
	var st := _GymTrialStatue.new()
	st.name = statue_name
	st.position = pos
	st.owner_gym = self
	parent_node.add_child(st)
	trial_statues.append(st)
	return st


func build_reset_puzzle_pedestal(pos: Vector2, parent_node: Node) -> Node2D:
	var ped := _GymResetPedestal.new()
	ped.name = "PuzzleResetPedestal"
	ped.position = pos
	ped.owner_gym = self
	parent_node.add_child(ped)
	reset_pedestal = ped
	return ped


func register_gym_bridge(bridge_id: String, center_pos: Vector2, size_px: Vector2, parent_node: Node, initially_raised: bool = false) -> Dictionary:
	var body := StaticBody2D.new()
	body.name = "GymChasmBarrier_%s" % bridge_id
	body.position = center_pos
	body.collision_layer = 2
	body.collision_mask = 0
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size_px
	col.shape = sh
	col.disabled = initially_raised
	body.add_child(col)
	parent_node.add_child(body)
	var rec := {
		"id": bridge_id,
		"body": body,
		"col": col,
		"raised": initially_raised,
		"rect": Rect2(center_pos - size_px * 0.5, size_px),
	}
	puzzle_bridges[bridge_id] = rec
	return rec


func set_gym_bridge_raised(bridge_id: String, raised: bool) -> void:
	if not puzzle_bridges.has(bridge_id):
		return
	var rec: Dictionary = puzzle_bridges[bridge_id] as Dictionary
	rec["raised"] = raised
	var col := rec.get("col") as CollisionShape2D
	if is_instance_valid(col):
		col.set_deferred("disabled", raised)
		col.disabled = raised
	if is_instance_valid(_trial_hd2d_stage) and _trial_hd2d_stage.has_method("set_gym_bridge_visual_raised"):
		_trial_hd2d_stage.call("set_gym_bridge_visual_raised", bridge_id, raised)


func is_gym_bridge_raised(bridge_id: String) -> bool:
	if not puzzle_bridges.has(bridge_id):
		return false
	return bool((puzzle_bridges[bridge_id] as Dictionary).get("raised", false))


func interact_trial_guide() -> void:
	var gift_flag := StoryFlags.get_gym_guide_gift_flag(trial_id)
	var already_claimed := GameState != null and bool(GameState.get_flag(gift_flag, false))
	var p_name := GameState.trainer_name if (GameState != null and not GameState.trainer_name.is_empty()) else "Aurora"
	var lines: PackedStringArray = PackedStringArray()
	if _is_this_gym_cleared():
		lines.append("Incredible victory, %s! Your name is carved right onto the Trial Statues beside the entrance!" % p_name)
		lines.append("With the %s in hand, your partners are ready for anything deeper in the Kindle Isles!" % trial_badge_name)
	elif not already_claimed:
		if GameState != null:
			GameState.bag[guide_gift_item_id] = int(GameState.bag.get(guide_gift_item_id, 0)) + 1
			GameState.set_flag(gift_flag, true, false)
		if AudioManager != null:
			AudioManager.play_jingle("key_item")
		gym_guide_gift_claimed.emit(guide_gift_item_id)
		lines.append("Yo, future Apex Champion! Welcome to %s — take this free %s to keep your squad sharp!" % [gym_title.capitalize(), guide_gift_display_name])
		lines.append("Received 1x %s! (Restores 50 HP — placed in your Bag.)" % guide_gift_display_name)
		lines.append(guide_type_hint)
	else:
		lines.append("Keep pushing forward, %s! Remember: %s" % [p_name, guide_type_hint])
		lines.append("If you ever want to reset the Gym mechanism, press [R] or tap the Reset Pedestal to the east!")
	open_gym_dialogue("TRIAL GUIDE CLYDE", lines, "trial_guide")


func interact_trial_statue() -> void:
	var challengers := get_statue_challenger_names()
	var joined := ", ".join(challengers)
	var lines: PackedStringArray = PackedStringArray([
		"%s — %s" % [gym_title, gym_subtitle],
		"CERTIFIED CHALLENGERS: %s" % joined,
	])
	open_gym_dialogue("CARVED TRIAL STATUE", lines, "")


func reset_unsolved_boulders(show_notice: bool = true) -> void:
	## Softlock-proof reset: returns any unsolved boulders to their starting positions cleanly.
	var moved_any := false
	for b in push_boulders:
		if is_instance_valid(b) and b.has_method("reset_to_origin_if_unsolved"):
			if bool(b.call("reset_to_origin_if_unsolved")):
				moved_any = true
	if moved_any:
		trigger_stone_rumble_feedback(0.16, 0.08)
	elif AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -2.0)
	_refresh_gym_progress_pill(3)
	gym_puzzle_reset.emit()
	if show_notice:
		var msg := (
			"Unsolved quarry boulders rumbled back to their starting pedestals!"
			if moved_any
			else "All quarry boulders are already aligned — no reset needed!"
		)
		open_gym_dialogue("PUZZLE RESET PEDESTAL", PackedStringArray([msg]), "")


func open_gym_dialogue(speaker: String, lines: PackedStringArray, portrait_id: String = "") -> void:
	if lines.is_empty():
		return
	_close_gym_dialogue()
	_gym_dlg_speaker = speaker
	_gym_dlg_lines = lines
	_gym_dlg_portrait = portrait_id
	_gym_dlg_idx = 0
	if is_instance_valid(player):
		player.set_movement_locked(true)

	_gym_dlg_layer = CanvasLayer.new()
	_gym_dlg_layer.name = "GymLobbyDialogueLayer"
	_gym_dlg_layer.layer = 76
	add_child(_gym_dlg_layer)
	MesozoicUIStyle.register_active_dialogue(_gym_dlg_layer)

	var title_f: Font = ZoneBannerRibbon.get_title_font()
	var body_f: Font = ZoneBannerRibbon.get_subtitle_font()

	var panel := PanelContainer.new()
	panel.name = "GymDialoguePanel"
	panel.position = Vector2(10.0, 164.0)
	panel.custom_minimum_size = Vector2(364.0, 66.0)
	panel.size = Vector2(364.0, 66.0)
	panel.clip_contents = true
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 10.0, 8.0)
	_gym_dlg_layer.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	var p_tex := BW2CharacterSprite.load_portrait(portrait_id) if not portrait_id.is_empty() else null
	if p_tex != null:
		var p_frame := PanelContainer.new()
		p_frame.custom_minimum_size = Vector2(46.0, 46.0)
		p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		MesozoicUIStyle.apply_carved_basalt_portrait_frame(p_frame, 3.0)
		hbox.add_child(p_frame)
		var ptr := TextureRect.new()
		ptr.texture = p_tex
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ptr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p_frame.add_child(ptr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	hbox.add_child(vb)

	_gym_dlg_speaker_lbl = Label.new()
	_gym_dlg_speaker_lbl.text = speaker.to_upper()
	_gym_dlg_speaker_lbl.add_theme_font_override("font", title_f)
	_gym_dlg_speaker_lbl.add_theme_font_size_override("font_size", 10)
	_gym_dlg_speaker_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	vb.add_child(_gym_dlg_speaker_lbl)

	_gym_dlg_body_lbl = Label.new()
	_gym_dlg_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gym_dlg_body_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_gym_dlg_body_lbl.clip_text = true
	_gym_dlg_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gym_dlg_body_lbl.add_theme_font_override("font", body_f)
	_gym_dlg_body_lbl.add_theme_font_size_override("font_size", 10)
	_gym_dlg_body_lbl.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
	vb.add_child(_gym_dlg_body_lbl)

	_gym_dlg_caret = MesozoicUIStyle.attach_pulsing_continue_caret(panel, title_f, "[E]", 8, 2.0, 0.0)
	_gym_dlg_caret.visible = false
	_show_gym_dialogue_line()


func _show_gym_dialogue_line() -> void:
	if _gym_dlg_idx < 0 or _gym_dlg_idx >= _gym_dlg_lines.size() or not is_instance_valid(_gym_dlg_body_lbl):
		_close_gym_dialogue()
		return
	var txt := _gym_dlg_lines[_gym_dlg_idx]
	_gym_dlg_body_lbl.text = txt
	_gym_dlg_lockout = 0.20
	var instant := TrainerSettings != null and TrainerSettings.is_instant_text_active()
	if instant or DisplayServer.get_name() == "headless":
		_gym_dlg_typing = false
		_gym_dlg_body_lbl.visible_characters = -1
		if is_instance_valid(_gym_dlg_caret):
			_gym_dlg_caret.visible = true
	else:
		_gym_dlg_typing = true
		_gym_dlg_chars = 0.0
		_gym_dlg_body_lbl.visible_characters = 0
		if is_instance_valid(_gym_dlg_caret):
			_gym_dlg_caret.visible = false


func _close_gym_dialogue() -> void:
	if is_instance_valid(_gym_dlg_layer):
		MesozoicUIStyle.unregister_active_dialogue(_gym_dlg_layer)
		MesozoicUIStyle.mark_dialogue_just_closed()
		_gym_dlg_layer.queue_free()
		_gym_dlg_layer = null
	if is_instance_valid(player):
		player.set_movement_locked(false)


const InnerChamber := preload("res://scenes/gyms/chamber_view.gd")
var chamber: Control


func chamber_complete() -> bool:
	return GameState.is_trial_cleared(trial_id) or bool(GameState.get_flag("inner_room_" + trial_id, false))


func enter_chamber() -> void:
	if chamber_complete() or is_instance_valid(chamber) or not get("is_puzzle_solved"):
		return
	var number := int(trial_id.get_slice("_", 1))
	if number < 1 or number > 8: return
	var view := InnerChamber.new()
	chamber = view
	view.departed.connect(_return_from_chamber, CONNECT_ONE_SHOT)
	view.open(self, number)


func _return_from_chamber(solved: bool) -> void:
	var first := trial_id == "trial_01_taro"
	if is_instance_valid(player):
		player.position = Vector2(0, (-126 if first else -162) if solved else (-60 if first else -96))
		player.set_facing(Vector2.UP if solved else Vector2.DOWN)
		if is_instance_valid(follower):
			follower.position = player.position + Vector2(0, 14)
	if solved:
		GameState.set_flag("inner_room_" + trial_id, true, true)
	_refresh_gym_progress_pill(puzzle_total_switches)


func _process(delta: float) -> void:
	super._process(delta)
	if (is_instance_valid(player) and not player.movement_locked and not get_tree().paused
			and not is_instance_valid(_gym_dlg_layer) and not is_instance_valid(chamber)
			and player.position.y < (-83 if trial_id == "trial_01_taro" else -119)
			and get("is_puzzle_solved") and not chamber_complete()):
		enter_chamber()
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if is_instance_valid(_trial_hd2d_stage) and is_instance_valid(_trial_hd2d_stage.camera):
			if _shake_timer > 0.001:
				var off := Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6), 0.0) * _shake_strength
				_trial_hd2d_stage.camera.h_offset = off.x
				_trial_hd2d_stage.camera.v_offset = off.y
			else:
				_trial_hd2d_stage.camera.h_offset = 0.0
				_trial_hd2d_stage.camera.v_offset = 0.0

	if is_instance_valid(_gym_dlg_layer):
		if _gym_dlg_lockout > 0.0:
			_gym_dlg_lockout = maxf(0.0, _gym_dlg_lockout - delta)
		if _gym_dlg_typing and is_instance_valid(_gym_dlg_body_lbl):
			var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
			_gym_dlg_chars += delta * maxf(14.0, cps)
			if int(_gym_dlg_chars) >= _gym_dlg_body_lbl.text.length():
				_gym_dlg_typing = false
				_gym_dlg_body_lbl.visible_characters = -1
				if is_instance_valid(_gym_dlg_caret):
					_gym_dlg_caret.visible = true
			else:
				_gym_dlg_body_lbl.visible_characters = int(_gym_dlg_chars)


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_gym_dlg_layer):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var adv := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not adv and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
			adv = true
	if not adv and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			adv = true
	if adv:
		get_viewport().set_input_as_handled()
		if _gym_dlg_lockout > 0.0:
			return
		if _gym_dlg_typing:
			_gym_dlg_typing = false
			if is_instance_valid(_gym_dlg_body_lbl):
				_gym_dlg_body_lbl.visible_characters = -1
			if is_instance_valid(_gym_dlg_caret):
				_gym_dlg_caret.visible = true
			_gym_dlg_lockout = 0.16
		else:
			_gym_dlg_idx += 1
			_show_gym_dialogue_line()


func is_blocking_pause_menu() -> bool:
	if is_instance_valid(_gym_dlg_layer):
		return true
	return super.is_blocking_pause_menu()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_gym_dlg_layer):
		return

	# [R] / Gamepad [R3] Reset Puzzle softlock-prevention hotkey anywhere in the Gym (when no menu/dialogue is open)
	var reset_hit := false
	if event is InputEventKey:
		var rk := event as InputEventKey
		reset_hit = rk.pressed and not rk.echo and rk.keycode == KEY_R
	elif event is InputEventJoypadButton:
		var rjb := event as InputEventJoypadButton
		reset_hit = rjb.pressed and rjb.button_index == JOY_BUTTON_RIGHT_STICK
	if reset_hit:
		if not MesozoicUIStyle.is_any_dialogue_open() and (GameState == null or not GameState.is_pause_menu_open) and (not is_instance_valid(player) or not player.movement_locked):
			get_viewport().set_input_as_handled()
			reset_unsolved_boulders(true)


class _GymGuideNPC extends StaticBody2D:
	var owner_gym: WardenGymBase = null

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 12.0)
		col.shape = sh
		add_child(col)

	func interact(_player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_gym):
			owner_gym.interact_trial_guide()


class _GymTrialStatue extends StaticBody2D:
	var owner_gym: WardenGymBase = null

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(18.0, 16.0)
		col.shape = sh
		add_child(col)

	func interact(_player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_gym):
			owner_gym.interact_trial_statue()


class _GymResetPedestal extends StaticBody2D:
	var owner_gym: WardenGymBase = null

	func _ready() -> void:
		collision_layer = 2
		collision_mask = 0
		if not is_in_group("interactables"):
			add_to_group("interactables")
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(16.0, 16.0)
		col.shape = sh
		add_child(col)

	func interact(_player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_gym):
			owner_gym.reset_unsolved_boulders(true)
