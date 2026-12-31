class_name WheelwrightNPC
extends StaticBody2D

## Master Cog — Relocated Basalt Wheelworks Wheelwright in Town #2 (Galvona City, MISSION_PALEO_BIKE).
## 4-Step Iconic Pokémon 1,000,000G Gag + Preservation Society Bike Heist:
##   1. Pitch: 1,000,000G gag (Buy: 1,000,000G / Too Rich For Me!) with top-right YOUR GOLD wallet pill (capped at 999,999G).
##   2. Heist Cutscene (AmberSyndicateHeist): Two Preservation Society Grunts dash in (!), snatch the Amber-Drive Paleo-Bike
##      right off the display stand, boast about hauling stolen fossils faster than the Wardens, and sprint east
##      (StoryFlags.BIKE_HEIST_ACTIVE = true, MISSION_PALEO_BIKE active).
##   3. Showdown: Player corners the Grunts at Galvona's east plaza (PaleoBikeQuest -> 1v1/2v2 battle w/ VS Banner).
##   4. Reward: Returning restores the shop, sets BIKE_HEIST_CLEARED = true & OWN_PALEO_BIKE = true (KEY_PALEO_BIKE),
##      plays Key Item Fanfare, and Master Cog gifts the Paleo-Bike for free!

signal gag_choice_opened
signal gag_choice_selected(choice_id: String, afforded: bool)
signal heist_cutscene_started
signal heist_bike_snatched
signal heist_grunts_fled
signal wheelwright_met
signal paleo_bike_unlocked
signal key_item_modal_opened(item_id: String)
signal dialogue_closed

const BIKE_GAG_PRICE: int = 1000000
const INPUT_LOCKOUT_SEC: float = 0.25

@export var npc_id: String = "basalt_wheelwright_master_cog"
@export var wheelwright_name: String = "Master Cog"
@export var facing_dir: Vector2 = Vector2.DOWN
@export var pixel_font: Font

var char_sprite: BW2CharacterSprite = null

var _active_player: OverworldPlayer = null
var _dlg_layer: CanvasLayer = null
var _speaker_lbl: Label = null
var _body_lbl: Label = null
var _chevron_lbl: Control = null
var _portrait_rect: TextureRect = null
var _wallet_pill: PanelContainer = null
var _wallet_lbl: Label = null
var _choice_panel: PanelContainer = null
var _choice_btns: Array[Button] = []
var _choice_idx: int = 0
var _modal_layer: CanvasLayer = null

var _dlg_active: bool = false
var _choice_active: bool = false
var _modal_active: bool = false
var _is_typing: bool = false
var _visible_chars: float = 0.0
var _input_lockout: float = 0.0
var _chevron_bob_t: float = 0.0

var _stage_mode: String = ""
var _lines: Array[Dictionary] = [] # { "speaker", "role", "accent", "text", "event" }
var _line_idx: int = 0
var _choice_trigger_line: int = -1
var _choice_resolved: bool = false
var _last_choice_id: String = ""
var _last_afforded: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 4
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("wheelwright_npcs"):
		add_to_group("wheelwright_npcs")
	if not is_in_group("bicycle_mechanics"):
		add_to_group("bicycle_mechanics")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 12.0)
		col.shape = sh
		add_child(col)

	char_sprite = BW2CharacterSprite.new()
	char_sprite.name = "WheelwrightCharacterSprite"
	char_sprite.target_height_px = 28.0
	add_child(char_sprite)
	if not char_sprite.set_character_role("master_cog"):
		char_sprite.set_character_role("ranger")
	char_sprite.set_facing_dir(facing_dir)


func get_quest_phase() -> String:
	if GameState == null:
		return "pre_starter"
	if bool(GameState.get_flag(GameState.StoryFlags.OWN_PALEO_BIKE, false)):
		return "post_bike"
	if PaleoBikeQuest.is_bike_recovered_ready_for_turn_in():
		return "turn_in_bike"
	if bool(GameState.get_flag(GameState.StoryFlags.BIKE_HEIST_ACTIVE, false)) or bool(GameState.get_flag(GameState.StoryFlags.MET_WHEELWRIGHT, false)):
		return "heist_active"
	if bool(GameState.get_flag(GameState.StoryFlags.HAS_STARTER, false)) or not GameState.party.is_empty():
		return "pitch_1m_gag"
	return "pre_starter"


