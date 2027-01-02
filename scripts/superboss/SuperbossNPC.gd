class_name SuperbossNPC
extends Node3D

## Reusable Superboss Trainer NPC, Typewriter Cadence & Official Theme Controller
## (res://scripts/superboss/SuperbossNPC.gd)
##
## Features:
##  - Strictly classic RPG typewriter text + per-character pitched dialogue bleeps
##    (NO voice acting).
##  - Unified Carved Aged-Bronze & Dark-Basalt 9-slice UI (res://assets/ui/paleo_tech/,
##    ZERO StyleBoxFlat!).
##  - Cynthia Villa Ambush (is_ambush_on_enter = true): triggers piano encounter BGM
##    immediately on entry and presents carved-bronze Choice Box ("Accept Challenge" /
##    "Back away slowly...") on first visit.
##  - Red Silent Summit Flow (mute_bgm_to_wind_on_interact = true): fades out area BGM
##    to amb_mountain_wind, plays slow 18 cps "..." beats, and snaps directly into
##    his Champion battle theme on confirm.

signal encounter_started(data: SuperbossTrainerData)
signal dialogue_line_revealed(line_index: int, line_text: String)
signal choice_presented(accept_label: String, decline_label: String)
signal challenge_accepted(battle_context: Dictionary)
signal challenge_declined(data: SuperbossTrainerData)
signal defeat_dialogue_finished(data: SuperbossTrainerData)
signal reward_modal_opened(modal: SuperbossRewardModal, payout: Dictionary)

const REWARD_MODAL_SCENE_PATH: String = "res://ui/SuperbossRewardModal.tscn"

@export var trainer_key: String = "cynthia"
@export var trainer_data: SuperbossTrainerData = null
@export var perform_scene_change: bool = false
@export var show_reward_modal_on_defeat: bool = true
@export var return_scene_path: String = "res://scenes/overworld.tscn"
@export var spawn_overworld_sprite: bool = true
@export var sprite_pixel_size: float = 0.025

var npc_sprite: Sprite3D = null
var alert_badge: Sprite3D = null

var _ui_layer: CanvasLayer = null
var _dialogue_panel: PanelContainer = null
var _body_label: Label = null
var _advance_label: Label = null
var _choice_panel: PanelContainer = null
var _accept_btn: Button = null
var _decline_btn: Button = null

var _active_lines: Array[String] = []
var _line_idx: int = 0
var _line_full_text: String = ""
var _visible_chars_f: float = 0.0
var _revealed_chars: int = 0
var _punct_pause_timer: float = 0.0
var _bleep_char_counter: int = 0
var _dialogue_mode: String = "" # "encounter", "rematch", "defeat", "decline"
var _is_dialogue_open: bool = false
var _is_typing: bool = false
var _advance_debounce_timer: float = 0.0
var _choice_visible: bool = false
var _selected_choice_idx: int = 0
var _ambush_triggered: bool = false
var _wind_ambience_active: bool = false
var _blink_t: float = 0.0
var _last_battle_context: Dictionary = {}
var _last_reward_payout: Dictionary = {}
var _pending_victory_payout: Dictionary = {}
var _active_reward_modal: SuperbossRewardModal = null
var _bleeps_emitted: int = 0


func _ready() -> void:
	ensure_data_loaded()
	if spawn_overworld_sprite and npc_sprite == null:
		_build_overworld_sprite()


func _exit_tree() -> void:
	close_dialogue_ui()
	if is_instance_valid(_active_reward_modal):
		_active_reward_modal.queue_free()
		_active_reward_modal = null


func ensure_data_loaded() -> SuperbossTrainerData:
	if trainer_data == null and not trainer_key.strip_edges().is_empty():
		trainer_data = SuperbossTrainerData.load_from_json(trainer_key)
	return trainer_data


