class_name SuperbossRewardModal
extends CanvasLayer

## Carved Bronze-and-Basalt Superboss Victory Reward Popup
## (res://ui/SuperbossRewardModal.tscn & res://ui/superboss_reward_modal.gd)
##
## Displays automatically after a Superboss's defeat dialogue closes:
##  - First Clear: "VICTORY OVER <TRAINER_NAME>" + Signature Held Relic icon & description
##    + bonus items + currency payout + Basalt Haven Outpost / Trophy Room Plaque unlock badges
##    (+ radiant Grand Champion's Seal banner if all 7 Legends have fallen).
##  - Daily Rematch: Compact rematch payout summary ("₽<amount>" + bonus items).
## Strictly uses carved aged-bronze 9-slice StyleBoxTexture panels (res://assets/ui/paleo_tech/,
## ZERO StyleBoxFlat!), TEXTURE_FILTER_NEAREST pixel-art icons, and integer pixel font sizes.

signal reward_claimed(payout: Dictionary)
signal closed

@export var auto_play_fanfare: bool = true

var _trainer_data: SuperbossTrainerData = null
var _payout: Dictionary = {}
var _claim_btn: Button = null
var _panel: PanelContainer = null
var _is_open: bool = false
var last_fanfare_cue: String = ""


func _init() -> void:
	# Item notices use layer 96 and otherwise cover the claim button.
	layer = 97
	process_mode = Node.PROCESS_MODE_ALWAYS


func show_reward(trainer_data: SuperbossTrainerData, payout: Dictionary) -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	if trainer_data == null and bool(payout.get("is_triple_boss", false)):
		show_triple_boss_reward(payout)
		return
	_trainer_data = trainer_data
	_payout = payout.duplicate(true)
	_is_open = true
	_build_ui()
	if auto_play_fanfare:
		_play_victory_fanfare()


func show_triple_boss_reward(payout: Dictionary) -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	## Carved-Bronze Triple Fusion 3-Head Boss Victory Reward Modal:
	## - First Clear: Displays the Accord Seal Unlocked banner, Fuse Crucible recipe &
	##   Trophy Room plaque unlocks, Relic Shards, BP, and bonus items.
	## - Rematch: Displays the compact farming payout with Relic Shards, BP, and bonus items.
	_trainer_data = null
	_payout = payout.duplicate(true)
	_payout["is_triple_boss"] = true
	_is_open = true
	_build_triple_boss_ui()
	if auto_play_fanfare:
		_play_victory_fanfare()


func _play_victory_fanfare() -> void:
	var is_first := bool(_payout.get("is_first_clear", true))
	var cue := "victory_boss" if is_first else "item_get"
	last_fanfare_cue = cue
	if AudioManager != null:
		AudioManager.play_jingle(cue)