func should_show_gift_cue() -> bool:
	if is_dialogue_open():
		return false
	var phase := get_quest_phase()
	return phase == "pitch_1m_gag" or phase == "turn_in_bike"


func get_cue_glyph() -> String:
	var phase := get_quest_phase()
	if phase == "turn_in_bike" or phase == "pitch_1m_gag":
		return "!"
	return "?"


func is_dialogue_open() -> bool:
	return _dlg_active or _choice_active or _modal_active


func is_choice_open() -> bool:
	return _choice_active


func is_wallet_pill_visible() -> bool:
	return is_instance_valid(_wallet_pill) and _wallet_pill.visible


func get_wallet_pill_text() -> String:
	return _wallet_lbl.text if is_instance_valid(_wallet_lbl) else ""


func is_key_item_modal_open() -> bool:
	return _modal_active


func _mk_line(speaker: String, role: String, accent: Color, text: String, event_tag: String = "") -> Dictionary:
	return { "speaker": speaker, "role": role, "accent": accent, "text": text, "event": event_tag }


func interact(player: OverworldPlayer = null) -> Dictionary:
	if is_dialogue_open():
		return { "ok": false, "reason": "busy", "phase": _stage_mode }
	_active_player = player
	if is_instance_valid(player) and is_instance_valid(char_sprite):
		var d := player.global_position - global_position
		if d.length_squared() > 1.0:
			facing_dir = d.normalized()
			char_sprite.set_facing_dir(facing_dir)

	_stage_mode = get_quest_phase()
	_choice_resolved = false
	_choice_trigger_line = -1
	_last_choice_id = ""
	_last_afforded = false
	_lines.clear()

	var cog_col := Color("#FFB84D")
	match _stage_mode:
		"pre_starter":
			_lines = [
				_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "Whoa there, kid—watch the grease! Grab a partner from Prof. von Valencius first, then come back to see my flagship rig!"),
			]
		"pitch_1m_gag":
			_lines = [
				_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "Welcome to Basalt Wheelworks! Made it all the way to Fernhollow on foot? Ready to upgrade your stride?"),
				_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "Feast your eyes on the All-Terrain AMBER-DRIVE PALEO-BIKE! Built to outrun a charging raptor—yours today for just ₽1,000,000!"),
			]
			_choice_trigger_line = 1
		"heist_active":
			_lines = [
				_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "Those Preservation Society crooks sprinted straight toward Fernhollow's east plaza with my PALEO-BIKE!"),
				_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "Corner them before they haul it out of town—I'm counting on you, kid!"),
			]
		"turn_in_bike":
			_lines = [
				_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "My flagship PALEO-BIKE—not a single scratch on the amber-alloy frame! You really sent those Preservation Society grunts packing!"),
				_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "Forget the million—anyone who can out-battle the Preservation Society deserves to ride this!"),
			]
		_:
			_lines = [
				_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "She handles like a dream, doesn't she? Tap [B] outdoors to ride, [SPACE] to Acro-Hop, and blast up muddy slopes & amber jump ramps!"),
				_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "Just remember Prof. von Valencius's rule—no cycling indoors!"),
			]

	if AudioManager != null:
		AudioManager.play_ui_sfx("confirm")

	if DisplayServer.get_name() == "headless":
		_dlg_active = true
		_line_idx = 0
		if _stage_mode == "pitch_1m_gag":
			_open_dialogue_ui()
			_line_idx = 1
			_finish_line_instantly()
		elif _stage_mode == "turn_in_bike":
			_complete_bike_reward(false)
			_dlg_active = false
		else:
			_dlg_active = false
		return {
			"ok": true,
			"phase": _stage_mode,
			"choice_open": _choice_active,
			"wallet_pill_visible": is_wallet_pill_visible(),
			"wallet_pill_text": get_wallet_pill_text(),
			"gifted_bicycle": _stage_mode == "turn_in_bike",
		}

	_open_dialogue_ui()
	return {
		"ok": true,
		"phase": _stage_mode,
		"choice_open": _choice_active,
		"wallet_pill_visible": is_wallet_pill_visible(),
		"gifted_bicycle": false,
	}