func _build_overworld_sprite() -> void:
	var data := ensure_data_loaded()
	var tex: Texture2D = data.get_overworld_texture() if data != null else null
	if tex == null:
		return

	# Subtle grounded oval contact shadow beneath the trainer
	var sh_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	sh_img.fill(Color(0, 0, 0, 0))
	for y in range(32):
		for x in range(32):
			var dx := (float(x) - 15.5) / 11.0
			var dy := (float(y) - 15.5) / 6.5
			var d := dx * dx + dy * dy
			if d <= 1.0:
				sh_img.set_pixel(x, y, Color(0.05, 0.03, 0.02, 0.42 * (1.0 - d * 0.65)))
	var sh_spr := Sprite3D.new()
	sh_spr.name = "ContactShadow"
	sh_spr.texture = ImageTexture.create_from_image(sh_img)
	sh_spr.pixel_size = 0.024
	sh_spr.axis = Vector3.AXIS_Y
	sh_spr.position = Vector3(0.0, 0.02, 0.0)
	sh_spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sh_spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sh_spr)

	npc_sprite = Sprite3D.new()
	npc_sprite.name = "SuperbossSprite3D"
	npc_sprite.texture = tex
	npc_sprite.pixel_size = sprite_pixel_size
	npc_sprite.centered = true
	npc_sprite.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
	npc_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	npc_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	npc_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	npc_sprite.shaded = false
	npc_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(npc_sprite)