func _build_ui() -> void:
	for ch in get_children():
		ch.queue_free()

	var is_first := bool(_payout.get("is_first_clear", true))
	var is_daily_claimed := bool(_payout.get("daily_already_claimed", false))
	var grand_seal := bool(_payout.get("grand_seal_unlocked", false))
	var trainer_name := str(_payout.get("trainer_name", _trainer_data.display_name if _trainer_data != null else "SUPERBOSS")).to_upper()
	var title_tag := (_trainer_data.title_tag.to_upper() if _trainer_data != null else "CHAMPION")
	var loc_name := (_trainer_data.location_name.to_upper() if _trainer_data != null else "KINDLE ISLES")
	var relic_id := str(_payout.get("relic_id", "")).strip_edges().to_lower()
	var currency_amt := int(_payout.get("currency", 0))
	var bonus_items_var: Variant = _payout.get("bonus_items", {})
	var bonus_items: Dictionary = bonus_items_var as Dictionary if bonus_items_var is Dictionary else {}
	var outpost_id := str(_payout.get("outpost_unlock_id", "")).strip_edges().to_lower()
	var plaque_id := str(_payout.get("trophy_plaque_id", "")).strip_edges().to_lower()

	var fnt := MesozoicUIStyle.get_pixel_font()
	var tfnt := MesozoicUIStyle.get_title_font()

	var root := Control.new()
	root.name = "SuperbossRewardModalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# Crisp dark dim backdrop (zero blur / zero DOF)
	var scrim := ColorRect.new()
	scrim.name = "ModalScrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.04, 0.04, 0.06, 0.64)
	root.add_child(scrim)

	var center := CenterContainer.new()
	center.name = "ModalCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "SuperbossRewardPanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(336.0, 198.0) if is_first else Vector2(292.0, 128.0)
	_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 9.0, 12.0, 9.0)
	)
	center.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.name = "RewardContentVBox"
	vb.add_theme_constant_override("separation", 5)
	_panel.add_child(vb)

	# 1. Header Plaque: VICTORY OVER <TRAINER_NAME> + FIRST CLEAR / DAILY REMATCH badge
	var hdr := HBoxContainer.new()
	hdr.name = "RewardHeaderRow"
	hdr.add_theme_constant_override("separation", 5)
	vb.add_child(hdr)

	var spark_l := TextureRect.new()
	spark_l.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	spark_l.custom_minimum_size = Vector2(9.0, 9.0)
	spark_l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark_l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark_l)

	var title_lbl := Label.new()
	title_lbl.name = "RewardTitleLabel"
	title_lbl.text = ("VICTORY OVER %s" % trainer_name) if is_first else ("REMATCH VICTORY · %s" % trainer_name)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_override("font", tfnt)
	title_lbl.add_theme_font_size_override("font_size", 8)
	title_lbl.add_theme_color_override("font_color", Color("#FFD872"))
	title_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(title_lbl)

	var mode_pill := PanelContainer.new()
	mode_pill.name = "RewardModePill"
	mode_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mode_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0)
	)
	hdr.add_child(mode_pill)

	var mode_lbl := Label.new()
	mode_lbl.text = "FIRST CLEAR" if is_first else ("DAY %d REMATCH" % int(_payout.get("day", 1)))
	mode_lbl.add_theme_font_override("font", fnt)
	mode_lbl.add_theme_font_size_override("font_size", 6)
	mode_lbl.add_theme_color_override("font_color", Color("#FFE87A") if is_first else Color("#9AE6FF"))
	mode_pill.add_child(mode_lbl)

	# 2. Trainer Commemorative Banner + Currency Payout Strip
	var trainer_row := PanelContainer.new()
	trainer_row.name = "TrainerPayoutRow"
	trainer_row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	trainer_row.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 7.0, 4.0, 7.0, 4.0)
	)
	vb.add_child(trainer_row)

	var tr_hb := HBoxContainer.new()
	tr_hb.add_theme_constant_override("separation", 6)
	trainer_row.add_child(tr_hb)

	if _trainer_data != null and _trainer_data.get_portrait_texture() != null:
		var p_bezel := PanelContainer.new()
		p_bezel.custom_minimum_size = Vector2(26.0, 26.0)
		p_bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p_bezel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 3.0, 3.0, 3.0, 3.0)
		)
		tr_hb.add_child(p_bezel)

		var p_tex := TextureRect.new()
		p_tex.texture = _trainer_data.get_portrait_texture()
		p_tex.custom_minimum_size = Vector2(20.0, 20.0)
		p_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p_bezel.add_child(p_tex)

	var tr_info := VBoxContainer.new()
	tr_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr_info.add_theme_constant_override("separation", 1)
	tr_hb.add_child(tr_info)

	var tr_sub := Label.new()
	tr_sub.text = "%s · %s" % [title_tag, loc_name]
	tr_sub.add_theme_font_override("font", tfnt)
	tr_sub.add_theme_font_size_override("font_size", 6)
	tr_sub.add_theme_color_override("font_color", Color("#E6C68C"))
	tr_info.add_child(tr_sub)

	var tr_note := Label.new()
	if is_first:
		tr_note.text = "Legend conquered! Signature Relic & Hall Plaque unlocked."
	elif is_daily_claimed:
		tr_note.text = "Daily rematch bonus already claimed today — Sparring Purse awarded."
	else:
		tr_note.text = "Daily Championship Rematch cleared! Purse & spoils delivered."
	tr_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tr_note.add_theme_font_override("font", fnt)
	tr_note.add_theme_font_size_override("font_size", 6)
	tr_note.add_theme_color_override("font_color", Color("#F6F0E4"))
	tr_info.add_child(tr_note)

	var purse_pill := PanelContainer.new()
	purse_pill.name = "CurrencyPayoutBadge"
	purse_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	purse_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 3.0, 7.0, 3.0)
	)
	tr_hb.add_child(purse_pill)

	var purse_lbl := Label.new()
	purse_lbl.name = "CurrencyAmountLabel"
	purse_lbl.text = "+₽%s" % GameState.format_gold(currency_amt)
	purse_lbl.add_theme_font_override("font", tfnt)
	purse_lbl.add_theme_font_size_override("font_size", 8)
	purse_lbl.add_theme_color_override("font_color", Color("#FFE26A"))
	purse_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	purse_lbl.add_theme_constant_override("shadow_offset_x", 1)
	purse_lbl.add_theme_constant_override("shadow_offset_y", 1)
	purse_pill.add_child(purse_lbl)

	# 3. First Clear Featured Signature Held Relic Card
	if is_first and not relic_id.is_empty():
		var relic_def := RelicManager.get_relic_data(relic_id)
		var relic_name := str(relic_def.get("display_name", relic_id.replace("_", " ").capitalize())).to_upper()
		var relic_desc := str(relic_def.get("desc", "Signature Champion Held Relic."))

		var relic_card := PanelContainer.new()
		relic_card.name = "HeldRelicRewardCard"
		relic_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		relic_card.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 5.0, 8.0, 5.0)
		)
		vb.add_child(relic_card)

		var r_hb := HBoxContainer.new()
		r_hb.add_theme_constant_override("separation", 7)
		relic_card.add_child(r_hb)

		var r_bezel := PanelContainer.new()
		r_bezel.name = "RelicIconBezel"
		r_bezel.custom_minimum_size = Vector2(32.0, 32.0)
		r_bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r_bezel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 3.0, 3.0, 3.0, 3.0)
		)
		r_hb.add_child(r_bezel)

		var r_icon := TextureRect.new()
		r_icon.name = "RelicIconTexture"
		r_icon.texture = RelicManager.get_relic_icon_texture(relic_id)
		r_icon.custom_minimum_size = Vector2(24.0, 24.0)
		r_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r_bezel.add_child(r_icon)

		var r_vb := VBoxContainer.new()
		r_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_vb.add_theme_constant_override("separation", 2)
		r_hb.add_child(r_vb)

		var r_top := HBoxContainer.new()
		r_top.add_theme_constant_override("separation", 5)
		r_vb.add_child(r_top)

		var r_name_lbl := Label.new()
		r_name_lbl.name = "RelicNameLabel"
		r_name_lbl.text = relic_name
		r_name_lbl.add_theme_font_override("font", tfnt)
		r_name_lbl.add_theme_font_size_override("font_size", 7)
		r_name_lbl.add_theme_color_override("font_color", Color("#FFF4D4"))
		r_name_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
		r_name_lbl.add_theme_constant_override("shadow_offset_x", 1)
		r_name_lbl.add_theme_constant_override("shadow_offset_y", 1)
		r_top.add_child(r_name_lbl)

		var r_tag := Label.new()
		r_tag.text = "[SIGNATURE HELD RELIC]"
		r_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_tag.add_theme_font_override("font", fnt)
		r_tag.add_theme_font_size_override("font_size", 6)
		r_tag.add_theme_color_override("font_color", Color("#FFE066"))
		r_top.add_child(r_tag)

		var r_desc_lbl := Label.new()
		r_desc_lbl.name = "RelicDescLabel"
		r_desc_lbl.text = relic_desc
		r_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r_desc_lbl.add_theme_font_override("font", fnt)
		r_desc_lbl.add_theme_font_size_override("font_size", 6)
		r_desc_lbl.add_theme_color_override("font_color", Color("#F6EFE2"))
		r_desc_lbl.add_theme_constant_override("line_spacing", 1)
		r_vb.add_child(r_desc_lbl)

	# 4. Bonus Items Strip (if any delivered)
	if not bonus_items.is_empty():
		var bonus_panel := PanelContainer.new()
		bonus_panel.name = "BonusItemsRow"
		bonus_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bonus_panel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 7.0, 4.0, 7.0, 4.0)
		)
		vb.add_child(bonus_panel)

		var b_hb := HBoxContainer.new()
		b_hb.add_theme_constant_override("separation", 8)
		bonus_panel.add_child(b_hb)

		var b_hdr := Label.new()
		b_hdr.text = "SPOILS:"
		b_hdr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b_hdr.add_theme_font_override("font", fnt)
		b_hdr.add_theme_font_size_override("font_size", 6)
		b_hdr.add_theme_color_override("font_color", Color("#E6C68C"))
		b_hb.add_child(b_hdr)

		for raw_k in bonus_items.keys():
			var item_k := str(raw_k).strip_edges().to_lower()
			var qty := int(bonus_items[raw_k])
			var item_chip := HBoxContainer.new()
			item_chip.add_theme_constant_override("separation", 3)
			b_hb.add_child(item_chip)

			var i_tex := _resolve_bonus_item_icon(item_k)
			if i_tex != null:
				var ir := TextureRect.new()
				ir.texture = i_tex
				ir.custom_minimum_size = Vector2(14.0, 14.0)
				ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				item_chip.add_child(ir)

			var il := Label.new()
			il.text = "%s x%d" % [_format_item_name(item_k), qty]
			il.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			il.add_theme_font_override("font", fnt)
			il.add_theme_font_size_override("font_size", 6)
			il.add_theme_color_override("font_color", Color("#F6F0E4"))
			item_chip.add_child(il)

	# 5. First Clear Trophy Room Plaque + Basalt Haven Outpost Unlock Badges
	if is_first and (not plaque_id.is_empty() or not outpost_id.is_empty()):
		var unlock_hb := HBoxContainer.new()
		unlock_hb.name = "UnlockBadgesRow"
		unlock_hb.add_theme_constant_override("separation", 5)
		vb.add_child(unlock_hb)

		if not plaque_id.is_empty():
			var plq_card := _make_unlock_badge_card(
				"TROPHY ROOM PLAQUE",
				_format_plaque_label(plaque_id),
				"res://assets/icons/relics/trophy_plaque.png",
				fnt
			)
			plq_card.name = "TrophyPlaqueUnlockBadge"
			unlock_hb.add_child(plq_card)

		if not outpost_id.is_empty():
			var out_card := _make_unlock_badge_card(
				"OUTPOST UNLOCK",
				BasaltHavenOutpost.get_superboss_unlock_display_name(outpost_id),
				"res://assets/icons/relics/outpost_unlock.png",
				fnt
			)
			out_card.name = "OutpostUnlockBadge"
			unlock_hb.add_child(out_card)

	# 6. Bonus All-7 Mastery Banner (8th Signature Relic: Grand Champion's Seal)
	if grand_seal:
		var seal_card := PanelContainer.new()
		seal_card.name = "GrandChampionsSealBanner"
		seal_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		seal_card.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 7.0, 4.0, 7.0, 4.0)
		)
		vb.add_child(seal_card)
		var shb := HBoxContainer.new()
		shb.add_theme_constant_override("separation", 5)
		shb.alignment = BoxContainer.ALIGNMENT_CENTER
		seal_card.add_child(shb)
		var s_ico := TextureRect.new()
		s_ico.texture = RelicManager.get_relic_icon_texture("grand_champions_seal")
		s_ico.custom_minimum_size = Vector2(16.0, 16.0)
		s_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shb.add_child(s_ico)
		var s_lbl := Label.new()
		s_lbl.text = "ALL 7 LEGENDS CLEARED — GRAND CHAMPION'S SEAL EARNED!"
		s_lbl.add_theme_font_override("font", tfnt)
		s_lbl.add_theme_font_size_override("font_size", 6)
		s_lbl.add_theme_color_override("font_color", Color("#FFF4B8"))
		shb.add_child(s_lbl)

	# 7. Footer Confirm Button
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(foot)

	_claim_btn = Button.new()
	_claim_btn.name = "ClaimRewardsButton"
	_claim_btn.text = "[E / ENTER] CLAIM REWARDS" if is_first else "[E / ENTER] CONTINUE"
	_claim_btn.custom_minimum_size = Vector2(158.0, 19.0)
	_claim_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_claim_btn.add_theme_font_override("font", tfnt)
	_claim_btn.add_theme_font_size_override("font_size", 7)
	_claim_btn.add_theme_color_override("font_color", Color("#FFF6E0"))
	_claim_btn.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	_claim_btn.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	_claim_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_claim_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_claim_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_claim_btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 8.0, 3.0, 8.0, 3.0))
	_claim_btn.pressed.connect(claim_and_close)
	foot.add_child(_claim_btn)
	_claim_btn.call_deferred("grab_focus")