func trigger_heist_from_display_bike(player: OverworldPlayer = null) -> Dictionary:
	## Allows approaching/inspecting the Display Bike to kick off Master Cog's 1,000,000G pitch & heist!
	if get_quest_phase() == "pitch_1m_gag":
		return interact(player)
	return { "ok": false, "phase": get_quest_phase() }


func choose_gag_option(choice_id: String) -> Dictionary:
	## Step 1 -> Step 2 transition:
	## Resolves the 1,000,000G Pokémon gag (always unaffordable due to 999,999G cap!), then immediately
	## launches the live AmberSyndicateHeist cutscene where two Grunts dash in and steal the Paleo-Bike!
	if _stage_mode != "pitch_1m_gag" or _choice_resolved:
		return { "ok": false, "reason": "not_in_gag_choice" }

	_choice_resolved = true
	_choice_active = false
	_last_choice_id = choice_id.strip_edges().to_lower()
	var wallet: int = GameState.gold if GameState != null else 0
	_last_afforded = (_last_choice_id == "buy" and wallet >= BIKE_GAG_PRICE)

	var formatted_pd := GameState.format_pokedollars(wallet) if GameState != null else ("₽%d" % wallet)
	var reaction_line: String
	if _last_choice_id == "buy":
		if wallet >= GameState.MAX_GOLD:
			reaction_line = "Whoa—your wallet's maxed right at ₽999,999! Still ₽1 short of ₽1,000,000, kid—rules are rules!"
		else:
			reaction_line = "Hahaha! Checked your wallet, huh? At %s you're a few hundred thousand short of ₽1,000,000!" % formatted_pd
	else:
		reaction_line = "Hahaha, thought so! Nobody in the Triassic Basin carries ₽1,000,000 in their pockets—"

	var cog_col := Color("#FFB84D")
	var grunt_a_col := Color("#FF7B38")
	var grunt_b_col := Color("#FFA648")
	var followup: Array[Dictionary] = [
		_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, reaction_line),
		_mk_line("SOCIETY GRUNT A", "korr", grunt_a_col, "Hold it right there! That AMBER-DRIVE PALEO-BIKE is coming with us!", "heist_dash_in"),
		_mk_line("SOCIETY GRUNT B", "korr", grunt_b_col, "With this turbo rig, we'll haul stolen fossils out of Fernhollow faster than the Wardens can blink! Smell ya later, pops!", "heist_snatch_bike"),
		_mk_line("MASTER COG  •  BASALT WHEELWORKS", "master_cog", cog_col, "Hey—stop them! They just snatched the PALEO-BIKE right off the stand and bolted toward the east plaza! Please, chase them down!", "heist_flee_east"),
	]

	if is_instance_valid(_choice_panel):
		_choice_panel.visible = false
	if AudioManager != null:
		AudioManager.play_ui_sfx("confirm" if _last_choice_id == "too_rich" else "cancel")

	if is_instance_valid(_wallet_pill):
		_wallet_pill.hide()
	gag_choice_selected.emit(_last_choice_id, _last_afforded)
	_activate_bike_heist_quest()

	if DisplayServer.get_name() == "headless":
		heist_cutscene_started.emit()
		heist_bike_snatched.emit()
		heist_grunts_fled.emit()
		_close_dialogue_ui(true)
		return {
			"ok": true,
			"choice_id": _last_choice_id,
			"afforded": _last_afforded,
			"reaction": reaction_line,
			"bike_heist_active": true,
			"met_wheelwright": true,
		}

	_lines = followup
	_line_idx = 0
	_choice_trigger_line = -1
	_display_current_line()
	return {
		"ok": true,
		"choice_id": _last_choice_id,
		"afforded": _last_afforded,
		"reaction": reaction_line,
		"bike_heist_active": true,
		"met_wheelwright": true,
	}