func show_exclamation_bubble(duration_sec: float = 0.0) -> void:
	## Classic Pokemon B2W2 crisp pixel "!" alert bubble above the superboss on ambush/interact.
	if is_instance_valid(alert_badge):
		alert_badge.visible = true
		return
	var img := Image.create(16, 18, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#16110D")
	var ivory := Color("#FFF6E4")
	var bronze := Color("#9A6B3A")
	var crimson := Color("#D9362C")
	for y in range(1, 14):
		for x in range(2, 14):
			var is_corner := (x == 2 or x == 13) and (y == 1 or y == 13)
			if is_corner:
				continue
			if x == 2 or x == 13 or y == 1 or y == 13:
				img.set_pixel(x, y, outline)
			elif x == 3 or x == 12 or y == 2 or y == 12:
				img.set_pixel(x, y, bronze)
			else:
				img.set_pixel(x, y, ivory)
	# Pointer tail
	for x in range(6, 10):
		img.set_pixel(x, 14, outline)
	img.set_pixel(7, 14, ivory)
	img.set_pixel(8, 14, ivory)
	img.set_pixel(7, 15, outline)
	img.set_pixel(8, 15, outline)
	# Crimson pixel exclamation mark
	for y in range(4, 9):
		img.set_pixel(7, y, crimson)
		img.set_pixel(8, y, crimson)
	img.set_pixel(7, 10, crimson)
	img.set_pixel(8, 10, crimson)

	alert_badge = Sprite3D.new()
	alert_badge.name = "AlertBubble3D"
	alert_badge.texture = ImageTexture.create_from_image(img)
	alert_badge.pixel_size = 0.028
	alert_badge.position = Vector3(0.0, 1.96, 0.08)
	alert_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alert_badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alert_badge.shaded = false
	alert_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(alert_badge)
	if duration_sec > 0.0 and is_inside_tree():
		var tw := create_tween()
		tw.tween_interval(duration_sec)
		tw.tween_callback(func() -> void:
			if is_instance_valid(alert_badge):
				alert_badge.visible = false
		)


func has_been_defeated() -> bool:
	var data := ensure_data_loaded()
	if data == null or GameState == null:
		return false
	if GameState.has_method("is_trainer_defeated"):
		return bool(GameState.is_trainer_defeated(data.trainer_id))
	return GameState.defeated_trainers.has(data.trainer_id)


func on_villa_entered(instant_showcase: bool = false) -> bool:
	## Triggered automatically upon stepping into Cynthia's Villa (is_ambush_on_enter = true).
	## Fires her iconic piano encounter theme immediately and opens the first-visit challenge prompt.
	var data := ensure_data_loaded()
	if data == null or not data.is_ambush_on_enter:
		return false
	if _ambush_triggered and not instant_showcase:
		return false
	_ambush_triggered = true
	if GameState != null and not data.trainer_key.is_empty():
		GameState.set_flag("superboss_met_%s" % data.trainer_key.strip_edges().to_lower(), true, false)
	show_exclamation_bubble(0.0 if instant_showcase else 1.4)
	if AudioManager != null:
		AudioManager.bookmark_overworld_bgm()
		AudioManager.play_sfx("exclamation_alert", 0.0, -2.0, "SFX_UI")
		AudioManager.play_bgm_file(data.encounter_bgm_path, data.fallback_encounter_bgm, 0.25)
	_begin_encounter_dialogue(instant_showcase)
	return true


func interact(instant_showcase: bool = false) -> void:
	## Standard [E] interaction hook for all 7 Superboss Trainers.
	var data := ensure_data_loaded()
	if data == null:
		return
	if GameState != null and not data.trainer_key.is_empty():
		GameState.set_flag("superboss_met_%s" % data.trainer_key.strip_edges().to_lower(), true, false)

	if data.mute_bgm_to_wind_on_interact:
		# Red's iconic Summit silence: mute area music -> mountain wind ambience
		_wind_ambience_active = true
		if AudioManager != null:
			AudioManager.bookmark_overworld_bgm()
			AudioManager.fade_out_bgm(0.30)
			var wind_id := data.wind_ambient_cue if not data.wind_ambient_cue.is_empty() else "amb_mountain_wind"
			AudioManager.play_ambient_loop(wind_id, 0.35, -10.0)
	elif not data.encounter_bgm_path.is_empty() or not data.fallback_encounter_bgm.is_empty():
		if AudioManager != null:
			AudioManager.bookmark_overworld_bgm()
			AudioManager.play_bgm_file(data.encounter_bgm_path, data.fallback_encounter_bgm, 0.30)

	_begin_encounter_dialogue(instant_showcase)


func play_defeat_dialogue(instant_reveal: bool = false, payout_override: Dictionary = {}) -> void:
	var data := ensure_data_loaded()
	if data == null:
		return
	_pending_victory_payout = payout_override.duplicate(true)
	if GameState != null and GameState.has_method("mark_trainer_defeated"):
		GameState.mark_trainer_defeated(data.trainer_id, false)
	_dialogue_mode = "defeat"
	_active_lines = data.dialogue_defeat.duplicate()
	if _active_lines.is_empty():
		_active_lines = ["...Well fought."]
	_line_idx = 0
	_choice_visible = false
	_open_dialogue_ui()
	_start_line(0, instant_reveal)


func _get_ui_host() -> Node:
	## Escapes low-res 3D SubViewports (e.g. LandmarkStageBase's 480x300 Pixel3DSubViewport)
	## so dialogue boxes and SuperbossRewardModal render razor-sharp at native window resolution!
	var p: Node = self
	while p != null:
		if p is SubViewport:
			var outer := p.get_parent()
			if outer != null:
				return outer
		p = p.get_parent()
	return self


func open_victory_reward_modal(payout_override: Dictionary = {}) -> SuperbossRewardModal:
	var data := ensure_data_loaded()
	if data == null:
		return null
	var payout: Dictionary = payout_override.duplicate(true)
	if payout.is_empty() and GameState != null:
		payout = GameState.record_superboss_victory(data, false)
	_last_reward_payout = payout.duplicate(true)

	var modal: SuperbossRewardModal = null
	if ResourceLoader.exists(REWARD_MODAL_SCENE_PATH):
		var ps := ResourceLoader.load(REWARD_MODAL_SCENE_PATH) as PackedScene
		if ps != null:
			modal = ps.instantiate() as SuperbossRewardModal
	if modal == null:
		modal = SuperbossRewardModal.new()
	_get_ui_host().add_child(modal)
	modal.show_reward(data, payout)
	_active_reward_modal = modal
	reward_modal_opened.emit(modal, payout.duplicate(true))
	return modal


func get_active_reward_modal() -> SuperbossRewardModal:
	return _active_reward_modal


func get_last_reward_payout() -> Dictionary:
	return _last_reward_payout.duplicate(true)


func _begin_encounter_dialogue(instant_showcase: bool = false) -> void:
	var data := ensure_data_loaded()
	if data == null:
		return
	var defeated := has_been_defeated()
	if defeated and not data.dialogue_rematch.is_empty():
		_dialogue_mode = "rematch"
		_active_lines = data.dialogue_rematch.duplicate()
	else:
		_dialogue_mode = "encounter"
		_active_lines = data.dialogue_encounter.duplicate()
	if _active_lines.is_empty():
		_active_lines = ["..."]

	_line_idx = 0
	_choice_visible = false
	_bleeps_emitted = 0
	_open_dialogue_ui()
	encounter_started.emit(data)

	if instant_showcase:
		# Jump cleanly to the final prompt line fully revealed & mount choice box if applicable
		_line_idx = _active_lines.size() - 1
		_start_line(_line_idx, true)
		if _should_show_choice_box():
			_present_choice_box()
	else:
		_start_line(0, false)


func _should_show_choice_box() -> bool:
	var data := ensure_data_loaded()
	if data == null:
		return false
	if _dialogue_mode != "encounter" and _dialogue_mode != "rematch":
		return false
	# Always present the carved-bronze Level Warning + Accept/Decline Choice Box
	# for every memorable Champion trainer (Cynthia, Red, Steven, Ash, N, Blue, Lance)
	# so players see the exact Pokémon levels before deciding!
	return true


func _compute_level_warning_info(data: SuperbossTrainerData) -> Dictionary:
	var min_lv := 999
	var max_lv := 0
	var count := 0
	if data != null:
		for entry in data.team:
			var lv := int(entry.get("level", 75))
			min_lv = mini(min_lv, lv)
			max_lv = maxi(max_lv, lv)
			count += 1
	if count == 0:
		min_lv = 78
		max_lv = 82
		count = 6
	var player_max_lv := 1
	if GameState != null:
		for mon in GameState.party:
			if not bool(mon.get("is_egg", false)):
				player_max_lv = maxi(player_max_lv, int(mon.get("level", 1)))
	var underleveled := (player_max_lv + 5) < min_lv
	var lv_text := ("LV. %d" % min_lv) if min_lv == max_lv else ("LV. %d-%d" % [min_lv, max_lv])
	return {
		"min_lv": min_lv,
		"max_lv": max_lv,
		"count": count,
		"player_max_lv": player_max_lv,
		"underleveled": underleveled,
		"lv_text": lv_text,
	}


func _open_dialogue_ui() -> void:
	close_dialogue_ui()
	var data := ensure_data_loaded()
	if data == null:
		return

	_is_dialogue_open = true
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "SuperbossDialogueLayer"
	_ui_layer.layer = 86
	_get_ui_host().add_child(_ui_layer)
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(_ui_layer)
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()

	var fnt := MesozoicUIStyle.get_pixel_font()
	var title_fnt := MesozoicUIStyle.get_title_font()
	var margin := MarginContainer.new()
	margin.name = "SuperbossDialogueMargin"
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -70.0
	margin.offset_bottom = -6.0
	margin.offset_left = 10.0
	margin.offset_right = -10.0
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(margin)

	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "SuperbossDialoguePanel"
	_dialogue_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dialogue_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 9.0, 12.0, 9.0)
	)
	margin.add_child(_dialogue_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	_dialogue_panel.add_child(hb)

	# Framed carved-bronze portrait bezel
	var bezel := PanelContainer.new()
	bezel.name = "SuperbossPortraitBezel"
	bezel.custom_minimum_size = Vector2(44.0, 44.0)
	bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0)
	)
	hb.add_child(bezel)

	var portrait_rect := TextureRect.new()
	portrait_rect.name = "SuperbossPortrait"
	portrait_rect.texture = data.get_portrait_texture()
	portrait_rect.custom_minimum_size = Vector2(36.0, 36.0)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.add_child(portrait_rect)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	vb.add_child(header)

	var spark := TextureRect.new()
	spark.texture = MesozoicUIStyle.make_amber_spark4_icon(8)
	spark.custom_minimum_size = Vector2(8.0, 8.0)
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header.add_child(spark)

	var name_lbl := Label.new()
	name_lbl.name = "SuperbossSpeakerLabel"
	name_lbl.text = data.display_name.to_upper()
	name_lbl.add_theme_font_override("font", title_fnt)
	name_lbl.add_theme_font_size_override("font_size", 8)
	name_lbl.add_theme_color_override("font_color", Color("#FFD872"))
	name_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	name_lbl.add_theme_constant_override("shadow_offset_x", 1)
	name_lbl.add_theme_constant_override("shadow_offset_y", 1)
	header.add_child(name_lbl)

	var title_lbl := Label.new()
	title_lbl.name = "SuperbossTitleTag"
	title_lbl.text = "· %s" % data.title_tag.to_upper()
	title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_lbl.add_theme_font_override("font", fnt)
	title_lbl.add_theme_font_size_override("font_size", 6)
	title_lbl.add_theme_color_override("font_color", Color("#E6C68C"))
	header.add_child(title_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	# Subtle diegetic cue pill (shows active piano ambush or mountain wind ambience)
	var cue_pill := PanelContainer.new()
	cue_pill.name = "SuperbossAudioBadge"
	cue_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cue_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 2.0, 5.0, 2.0)
	)
	header.add_child(cue_pill)

	var cue_lbl := Label.new()
	cue_lbl.text = "CHAMPION DEFEATED" if _dialogue_mode == "defeat" else ("WIND AMBIENCE" if data.mute_bgm_to_wind_on_interact else ("PIANO AMBUSH" if data.is_ambush_on_enter else "CHAMPION THEME"))
	cue_lbl.add_theme_font_override("font", fnt)
	cue_lbl.add_theme_font_size_override("font_size", 6)
	cue_lbl.add_theme_color_override("font_color", Color("#9AE6FF") if data.mute_bgm_to_wind_on_interact else Color("#F8C862"))
	cue_pill.add_child(cue_lbl)

	var body_row := HBoxContainer.new()
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", 4)
	vb.add_child(body_row)

	_body_label = Label.new()
	_body_label.name = "SuperbossBodyLabel"
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body_label.add_theme_font_override("font", fnt)
	_body_label.add_theme_font_size_override("font_size", 8)
	_body_label.add_theme_color_override("font_color", Color("#F6F0E4"))
	_body_label.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	_body_label.add_theme_constant_override("shadow_offset_x", 1)
	_body_label.add_theme_constant_override("shadow_offset_y", 1)
	_body_label.add_theme_constant_override("line_spacing", 2)
	body_row.add_child(_body_label)

	_advance_label = Label.new()
	_advance_label.name = "AdvanceChevron"
	_advance_label.text = "v"
	_advance_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_advance_label.add_theme_font_override("font", fnt)
	_advance_label.add_theme_font_size_override("font_size", 6)
	_advance_label.add_theme_color_override("font_color", Color("#FFD872"))
	_advance_label.visible = false
	body_row.add_child(_advance_label)