func _make_unlock_badge_card(kicker: String, detail: String, icon_path: String, fnt: Font) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 4.0, 6.0, 4.0)
	)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	card.add_child(hb)

	var ico := TextureRect.new()
	ico.texture = _load_pixel_icon(icon_path)
	ico.custom_minimum_size = Vector2(16.0, 16.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(ico)

	var tvb := VBoxContainer.new()
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tvb.add_theme_constant_override("separation", 1)
	hb.add_child(tvb)

	var kl := Label.new()
	kl.text = kicker
	kl.add_theme_font_override("font", fnt)
	kl.add_theme_font_size_override("font_size", 6)
	kl.add_theme_color_override("font_color", Color("#FFD872"))
	tvb.add_child(kl)

	var dl := Label.new()
	dl.text = detail
	dl.clip_text = true
	dl.add_theme_font_override("font", fnt)
	dl.add_theme_font_size_override("font_size", 6)
	dl.add_theme_color_override("font_color", Color("#E8E0D2"))
	tvb.add_child(dl)

	return card


func _resolve_bonus_item_icon(item_id: String) -> Texture2D:
	var ui_path := HD2DMenuIcons.get_item_icon_path(item_id)
	if not ui_path.is_empty():
		var ui_tex := _load_pixel_icon(ui_path)
		if ui_tex != null:
			return ui_tex
	var direct := _load_pixel_icon("res://assets/icons/relics/%s.png" % item_id)
	if direct != null:
		return direct
	if item_id.contains("fossil") or item_id.contains("shard"):
		return _load_pixel_icon("res://assets/ui/icons/rare_fossil.png")
	if item_id.contains("orb") or item_id.contains("ball"):
		return _load_pixel_icon("res://assets/ui/icons/master_orb.png")
	return _load_pixel_icon("res://assets/ui/icons/trophy_plaque.png")


static func _load_pixel_icon(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var t := ResourceLoader.load(res_path)
		if t is Texture2D:
			return t as Texture2D
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			return ImageTexture.create_from_image(img)
	return null


static func _format_item_name(item_id: String) -> String:
	match item_id:
		"master_orb", "master_ball":
			return "Master Ball"
		"ultra_ball":
			return "Ultra Ball"
		"dream_ball":
			return "Dream Ball"
		"beast_ball":
			return "Beast Ball"
		"exp_candy_l":
			return "Exp. Candy L"
		"exp_candy_xl":
			return "Exp. Candy XL"
		"amber_bottle_cap":
			return "Amber Bottle Cap"
		"gold_amber_bottle_cap":
			return "Gold Bottle Cap"
		"rare_fossil":
			return "Rare Fossil"
		"amber_elixir":
			return "Amber Elixir"
		"amber_shard":
			return "Amber Shard"
		"prime_splicer":
			return "Prime Splicer"
		"amber_splicer":
			return "Amber Splicer"
		_:
			return item_id.replace("_", " ").capitalize()


static func _format_plaque_label(plaque_id: String) -> String:
	var clean := plaque_id.trim_prefix("plaque_superboss_").trim_prefix("plaque_triple_").replace("_", " ").capitalize()
	return "%s Plaque Mounted" % clean


func _build_triple_boss_ui() -> void:
	for ch in get_children():
		ch.queue_free()

	var is_first := bool(_payout.get("first_clear", _payout.get("is_first_clear", true)))
	var fid := str(_payout.get("fusion_id", _payout.get("balance_id", ""))).strip_edges().to_lower()
	var meta := TriCoreRegistry.get_triple_boss_meta(fid)
	var boss_name := str(_payout.get("boss_name", meta.get("boss_name", fid.capitalize()))).to_upper()
	var boss_lv := int(_payout.get("boss_level", TripleFusionBossController.get_boss_level(fid, 80)))
	var shrine_name := str(_payout.get("shrine_name", meta.get("shrine_name", "KINDLE ISLES SHRINE"))).to_upper()
	var accord_seal_id := str(_payout.get("accord_seal_id", "accord_seal_" + fid)).strip_edges().to_lower()
	var plaque_id := str(_payout.get("trophy_plaque_id", meta.get("trophy_plaque_id", ""))).strip_edges().to_lower()
	var shards_amt := maxi(0, int(_payout.get("relic_shards", 0)))
	var bp_amt := maxi(0, int(_payout.get("bp", 0)))
	var items_var: Variant = _payout.get("items", _payout.get("bonus_items", {}))
	var bonus_items: Dictionary = items_var as Dictionary if items_var is Dictionary else {}

	var fnt := MesozoicUIStyle.get_pixel_font()
	var tfnt := MesozoicUIStyle.get_title_font()

	var root := Control.new()
	root.name = "TripleBossRewardModalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var scrim := ColorRect.new()
	scrim.name = "ModalScrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.04, 0.04, 0.06, 0.68)
	root.add_child(scrim)

	var center := CenterContainer.new()
	center.name = "ModalCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "TripleBossRewardPanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(336.0, 186.0) if is_first else Vector2(310.0, 140.0)
	_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 9.0, 12.0, 9.0)
	)
	center.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.name = "TripleBossRewardVBox"
	vb.add_theme_constant_override("separation", 5)
	_panel.add_child(vb)

	# 1. Header Row
	var hdr := HBoxContainer.new()
	hdr.name = "RewardHeaderRow"
	hdr.add_theme_constant_override("separation", 5)
	vb.add_child(hdr)

	var spark_l := TextureRect.new()
	spark_l.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	spark_l.custom_minimum_size = Vector2(9.0, 9.0)
	spark_l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark_l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark_l)

	var title_lbl := Label.new()
	title_lbl.name = "RewardTitleLabel"
	title_lbl.text = ("ACCORD SEAL UNLOCKED · %s" % boss_name) if is_first else ("REMATCH VICTORY · %s" % boss_name)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.add_theme_font_override("font", tfnt)
	title_lbl.add_theme_font_size_override("font_size", 8)
	title_lbl.add_theme_color_override("font_color", Color("#FFD872"))
	title_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(title_lbl)

	var mode_pill := PanelContainer.new()
	mode_pill.name = "RewardModePill"
	mode_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mode_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0)
	)
	hdr.add_child(mode_pill)

	var mode_lbl := Label.new()
	mode_lbl.name = "RewardModeLabel"
	mode_lbl.text = ("LV.%d · FIRST CLEAR" % boss_lv) if is_first else ("LV.%d · REMATCH" % boss_lv)
	mode_lbl.add_theme_font_override("font", fnt)
	mode_lbl.add_theme_font_size_override("font_size", 6)
	mode_lbl.add_theme_color_override("font_color", Color("#FFE87A") if is_first else Color("#9AE6FF"))
	mode_pill.add_child(mode_lbl)

	# 2. First-Clear Featured Carved-Bronze Accord Seal Banner OR Rematch Boss Card
	var main_card := PanelContainer.new()
	main_card.name = "AccordSealUnlockedBanner" if is_first else "TripleBossRematchCard"
	main_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	main_card.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected" if is_first else "plaque_slate_row", 8.0, 5.0, 8.0, 5.0)
	)
	vb.add_child(main_card)

	var m_hb := HBoxContainer.new()
	m_hb.add_theme_constant_override("separation", 7)
	main_card.add_child(m_hb)

	var bezel := PanelContainer.new()
	bezel.custom_minimum_size = Vector2(36.0, 36.0)
	bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber" if is_first else "portrait_bezel_bronze", 3.0, 3.0, 3.0, 3.0)
	)
	m_hb.add_child(bezel)

	var sp_tex := TextureRect.new()
	sp_tex.custom_minimum_size = Vector2(30.0, 30.0)
	sp_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sp_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sp_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sp_path := str(meta.get("sprite_path", ""))
	if not sp_path.is_empty():
		sp_tex.texture = _load_pixel_icon(sp_path)
	if sp_tex.texture == null:
		sp_tex.texture = BW2SpriteAtlas.get_species_texture(fid)
	bezel.add_child(sp_tex)

	var m_vb := VBoxContainer.new()
	m_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m_vb.add_theme_constant_override("separation", 2)
	m_hb.add_child(m_vb)

	var sub_lbl := Label.new()
	sub_lbl.name = "AccordSealBannerTitle"
	if is_first:
		var seal_disp := accord_seal_id.trim_prefix("accord_seal_").replace("_", " ").to_upper()
		sub_lbl.text = "✦ ACCORD SEAL UNLOCKED: %s ✦" % seal_disp
	else:
		sub_lbl.text = "%s · %s" % [boss_name, shrine_name]
	sub_lbl.add_theme_font_override("font", tfnt)
	sub_lbl.add_theme_font_size_override("font_size", 7)
	sub_lbl.add_theme_color_override("font_color", Color("#FFF4C8") if is_first else Color("#E6C68C"))
	sub_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	sub_lbl.add_theme_constant_override("shadow_offset_x", 1)
	sub_lbl.add_theme_constant_override("shadow_offset_y", 1)
	m_vb.add_child(sub_lbl)

	var note_lbl := Label.new()
	note_lbl.name = "RewardDetailNote"
	if is_first:
		note_lbl.text = "Fuse Crucible Recipe UNLOCKED & Trophy Room Plaque MOUNTED!"
	else:
		note_lbl.text = "3-Head Apex Guardian vanquished! Farming Relic Shards & BP awarded."
	note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_lbl.add_theme_font_override("font", fnt)
	note_lbl.add_theme_font_size_override("font_size", 6)
	note_lbl.add_theme_color_override("font_color", Color("#F6F0E4"))
	m_vb.add_child(note_lbl)

	# Clear-Time Telemetry & Gold "NEW RECORD!" Stamp
	var clear_t := float(_payout.get("clear_time_sec", -1.0))
	var best_t := float(_payout.get("best_clear_time_sec", -1.0))
	var is_new_rec := bool(_payout.get("is_new_record", false))
	if clear_t >= 0.0 or best_t >= 0.0:
		var rec_hb := HBoxContainer.new()
		rec_hb.name = "ClearTimeRecordRow"
		rec_hb.add_theme_constant_override("separation", 6)
		m_vb.add_child(rec_hb)

		var time_lbl := Label.new()
		time_lbl.name = "ClearTimeLabel"
		var disp_t := clear_t if clear_t >= 0.0 else best_t
		time_lbl.text = "CLEAR TIME: %s" % GameState.format_clear_time_mmss(disp_t)
		time_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		time_lbl.add_theme_font_override("font", fnt)
		time_lbl.add_theme_font_size_override("font_size", 5)
		time_lbl.add_theme_color_override("font_color", Color("#9AE6FF"))
		rec_hb.add_child(time_lbl)

		if is_new_rec:
			var rec_pill := PanelContainer.new()
			rec_pill.name = "NewRecordStamp"
			rec_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rec_pill.add_theme_stylebox_override(
				"panel",
				MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 5.0, 1.0, 5.0, 1.0)
			)
			rec_hb.add_child(rec_pill)

			var rec_lbl := Label.new()
			rec_lbl.name = "NewRecordStampLabel"
			rec_lbl.text = "★ NEW RECORD! ★"
			rec_lbl.add_theme_font_override("font", fnt)
			rec_lbl.add_theme_font_size_override("font_size", 5)
			rec_lbl.add_theme_color_override("font_color", Color("#FFF4B8"))
			rec_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
			rec_lbl.add_theme_constant_override("shadow_offset_x", 1)
			rec_lbl.add_theme_constant_override("shadow_offset_y", 1)
			rec_pill.add_child(rec_lbl)

	# 3. Relic Shards & BP Currency Payout Row
	var curr_panel := PanelContainer.new()
	curr_panel.name = "CurrencyPayoutRow"
	curr_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	curr_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 7.0, 4.0, 7.0, 4.0)
	)
	vb.add_child(curr_panel)

	var curr_hb := HBoxContainer.new()
	curr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	curr_hb.add_theme_constant_override("separation", 10)
	curr_panel.add_child(curr_hb)

	var shard_pill := PanelContainer.new()
	shard_pill.name = "RelicShardsBadge"
	shard_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shard_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 3.0, 7.0, 3.0)
	)
	curr_hb.add_child(shard_pill)

	var shard_lbl := Label.new()
	shard_lbl.name = "RelicShardsAmountLabel"
	shard_lbl.text = "+%d RELIC SHARDS" % shards_amt
	shard_lbl.add_theme_font_override("font", fnt)
	shard_lbl.add_theme_font_size_override("font_size", 6)
	shard_lbl.add_theme_color_override("font_color", Color("#FFD872"))
	shard_pill.add_child(shard_lbl)

	var bp_pill := PanelContainer.new()
	bp_pill.name = "BattlePointsBadge"
	bp_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bp_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 7.0, 3.0, 7.0, 3.0)
	)
	curr_hb.add_child(bp_pill)

	var bp_lbl := Label.new()
	bp_lbl.name = "BattlePointsAmountLabel"
	bp_lbl.text = "+%d BP" % bp_amt
	bp_lbl.add_theme_font_override("font", fnt)
	bp_lbl.add_theme_font_size_override("font_size", 6)
	bp_lbl.add_theme_color_override("font_color", Color("#7CEEFF"))
	bp_pill.add_child(bp_lbl)

	# 4. Bonus Items Strip
	if not bonus_items.is_empty():
		var bonus_panel := PanelContainer.new()
		bonus_panel.name = "BonusItemsRow"
		bonus_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bonus_panel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 7.0, 4.0, 7.0, 4.0)
		)
		vb.add_child(bonus_panel)

		var b_hb := HBoxContainer.new()
		b_hb.add_theme_constant_override("separation", 7)
		bonus_panel.add_child(b_hb)

		var b_hdr := Label.new()
		b_hdr.text = "SPOILS:"
		b_hdr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b_hdr.add_theme_font_override("font", fnt)
		b_hdr.add_theme_font_size_override("font_size", 6)
		b_hdr.add_theme_color_override("font_color", Color("#E6C68C"))
		b_hb.add_child(b_hdr)

		for raw_k in bonus_items.keys():
			var item_k := str(raw_k).strip_edges().to_lower()
			var qty := int(bonus_items[raw_k])
			var item_chip := HBoxContainer.new()
			item_chip.add_theme_constant_override("separation", 3)
			b_hb.add_child(item_chip)

			var i_tex := _resolve_bonus_item_icon(item_k)
			if i_tex != null:
				var ir := TextureRect.new()
				ir.texture = i_tex
				ir.custom_minimum_size = Vector2(14.0, 14.0)
				ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				item_chip.add_child(ir)

			var il := Label.new()
			il.text = "%s x%d" % [_format_item_name(item_k), qty]
			il.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			il.add_theme_font_override("font", fnt)
			il.add_theme_font_size_override("font_size", 6)
			il.add_theme_color_override("font_color", Color("#F6F0E4"))
			item_chip.add_child(il)

	# 5. First-Clear Unlock Badges (Fuse Crucible Recipe + Trophy Room Plaque)
	if is_first:
		var unlock_hb := HBoxContainer.new()
		unlock_hb.name = "UnlockBadgesRow"
		unlock_hb.add_theme_constant_override("separation", 5)
		vb.add_child(unlock_hb)

		var rec_card := _make_unlock_badge_card(
			"FUSE CRUCIBLE RECIPE",
			"%s Splicing Unlocked" % boss_name.capitalize(),
			"res://assets/ui/icons/amber_splicer.png",
			fnt
		)
		rec_card.name = "FuseCrucibleRecipeBadge"
		unlock_hb.add_child(rec_card)

		if not plaque_id.is_empty():
			var plq_card := _make_unlock_badge_card(
				"TROPHY ROOM PLAQUE",
				_format_plaque_label(plaque_id),
				"res://assets/icons/relics/trophy_plaque.png",
				fnt
			)
			plq_card.name = "TrophyPlaqueUnlockBadge"
			unlock_hb.add_child(plq_card)

	# 6. Confirm Button
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(foot)

	_claim_btn = Button.new()
	_claim_btn.name = "ClaimRewardsButton"
	_claim_btn.text = "[E / ENTER] CLAIM ACCORD SEAL" if is_first else "[E / ENTER] CLAIM SPOILS"
	_claim_btn.custom_minimum_size = Vector2(166.0, 19.0)
	_claim_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_claim_btn.add_theme_font_override("font", tfnt)
	_claim_btn.add_theme_font_size_override("font_size", 7)
	_claim_btn.add_theme_color_override("font_color", Color("#FFF6E0"))
	_claim_btn.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	_claim_btn.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	_claim_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_claim_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_claim_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_claim_btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 8.0, 3.0, 8.0, 3.0))
	_claim_btn.pressed.connect(claim_and_close)
	foot.add_child(_claim_btn)
	_claim_btn.call_deferred("grab_focus")


func claim_and_close() -> void:
	if not _is_open:
		return
	_is_open = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -2.0, "SFX_UI")
	reward_claimed.emit(_payout.duplicate(true))
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	var confirm := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
	if not confirm and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_SPACE or k.keycode == KEY_ENTER):
			confirm = true
	if confirm:
		get_viewport().set_input_as_handled()
		claim_and_close()


func get_reward_panel() -> PanelContainer:
	return _panel


func get_payout() -> Dictionary:
	return _payout.duplicate(true)