func _activate_bike_heist_quest() -> void:
	if GameState != null:
		GameState.set_flag(GameState.StoryFlags.MET_WHEELWRIGHT, true, false)
		GameState.set_flag(GameState.StoryFlags.BIKE_HEIST_ACTIVE, true, false)
	if MissionManager != null and MissionManager.has_method("start_paleo_bike_mission"):
		MissionManager.start_paleo_bike_mission(false)
	wheelwright_met.emit()


func _complete_bike_reward(show_modal: bool = true) -> void:
	if GameState != null:
		GameState.consume_amber_drive_sprocket(false)
		GameState.grant_bicycle(false, not show_modal)
		GameState.set_flag(GameState.StoryFlags.BIKE_HEIST_ACTIVE, false, false)
		GameState.set_flag(GameState.StoryFlags.BIKE_HEIST_CLEARED, true, false)
		GameState.save_game()
	if MissionManager != null and MissionManager.has_method("complete_paleo_bike_mission"):
		MissionManager.complete_paleo_bike_mission(false)
	if AudioManager != null:
		AudioManager.play_jingle("item_get")
	paleo_bike_unlocked.emit()
	if show_modal:
		_open_key_item_obtained_modal()


func force_show_heist_confrontation_for_preview() -> void:
	## Deterministic preview helper for visual verification capture 17_wheelworks_syndicate_heist.png:
	## frames the YOUR GOLD wallet pill, 1,000,000G / PALEO-BIKE! spaced dialogue, active heist confrontation,
	## and hides Master Cog's overhead '!' indicator!
	_stage_mode = "pitch_1m_gag"
	_choice_resolved = false
	_choice_trigger_line = -1
	_lines = [
		_mk_line("SOCIETY GRUNT A", "korr", Color("#FF7B38"), "Hands off the ₽1,000,000 PALEO-BIKE! We're hauling stolen fossils out of Fernhollow faster than the Wardens can blink!", "heist_dash_in"),
	]
	_open_dialogue_ui()
	_line_idx = 0
	_display_current_line()
	_finish_line_instantly()
	if is_instance_valid(_wallet_pill):
		_wallet_pill.visible = true
	if is_instance_valid(_wallet_lbl):
		_wallet_lbl.text = PaleoBikeQuest.format_wallet_pill_text()


# ==============================================================================
# Manual-Advance BW2 × Octopath HD-2D Dialogue Box, Wallet Pill & Choice UI
# ==============================================================================