func _present_choice_box() -> void:
	var data := ensure_data_loaded()
	if data == null or not is_instance_valid(_ui_layer):
		return
	if is_instance_valid(_choice_panel):
		_choice_panel.queue_free()

	_choice_visible = true
	if is_instance_valid(_advance_label):
		_advance_label.visible = false

	var fnt := MesozoicUIStyle.get_pixel_font()
	var warn := _compute_level_warning_info(data)
	var is_danger := bool(warn.get("underleveled", false))
	# Advancing dialogue should not commit an underlevelled party to a boss.
	_selected_choice_idx = 1 if is_danger else 0
	_choice_panel = PanelContainer.new()
	_choice_panel.name = "SuperbossChoicePanel"
	_choice_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_choice_panel.anchor_left = 1.0
	_choice_panel.anchor_right = 1.0
	_choice_panel.anchor_top = 1.0
	_choice_panel.anchor_bottom = 1.0
	_choice_panel.offset_left = -212.0
	_choice_panel.offset_right = -10.0
	_choice_panel.offset_top = -170.0
	_choice_panel.offset_bottom = -74.0
	_choice_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0)
	)
	_ui_layer.add_child(_choice_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_choice_panel.add_child(vb)

	# Prominent Memorable Trainer Level Warning Banner (prevents accidental wipes against Lv.76-88 Legends!)
	var warn_pill := PanelContainer.new()
	warn_pill.name = "SuperbossLevelWarningBanner"
	warn_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	warn_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze" if is_danger else "recessed_slate_pill", 6.0, 3.0, 6.0, 3.0)
	)
	vb.add_child(warn_pill)

	var warn_vb := VBoxContainer.new()
	warn_vb.add_theme_constant_override("separation", 1)
	warn_pill.add_child(warn_vb)

	var warn_hdr := Label.new()
	warn_hdr.name = "SuperbossLevelWarningTitle"
	warn_hdr.text = ("! HIGH LEVEL WARNING: %s (%d MONS)" % [str(warn["lv_text"]), int(warn["count"])]) if is_danger else ("CHAMPION SQUAD: %s (%d MONS)" % [str(warn["lv_text"]), int(warn["count"])])
	warn_hdr.add_theme_font_override("font", fnt)
	warn_hdr.add_theme_font_size_override("font_size", 6)
	warn_hdr.add_theme_color_override("font_color", Color("#FFE070") if is_danger else Color("#9EE8FF"))
	warn_vb.add_child(warn_hdr)

	var warn_sub := Label.new()
	warn_sub.name = "SuperbossLevelWarningSub"
	warn_sub.text = ("Your Highest: Lv. %d  ·  Stronger than your party!" % int(warn["player_max_lv"])) if is_danger else ("Your Highest: Lv. %d  ·  Ready to challenge!" % int(warn["player_max_lv"]))
	warn_sub.add_theme_font_override("font", fnt)
	warn_sub.add_theme_font_size_override("font_size", 5)
	warn_sub.add_theme_color_override("font_color", Color("#FFC6B8") if is_danger else Color("#D8ECD8"))
	warn_vb.add_child(warn_sub)

	_accept_btn = _build_choice_button(data.choice_accept_label, true)
	_accept_btn.name = "AcceptChallengeButton"
	_accept_btn.pressed.connect(choose_accept)
	vb.add_child(_accept_btn)

	_decline_btn = _build_choice_button(data.choice_decline_label, false)
	_decline_btn.name = "DeclineChallengeButton"
	_decline_btn.pressed.connect(choose_decline)
	vb.add_child(_decline_btn)

	_refresh_choice_focus()
	choice_presented.emit(data.choice_accept_label, data.choice_decline_label)