func _open_dialogue_ui() -> void:
	_close_dialogue_ui(false)
	_dlg_active = true
	_line_idx = 0
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	_set_overworld_hints_visible(false)

	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "WheelwrightDialogueLayer"
	_dlg_layer.layer = 76
	add_child(_dlg_layer)
	MesozoicUIStyle.register_active_dialogue(_dlg_layer)

	var title_f: Font = ZoneBannerRibbon.get_title_font()
	var body_f: Font = ZoneBannerRibbon.get_dialogue_body_font()

	# Shrink-Wrapped Top-Right Carved-Basalt Wallet Pill ("YOUR GOLD: X,XXX G") with crisp 16x16 Gold Coin icon!
	var wallet_anchor := HBoxContainer.new()
	wallet_anchor.name = "WheelwrightWalletAnchor"
	wallet_anchor.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	wallet_anchor.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	wallet_anchor.offset_left = -220.0
	wallet_anchor.offset_right = -10.0
	wallet_anchor.offset_top = 10.0
	wallet_anchor.offset_bottom = 32.0
	wallet_anchor.alignment = BoxContainer.ALIGNMENT_END
	wallet_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_layer.add_child(wallet_anchor)

	_wallet_pill = PanelContainer.new()
	_wallet_pill.name = "WheelwrightWalletPill"
	_wallet_pill.custom_minimum_size = Vector2(0.0, 20.0)
	_wallet_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	_wallet_pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_wallet_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_wallet_pill.visible = (_stage_mode == "pitch_1m_gag")
	MesozoicUIStyle.apply_carved_basalt_pill(_wallet_pill, MesozoicUIStyle.COL_AMBER_GOLD, 9.0, 4.0)
	wallet_anchor.add_child(_wallet_pill)

	var wallet_row := HBoxContainer.new()
	wallet_row.name = "WheelwrightWalletRow"
	wallet_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet_row.add_theme_constant_override("separation", 4)
	_wallet_pill.add_child(wallet_row)

	var coin_icon := TextureRect.new()
	coin_icon.name = "GoldCoinIcon"
	coin_icon.texture = MesozoicUIStyle.make_gold_coin_icon_16()
	coin_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin_icon.custom_minimum_size = Vector2(10.0, 10.0)
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wallet_row.add_child(coin_icon)

	_wallet_lbl = Label.new()
	_wallet_lbl.name = "WheelwrightWalletLabel"
	_wallet_lbl.text = PaleoBikeQuest.format_wallet_pill_text()
	_wallet_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_wallet_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wallet_lbl.add_theme_font_override("font", title_f)
	_wallet_lbl.add_theme_font_size_override("font_size", 9)
	_wallet_lbl.add_theme_color_override("font_color", Color("#FFE08A"))
	_wallet_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.95))
	_wallet_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_wallet_lbl.add_theme_constant_override("shadow_offset_y", 1)
	wallet_row.add_child(_wallet_lbl)

	# Bottom carved-basalt & aged-bronze double-bordered dialogue box with warm corner rivets
	var panel := PanelContainer.new()
	panel.name = "WheelwrightDialoguePanel"
	panel.position = Vector2(10.0, 164.0)
	panel.size = Vector2(364.0, 66.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 10.0, 8.0)
	_dlg_layer.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	var p_frame := PanelContainer.new()
	p_frame.name = "WheelwrightPortraitFrame"
	p_frame.custom_minimum_size = Vector2(48.0, 48.0)
	p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MesozoicUIStyle.apply_carved_basalt_portrait_frame(p_frame, 4.0)
	hbox.add_child(p_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.texture = BW2CharacterSprite.load_portrait("master_cog")
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.custom_minimum_size = Vector2(44.0, 44.0)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_frame.add_child(_portrait_rect)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hbox.add_child(vb)

	var top_row := HBoxContainer.new()
	vb.add_child(top_row)

	_speaker_lbl = Label.new()
	_speaker_lbl.text = "%s  •  BASALT WHEELWORKS" % wheelwright_name.to_upper()
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.add_theme_font_override("font", title_f)
	_speaker_lbl.add_theme_font_size_override("font_size", 10)
	_speaker_lbl.add_theme_color_override("font_color", Color("#FFB84D"))
	_speaker_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.92))
	_speaker_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_speaker_lbl.add_theme_constant_override("shadow_offset_y", 1)
	top_row.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_override("font", body_f)
	_body_lbl.add_theme_font_size_override("font_size", 10)
	_body_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	_body_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.05, 0.90))
	_body_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_body_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(_body_lbl)

	# Bottom-right pulsing/bobbing amber continue caret (PRESET_BOTTOM_RIGHT, 12px display inset!)
	_chevron_lbl = MesozoicUIStyle.attach_pulsing_continue_caret(panel, title_f, "[E]", 8, 4.0, 2.0)
	_chevron_lbl.visible = false

	# Floating 2-Option 1,000,000G Choice Panel in matching carved-basalt & aged-bronze double frame
	_choice_panel = PanelContainer.new()
	_choice_panel.name = "WheelwrightPriceChoicePanel"
	_choice_panel.position = Vector2(214.0, 110.0)
	_choice_panel.size = Vector2(160.0, 52.0)
	_choice_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_choice_panel.visible = false
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(_choice_panel, 7.0, 6.0)
	_dlg_layer.add_child(_choice_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 4)
	_choice_panel.add_child(cvb)

	_choice_btns.clear()
	var opts: Array[Dictionary] = [
		{ "id": "buy", "label": "Buy: ₽1,000,000" },
		{ "id": "too_rich", "label": "Too Rich For Me!" },
	]
	for oi in range(opts.size()):
		var opt := opts[oi]
		var btn := Button.new()
		btn.text = str(opt["label"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(146.0, 18.0)
		btn.add_theme_font_override("font", title_f)
		btn.add_theme_font_size_override("font_size", 10)
		btn.add_theme_color_override("font_color", Color("#F5EFE6"))
		btn.add_theme_color_override("font_hover_color", Color("#FFE08A"))
		btn.add_theme_color_override("font_focus_color", Color("#FFE08A"))
		var cap_id: String = str(opt["id"])
		var cap_i: int = oi
		btn.mouse_entered.connect(func() -> void:
			_choice_idx = cap_i
			_refresh_choice_styles()
		)
		btn.pressed.connect(func() -> void:
			if _choice_active:
				choose_gag_option(cap_id)
		)
		cvb.add_child(btn)
		_choice_btns.append(btn)

	_display_current_line()


func _display_current_line() -> void:
	if _line_idx < 0 or _line_idx >= _lines.size() or not is_instance_valid(_body_lbl):
		return
	var entry: Dictionary = _lines[_line_idx]
	if is_instance_valid(_speaker_lbl):
		_speaker_lbl.text = str(entry.get("speaker", "MASTER COG"))
		_speaker_lbl.add_theme_color_override("font_color", entry.get("accent", Color("#FFB84D")) as Color)
	if is_instance_valid(_portrait_rect):
		var role_id := str(entry.get("role", "master_cog"))
		var ptex := BW2CharacterSprite.load_portrait(role_id)
		if ptex != null:
			_portrait_rect.texture = ptex

	var ev_tag := str(entry.get("event", ""))
	if ev_tag == "heist_dash_in":
		if AudioManager != null:
			AudioManager.trigger_trainer_sight()
		heist_cutscene_started.emit()
	elif ev_tag == "heist_snatch_bike":
		if AudioManager != null:
			AudioManager.play_ui_sfx("cancel")
		heist_bike_snatched.emit()
	elif ev_tag == "heist_flee_east":
		heist_grunts_fled.emit()

	var txt := str(entry.get("text", ""))
	_body_lbl.text = txt
	_input_lockout = INPUT_LOCKOUT_SEC
	var instant_mode := TrainerSettings != null and TrainerSettings.is_instant_text_active()
	var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	if instant_mode or cps <= 0.0 or cps >= 500.0 or txt.is_empty():
		_finish_line_instantly()
	else:
		_is_typing = true
		_visible_chars = 0.0
		_body_lbl.visible_characters = 0
		if is_instance_valid(_chevron_lbl):
			_chevron_lbl.visible = false


func _finish_line_instantly() -> void:
	_is_typing = false
	_input_lockout = INPUT_LOCKOUT_SEC
	if is_instance_valid(_body_lbl):
		_body_lbl.visible_characters = -1
	if _stage_mode == "pitch_1m_gag" and not _choice_resolved and _line_idx == _choice_trigger_line:
		_show_gag_choice_panel()
	elif is_instance_valid(_chevron_lbl):
		_chevron_lbl.visible = true


func _show_gag_choice_panel() -> void:
	if not is_instance_valid(_choice_panel):
		return
	_choice_active = true
	_choice_idx = 0
	_choice_panel.visible = true
	if is_instance_valid(_wallet_pill):
		_wallet_pill.visible = true
	if is_instance_valid(_wallet_lbl):
		_wallet_lbl.text = PaleoBikeQuest.format_wallet_pill_text()
	if is_instance_valid(_chevron_lbl):
		_chevron_lbl.visible = false
	_refresh_choice_styles()
	if not _choice_btns.is_empty() and is_instance_valid(_choice_btns[0]):
		_choice_btns[0].grab_focus()
	gag_choice_opened.emit()


func _refresh_choice_styles() -> void:
	for i in range(_choice_btns.size()):
		var b := _choice_btns[i]
		if not is_instance_valid(b):
			continue
		var sel := (i == _choice_idx)
		var base_lbl := "Buy: ₽1,000,000" if i == 0 else "Too Rich For Me!"
		b.text = ("▸ " if sel else "  ") + base_lbl
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.20, 0.16, 0.09, 0.96) if sel else Color(0.10, 0.12, 0.17, 0.92)
		sb.border_color = Color("#FFB84D") if sel else Color(0.32, 0.36, 0.44, 0.72)
		sb.anti_aliasing = false
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(2)
		sb.content_margin_left = 5.0
		sb.content_margin_right = 5.0
		sb.content_margin_top = 1.0
		sb.content_margin_bottom = 1.0
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("focus", sb)
		b.add_theme_color_override("font_color", Color("#FFE08A") if sel else Color("#F5EFE6"))


func _open_key_item_obtained_modal() -> void:
	_close_key_item_modal(false)
	_modal_active = true
	_input_lockout = INPUT_LOCKOUT_SEC
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	_modal_layer = CanvasLayer.new()
	_modal_layer.name = "PaleoBikeObtainedModal"
	_modal_layer.layer = 78
	add_child(_modal_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.56)
	_modal_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(62.0, 56.0)
	panel.size = Vector2(260.0, 126.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 10.0, 8.0)
	_modal_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)

	var title_f: Font = ZoneBannerRibbon.get_title_font()
	var sub_f: Font = ZoneBannerRibbon.get_dialogue_body_font()

	var hdr := Label.new()
	hdr.text = "KEY ITEM OBTAINED!"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", title_f)
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", Color("#FFB84D"))
	vb.add_child(hdr)

	var icon_box := HBoxContainer.new()
	icon_box.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_box.add_theme_constant_override("separation", 8)
	vb.add_child(icon_box)

	var bike_tex: Texture2D = null
	if ResourceLoader.exists("res://assets/props/paleo_bike_display.png"):
		bike_tex = ResourceLoader.load("res://assets/props/paleo_bike_display.png") as Texture2D
	if bike_tex == null:
		bike_tex = HD2DMenuIcons.get_menu_icon("bicycle", Color("#E25438"))
	var bike_tr := TextureRect.new()
	bike_tr.texture = bike_tex
	bike_tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bike_tr.custom_minimum_size = Vector2(60.0, 40.0)
	bike_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bike_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_box.add_child(bike_tr)

	var info_vb := VBoxContainer.new()
	info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	info_vb.add_theme_constant_override("separation", 2)
	icon_box.add_child(info_vb)

	var item_lbl := Label.new()
	item_lbl.text = "ALL-TERRAIN PALEO-BIKE"
	item_lbl.add_theme_font_override("font", title_f)
	item_lbl.add_theme_font_size_override("font_size", 10)
	item_lbl.add_theme_color_override("font_color", Color("#F5EFE6"))
	info_vb.add_child(item_lbl)

	var pocket_lbl := Label.new()
	pocket_lbl.text = "Stored in Key Items Pocket"
	pocket_lbl.add_theme_font_override("font", sub_f)
	pocket_lbl.add_theme_font_size_override("font_size", 9)
	pocket_lbl.add_theme_color_override("font_color", Color("#C8B48A"))
	info_vb.add_child(pocket_lbl)

	var ctrl_panel := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.11, 0.13, 0.19, 0.95)
	csb.border_color = Color("#C89B4B")
	csb.anti_aliasing = false
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(2)
	csb.set_content_margin_all(4)
	ctrl_panel.add_theme_stylebox_override("panel", csb)
	vb.add_child(ctrl_panel)

	var ctrl_lbl := Label.new()
	ctrl_lbl.text = "[B] Mount / Dismount  •  [Space] Acro-Hop"
	ctrl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctrl_lbl.add_theme_font_override("font", title_f)
	ctrl_lbl.add_theme_font_size_override("font_size", 10)
	ctrl_lbl.add_theme_color_override("font_color", Color("#FFE08A"))
	ctrl_panel.add_child(ctrl_lbl)

	var ok_btn := Button.new()
	ok_btn.text = "AWESOME!  [Enter]"
	ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_btn.add_theme_font_override("font", title_f)
	ok_btn.add_theme_font_size_override("font_size", 10)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.22, 0.16, 0.08, 0.96)
	bsb.border_color = Color("#FFB84D")
	bsb.anti_aliasing = false
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(2)
	bsb.content_margin_left = 10.0
	bsb.content_margin_right = 10.0
	bsb.content_margin_top = 2.0
	bsb.content_margin_bottom = 2.0
	ok_btn.add_theme_stylebox_override("normal", bsb)
	ok_btn.add_theme_stylebox_override("hover", bsb)
	ok_btn.add_theme_stylebox_override("focus", bsb)
	ok_btn.add_theme_color_override("font_color", Color("#FFE08A"))
	ok_btn.pressed.connect(func() -> void: _close_key_item_modal(true))
	vb.add_child(ok_btn)
	ok_btn.grab_focus()

	key_item_modal_opened.emit("paleo_bike")


func _process(delta: float) -> void:
	if _input_lockout > 0.0:
		_input_lockout = maxf(0.0, _input_lockout - delta)
	if not _dlg_active or not is_instance_valid(_dlg_layer):
		return
	if _is_typing and is_instance_valid(_body_lbl):
		var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
		_visible_chars += cps * delta
		if int(_visible_chars) >= _body_lbl.text.length():
			_finish_line_instantly()
		else:
			_body_lbl.visible_characters = int(_visible_chars)
	# PulsingDialogueCaret drives its own smooth vertical bob & amber pulse once visible!


func _input(event: InputEvent) -> void:
	if _modal_active:
		if _input_lockout > 0.0:
			return
		var close_ack := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
		if not close_ack and event is InputEventKey:
			var mk := event as InputEventKey
			if mk.pressed and not mk.echo and mk.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z, KEY_ESCAPE]:
				close_ack = true
		if close_ack:
			get_viewport().set_input_as_handled()
			_close_key_item_modal(true)
		return

	if not _dlg_active:
		return

	if _choice_active:
		if event is InputEventKey:
			var ck := event as InputEventKey
			if ck.pressed and not ck.echo:
				if ck.keycode in [KEY_UP, KEY_W, KEY_DOWN, KEY_S]:
					get_viewport().set_input_as_handled()
					_choice_idx = 1 - _choice_idx
					_refresh_choice_styles()
					if AudioManager != null:
						AudioManager.play_ui_sfx("cursor")
					return
				if ck.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
					get_viewport().set_input_as_handled()
					choose_gag_option("buy" if _choice_idx == 0 else "too_rich")
					return
				if ck.keycode == KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					choose_gag_option("too_rich")
					return
		return

	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var is_ack := event.is_action_pressed("ui_accept")
	if not is_ack and InputMap.has_action("interact") and event.is_action_pressed("interact"):
		is_ack = true
	if not is_ack and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
			is_ack = true
	if not is_ack and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			is_ack = true
	if not is_ack:
		return
	get_viewport().set_input_as_handled()
	if _input_lockout > 0.0:
		return
	if _is_typing:
		_finish_line_instantly()
		_input_lockout = 0.14
		return

	_line_idx += 1
	if _line_idx < _lines.size():
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue")
		_display_current_line()
	else:
		var finished_mode := _stage_mode
		if finished_mode == "turn_in_bike":
			_close_dialogue_ui(false)
			_complete_bike_reward(true)
		else:
			_close_dialogue_ui(true)