func _build_choice_button(label_text: String, is_primary: bool) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(142.0, 20.0)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fnt := MesozoicUIStyle.get_pixel_font()
	btn.add_theme_font_override("font", fnt)
	btn.add_theme_font_size_override("font_size", 8)
	btn.add_theme_color_override("font_color", Color("#FFF3DC") if is_primary else Color("#E6DCCB"))
	btn.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	btn.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	if is_primary:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	else:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 3.0, 8.0, 3.0))
	return btn


func _refresh_choice_focus() -> void:
	var data := ensure_data_loaded()
	if data == null:
		return
	if is_instance_valid(_accept_btn):
		_accept_btn.text = ("> " + data.choice_accept_label) if _selected_choice_idx == 0 else ("  " + data.choice_accept_label)
		if _selected_choice_idx == 0:
			_accept_btn.grab_focus()
	if is_instance_valid(_decline_btn):
		_decline_btn.text = ("> " + data.choice_decline_label) if _selected_choice_idx == 1 else ("  " + data.choice_decline_label)
		if _selected_choice_idx == 1:
			_decline_btn.grab_focus()


func _start_line(idx: int, instant_reveal: bool = false) -> void:
	if idx < 0 or idx >= _active_lines.size():
		return
	_line_idx = idx
	_line_full_text = _active_lines[idx]
	_punct_pause_timer = 0.0
	_bleep_char_counter = 0

	var use_instant: bool = instant_reveal or (TrainerSettings != null and TrainerSettings.is_instant_text_active())
	if is_instance_valid(_body_label):
		_body_label.text = _line_full_text
		if use_instant:
			_revealed_chars = _line_full_text.length()
			_visible_chars_f = float(_revealed_chars)
			_body_label.visible_characters = -1
			_is_typing = false
			_advance_debounce_timer = 0.12
			if is_instance_valid(_advance_label):
				_advance_label.visible = true
			dialogue_line_revealed.emit(_line_idx, _line_full_text)
		else:
			_revealed_chars = 0
			_visible_chars_f = 0.0
			_body_label.visible_characters = 0
			_is_typing = true
			_advance_debounce_timer = 0.0
			if is_instance_valid(_advance_label):
				_advance_label.visible = false