func _close_dialogue_ui(unlock_player: bool) -> void:
	_dlg_active = false
	_choice_active = false
	_is_typing = false
	if is_instance_valid(_dlg_layer):
		_dlg_layer.queue_free()
		_dlg_layer = null
	_speaker_lbl = null
	_body_lbl = null
	_chevron_lbl = null
	_portrait_rect = null
	_wallet_pill = null
	_wallet_lbl = null
	_choice_panel = null
	_choice_btns.clear()
	if unlock_player:
		_set_overworld_hints_visible(true)
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
			_active_player = null
		dialogue_closed.emit()


func _set_overworld_hints_visible(vis: bool) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for hb in get_tree().get_nodes_in_group("overworld_hint_bars"):
		if hb is CanvasItem:
			(hb as CanvasItem).visible = vis
			hb.set_process(vis)
	for trp in get_tree().get_nodes_in_group("overworld_top_right_pills"):
		if trp is CanvasItem:
			(trp as CanvasItem).visible = vis


func _close_key_item_modal(unlock_player: bool) -> void:
	_modal_active = false
	if is_instance_valid(_modal_layer):
		_modal_layer.queue_free()
		_modal_layer = null
	if unlock_player:
		_set_overworld_hints_visible(true)
		if AudioManager != null:
			AudioManager.play_ui_sfx("confirm")
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
			_active_player = null
		dialogue_closed.emit()