func _process(delta: float) -> void:
	if not _is_dialogue_open:
		return
	_blink_t += delta
	if _advance_debounce_timer > 0.0:
		_advance_debounce_timer = maxf(0.0, _advance_debounce_timer - delta)

	if _is_typing:
		var data := ensure_data_loaded()
		var ff_mult: float = TrainerSettings.get_dialogue_fast_forward_mult() if TrainerSettings != null else 1.0
		var cps: float = (data.text_speed_cps if data != null else SuperbossTrainerData.DEFAULT_TEXT_SPEED_CPS) * ff_mult
		if _punct_pause_timer > 0.0:
			_punct_pause_timer = maxf(0.0, _punct_pause_timer - delta * ff_mult)
			return
		_visible_chars_f += cps * delta
		var target_chars := mini(_line_full_text.length(), int(floor(_visible_chars_f)))
		if target_chars > _revealed_chars:
			for ci in range(_revealed_chars, target_chars):
				var ch := _line_full_text.substr(ci, 1)
				if ch != " " and ch != "\n":
					_bleep_char_counter += 1
					var bleep_stride := 1 if (data != null and data.text_speed_cps <= 22.0) else 2
					if _bleep_char_counter % bleep_stride == 1 or bleep_stride == 1:
						_play_character_bleep()
				# Subtle dramatic beat on ellipsis/periods (extra weight for Red's "..." cadence)
				if ch == "." or ch == "!" or ch == "?":
					_punct_pause_timer = 0.14 if (data != null and data.text_speed_cps <= 22.0) else 0.05
			_revealed_chars = target_chars
			if is_instance_valid(_body_label):
				_body_label.visible_characters = _revealed_chars
		if _revealed_chars >= _line_full_text.length():
			_finish_current_line()
	elif is_instance_valid(_advance_label) and not _choice_visible:
		_advance_label.visible = fmod(_blink_t, 0.7) < 0.45


func _play_character_bleep() -> void:
	var data := ensure_data_loaded()
	if data == null or AudioManager == null:
		return
	_bleeps_emitted += 1
	if AudioManager.has_method("play_dialogue_bleep"):
		AudioManager.play_dialogue_bleep(data.bleep_pitch_scale, data.bleep_sfx_id, -7.5)
	else:
		var sp := AudioManager.play_sfx(data.bleep_sfx_id, 0.02, -7.5, "SFX_UI")
		if is_instance_valid(sp):
			sp.pitch_scale = data.bleep_pitch_scale


func _finish_current_line() -> void:
	_is_typing = false
	_advance_debounce_timer = 0.12
	_revealed_chars = _line_full_text.length()
	if is_instance_valid(_body_label):
		_body_label.visible_characters = -1
	if AudioManager != null and AudioManager.has_method("stop_dialogue_bleeps"):
		AudioManager.stop_dialogue_bleeps()
	dialogue_line_revealed.emit(_line_idx, _line_full_text)
	if _line_idx >= _active_lines.size() - 1 and _should_show_choice_box():
		_present_choice_box()
	elif is_instance_valid(_advance_label):
		_advance_label.visible = true


func advance_dialogue() -> void:
	## Advances typewriter text (completes current line + 0.12s debounce, moves to next, or confirms battle).
	if not _is_dialogue_open:
		return
	if _is_typing:
		_finish_current_line()
		return
	if _advance_debounce_timer > 0.0:
		return
	if _choice_visible:
		if _selected_choice_idx == 0:
			choose_accept()
		else:
			choose_decline()
		return
	if _line_idx + 1 < _active_lines.size():
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.0, -4.0, "SFX_UI")
		_start_line(_line_idx + 1, false)
		return
	# Reached final line without choice box (e.g., Red's dramatic "..." -> snap to Champion theme!)
	if _dialogue_mode == "encounter" or _dialogue_mode == "rematch":
		choose_accept()
	elif _dialogue_mode == "defeat":
		var data := ensure_data_loaded()
		var cached_payout := _pending_victory_payout.duplicate(true)
		_pending_victory_payout.clear()
		close_dialogue_ui()
		defeat_dialogue_finished.emit(data)
		if show_reward_modal_on_defeat and data != null:
			open_victory_reward_modal(cached_payout)
	else:
		close_dialogue_ui()


func choose_accept() -> Dictionary:
	## Confirms the battle challenge, snaps into the official Champion theme, and emits battle context.
	var data := ensure_data_loaded()
	if data == null:
		return {}
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -2.0, "SFX_UI")
		if _wind_ambience_active:
			AudioManager.stop_ambient_loop(0.15)
			_wind_ambience_active = false
		var snap_fade := 0.08 if data.mute_bgm_to_wind_on_interact else 0.30
		AudioManager.play_bgm_file(data.battle_bgm_path, data.fallback_battle_bgm, snap_fade)

	_last_battle_context = data.build_battle_context(return_scene_path)
	if GameState != null:
		GameState.pending_battle_context = _last_battle_context.duplicate(true)
	close_dialogue_ui()
	challenge_accepted.emit(_last_battle_context.duplicate(true))
	if perform_scene_change and is_inside_tree():
		# Defer scene change so we NEVER tear down the active scene tree synchronously inside _input()!
		call_deferred("_perform_battle_scene_change")
	return _last_battle_context.duplicate(true)


func _perform_battle_scene_change() -> void:
	if is_inside_tree() and get_tree() != null:
		get_tree().change_scene_to_file("res://scenes/arena_battle.tscn")


func choose_decline() -> void:
	## Declines the challenge ("Back away slowly..."), plays decline line, and restores area audio.
	var data := ensure_data_loaded()
	if data == null:
		close_dialogue_ui()
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.0, "SFX_UI")
		if _wind_ambience_active:
			AudioManager.stop_ambient_loop(0.35)
			_wind_ambience_active = false
		AudioManager.resume_overworld_bgm()

	if is_instance_valid(_choice_panel):
		_choice_panel.queue_free()
		_choice_panel = null
	_choice_visible = false
	_ambush_triggered = false
	challenge_declined.emit(data)

	if not data.dialogue_decline.is_empty():
		_dialogue_mode = "decline"
		_active_lines = data.dialogue_decline.duplicate()
		_start_line(0, false)
	else:
		close_dialogue_ui()


func _input(event: InputEvent) -> void:
	handle_dialogue_input(event, get_viewport())


func handle_dialogue_input(event: InputEvent, vp: Viewport) -> void:
	if not _is_dialogue_open:
		return
	if _choice_visible:
		if event.is_action_pressed("ui_up") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_W):
			if vp != null:
				vp.set_input_as_handled()
			_selected_choice_idx = 0
			_refresh_choice_focus()
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.01, -4.0, "SFX_UI")
			return
		if event.is_action_pressed("ui_down") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_S):
			if vp != null:
				vp.set_input_as_handled()
			_selected_choice_idx = 1
			_refresh_choice_focus()
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.01, -4.0, "SFX_UI")
			return
		# Let mouse clicks directly hit AcceptChallengeButton / DeclineChallengeButton without hijacking them!
		if event is InputEventMouseButton:
			return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_ESCAPE):
		if vp != null:
			vp.set_input_as_handled()
		if _choice_visible:
			choose_decline()
		return

	var accept_pressed := event.is_action_pressed("ui_accept")
	if not accept_pressed and InputMap.has_action("interact") and event.is_action_pressed("interact"):
		accept_pressed = true
	if not accept_pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and (k.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]):
			accept_pressed = true
	if not accept_pressed and not _choice_visible and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_pressed = true
	if accept_pressed:
		# CRITICAL: Consume viewport input BEFORE advance_dialogue() so scene transitions NEVER dereference a null Viewport!
		if vp != null:
			vp.set_input_as_handled()
		advance_dialogue()


func close_dialogue_ui() -> void:
	_is_dialogue_open = false
	_is_typing = false
	_choice_visible = false
	if is_instance_valid(_ui_layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(_ui_layer)
		_ui_layer.queue_free()
	_ui_layer = null
	_dialogue_panel = null
	_body_label = null
	_advance_label = null
	_choice_panel = null
	_accept_btn = null
	_decline_btn = null


func is_dialogue_open() -> bool:
	return _is_dialogue_open


func is_choice_box_visible() -> bool:
	return _choice_visible and is_instance_valid(_choice_panel)


func get_dialogue_ui_layer() -> CanvasLayer:
	return _ui_layer


func get_bleeps_emitted() -> int:
	return _bleeps_emitted


func get_last_battle_context() -> Dictionary:
	return _last_battle_context.duplicate(true)
