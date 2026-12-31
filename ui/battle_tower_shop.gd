class_name BattleTowerShop
extends CanvasLayer

## Post-Game Battle Tower BP Exchange & High-Tier Move Manual Shop
## (res://ui/BattleTowerShop.tscn & res://ui/battle_tower_shop.gd)
##
## - Dynamically filters TMs & Move Manuals from res://data/tm_distribution.json using
##   GameState.crest_count and GameState.main_story_act
## - Displays crisp 24x24 nearest-neighbor pixel icons from res://assets/ui/icons/
## - Shows OWNED badge + disabled CTA on already-owned reusable TMs (zero duplicate BP spend)
## - Strictly uses carved aged-bronze & dark-basalt 9-slice StyleBoxTexture panels (0 StyleBoxFlat)

signal closed
signal item_exchanged(item_id: String, bp_cost: int)

const TABS: Array[String] = ["TMS", "RELICS", "TUNING"]

const BP_RELICS: Array[Dictionary] = [
	{ "id": "focus_sash",       "bp": 16, "desc": "Survives a lethal hit from 100% HP at 1 HP." },
	{ "id": "leftovers",        "bp": 18, "desc": "Amber Siphon: restores 4% max HP every 4.0s." },
	{ "id": "life_orb",         "bp": 24, "desc": "Volatile Core: 1.3x move damage (8% max HP recoil)." },
	{ "id": "choice_band",      "bp": 24, "desc": "1.4x Attack; locks into first move until switch." },
	{ "id": "choice_specs",     "bp": 24, "desc": "1.4x Sp. Atk; locks into first move until switch." },
	{ "id": "choice_scarf",     "bp": 24, "desc": "1.35x Move Speed & Cooldown Recovery." },
	{ "id": "assault_vest",     "bp": 20, "desc": "Basalt Plate: 1.45x Sp. Def (disables Status moves)." },
	{ "id": "heavy_duty_boots", "bp": 16, "desc": "Conduit Treads: immune to all arena entry hazards." },
	{ "id": "rocky_helmet",     "bp": 20, "desc": "Spiked Carapace: 12% max HP melee contact chip." },
	{ "id": "weakness_policy",  "bp": 20, "desc": "Doubles outgoing damage after surviving a SE hit." },
]

const BP_TUNING: Array[Dictionary] = [
	{ "id": "ability_capsule", "bp": 30, "desc": "Swaps standard species abilities cleanly." },
	{ "id": "ability_patch",   "bp": 50, "desc": "Unlocks & equips Hidden Ability permanently." },
	{ "id": "adamant_mint",    "bp": 20, "desc": "Overrides stat modifiers to Adamant (+ATK / -SPA)." },
	{ "id": "modest_mint",     "bp": 20, "desc": "Overrides stat modifiers to Modest (+SPA / -ATK)." },
	{ "id": "jolly_mint",      "bp": 20, "desc": "Overrides stat modifiers to Jolly (+SPD / -SPA)." },
	{ "id": "timid_mint",      "bp": 20, "desc": "Overrides stat modifiers to Timid (+SPD / -ATK)." },
	{ "id": "lucky_egg",       "bp": 30, "desc": "Grants 1.5x EXP from every battle victory." },
]

@export var pixel_font: Font
@export var hide_locked_tms: bool = false
@export var hide_locked_relics: bool = false

var active_tab: int = 0
var _tab_btns: Array[Button] = []
var _row_btns: Array[Button] = []
var _sel_idx: int = 0
var _list_scroll: ScrollContainer = null
var _list_box: VBoxContainer = null
var _bp_lbl: Label = null
var _milestone_lbl: Label = null
var _status_lbl: Label = null
var _qty_modal: ShopQuantityModal = null


func _ready() -> void:
	layer = 84
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()
	_refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_qty_modal):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_shop()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_A, KEY_LEFT, KEY_Q:
					get_viewport().set_input_as_handled()
					set_tab((active_tab - 1 + TABS.size()) % TABS.size())
				KEY_D, KEY_RIGHT, KEY_TAB:
					get_viewport().set_input_as_handled()
					set_tab((active_tab + 1) % TABS.size())
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					_step_selection(-1)
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					_step_selection(1)
				KEY_E, KEY_ENTER, KEY_KP_ENTER:
					var f_owner: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
					if f_owner is Button and not _row_btns.has(f_owner):
						return
					if _sel_idx >= 0 and _sel_idx < _row_btns.size():
						var b := _row_btns[_sel_idx]
						if is_instance_valid(b) and not b.disabled:
							get_viewport().set_input_as_handled()
							b.pressed.emit()


func set_tab(idx: int) -> void:
	active_tab = clampi(idx, 0, TABS.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func close_shop() -> void:
	if is_instance_valid(_qty_modal):
		_qty_modal.queue_free()
		_qty_modal = null
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func get_visible_tm_entries() -> Array[Dictionary]:
	return TMDistributionDB.get_bp_exchange_tm_entries(
		not hide_locked_tms,
		GameState.main_story_act,
		GameState.crest_count
	)


func get_visible_relic_entries() -> Array[Dictionary]:
	return RelicDistributionDB.get_bp_exchange_relic_entries(
		not hide_locked_relics,
		GameState.main_story_act,
		GameState.crest_count
	)


func exchange_item(item_id: String, bp_cost: int, auto_save: bool = true, quantity: int = 1) -> Dictionary:
	var key := item_id.strip_edges().to_lower()
	var qty := maxi(1, quantity)
	if key.begins_with("tm_"):
		qty = 1
		var entry := TMDistributionDB.get_entry(key)
		if not entry.is_empty() and not TMDistributionDB.is_tm_unlocked(entry, GameState.main_story_act, GameState.crest_count):
			_set_status("%s to unlock this Move Manual!" % TMDistributionDB.format_lock_reason(entry, GameState.main_story_act, GameState.crest_count), Color("#F0786C"))
			return { "ok": false, "reason": "locked" }
		if GameState.has_tm(key):
			_set_status("Already owned! Reusable TMs never need duplicates.", Color("#62EE98"))
			return { "ok": false, "reason": "already_owned" }
	elif RelicDistributionDB.has_entry(key):
		var rel_entry := RelicDistributionDB.get_entry(key)
		var is_primary_bp := str(rel_entry.get("source_type", "")) == "bp_exchange"
		var is_secondary_bp := bool(rel_entry.get("also_in_bp_exchange", false))
		if is_primary_bp or is_secondary_bp:
			var use_bp_gate := is_secondary_bp and not is_primary_bp
			if not RelicDistributionDB.is_relic_unlocked(rel_entry, GameState.main_story_act, GameState.crest_count, use_bp_gate):
				_set_status("%s to unlock this Held Relic!" % RelicDistributionDB.format_lock_reason(rel_entry, GameState.main_story_act, GameState.crest_count, use_bp_gate), Color("#F0786C"))
				return { "ok": false, "reason": "locked" }
	var total_bp := bp_cost * qty
	if not GameState.buy_bp_item(key, bp_cost, qty, auto_save):
		_set_status("Insufficient BP! Need %d BP (have %d BP)." % [total_bp, GameState.battle_points], Color("#F0786C"))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
		return { "ok": false, "reason": "insufficient_bp" }
	if AudioManager != null:
		AudioManager.play_sfx("item_pickup", 0.02, -2.0)
	var disp := TMDistributionDB.format_tm_display_title(TMDistributionDB.get_entry(key)) if key.begins_with("tm_") else key.replace("_", " ").capitalize()
	_set_status("Exchanged %d BP for %dx %s!" % [total_bp, qty, disp.to_upper()], Color("#62EE98"))
	item_exchanged.emit(key, total_bp)
	_refresh_all()
	return { "ok": true, "item_id": key, "bp_cost": total_bp, "quantity": qty }


func _open_bp_qty_modal(item_id: String, disp_name: String, bp_cost: int) -> void:
	if is_instance_valid(_qty_modal):
		return
	var on_ok := func(qty: int) -> void:
		_qty_modal = null
		exchange_item(item_id, bp_cost, true, qty)
	_qty_modal = ShopQuantityModal.open_for(self, {
		"mode": "bp",
		"item_id": item_id,
		"item_name": disp_name,
		"unit_price": bp_cost,
		"owned": int(GameState.bag.get(item_id, 0)),
		"pixel_font": pixel_font,
		"on_confirm": on_ok,
	})
	_qty_modal.cancelled.connect(func() -> void: _qty_modal = null)


func _step_selection(delta: int) -> void:
	if _row_btns.is_empty():
		return
	_sel_idx = posmod(_sel_idx + delta, _row_btns.size())
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	var b := _row_btns[_sel_idx]
	if is_instance_valid(b):
		b.grab_focus()
		if is_instance_valid(_list_scroll):
			var row_node := b.get_parent().get_parent() as Control
			if is_instance_valid(row_node):
				_list_scroll.ensure_control_visible(row_node)


func _build_ui() -> void:
	var root := Control.new()
	root.name = "BattleTowerShopRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_theme(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.80)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var frame := PanelContainer.new()
	frame.name = "BattleTowerShopFrame"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	margin.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	frame.add_child(vb)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var spark := TextureRect.new()
	spark.texture = MesozoicUIStyle.make_amber_spark4_icon(9)
	spark.custom_minimum_size = Vector2(9.0, 9.0)
	spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark)

	var title := Label.new()
	title.name = "BattleTowerShopTitle"
	title.text = "BATTLE TOWER · BP EXCHANGE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(title, 7, Color("#FFE278"))
	hdr.add_child(title)

	_milestone_lbl = Label.new()
	_style_label(_milestone_lbl, 5, Color("#E4C894"))
	hdr.add_child(_milestone_lbl)

	var bp_pill := PanelContainer.new()
	bp_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bp_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 2.0, 6.0, 2.0))
	hdr.add_child(bp_pill)
	_bp_lbl = Label.new()
	_bp_lbl.name = "BattleTowerBPWalletLabel"
	_style_label(_bp_lbl, 6, Color("#C694FF"))
	bp_pill.add_child(_bp_lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.style_bronze_button(close_btn, pixel_font, 5, false, true)
	close_btn.pressed.connect(close_shop)
	hdr.add_child(close_btn)

	# Tabs Row
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	vb.add_child(tab_row)
	_tab_btns.clear()
	for i in range(TABS.size()):
		var tb := Button.new()
		tb.name = "TowerShopTab_%s" % TABS[i]
		tb.text = TABS[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ci := i
		tb.pressed.connect(func() -> void: set_tab(ci))
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	# Recessed Scrollable List
	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, MesozoicUIStyle.COL_BRONZE_DIM))
	vb.add_child(tray)

	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(_list_scroll)
	tray.add_child(_list_scroll)

	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 5)
	_list_scroll.add_child(list_pad)

	_list_box = VBoxContainer.new()
	_list_box.name = "BattleTowerShopList"
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	list_pad.add_child(_list_box)

	_status_lbl = Label.new()
	_status_lbl.name = "BattleTowerShopStatus"
	_status_lbl.text = "[W/S] Browse · [A/D] Category · [E/Enter] Exchange · [Esc] Back"
	_status_lbl.clip_text = true
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(_status_lbl, 5, Color("#D6C8AE"))
	vb.add_child(_status_lbl)


func _refresh_all() -> void:
	var act_n := GameState.main_story_act
	var crests := GameState.crest_count
	if is_instance_valid(_milestone_lbl):
		var era_lbl := "TRIASSIC" if act_n <= 1 else ("JURASSIC" if act_n == 2 else "CRETACEOUS")
		_milestone_lbl.text = "%s · %d/8 CRESTS" % [era_lbl, crests]
	if is_instance_valid(_bp_lbl):
		_bp_lbl.text = "%d BP" % GameState.battle_points
	for i in range(_tab_btns.size()):
		MesozoicUIStyle.style_bronze_button(_tab_btns[i], pixel_font, 5, i == active_tab, false)

	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		ch.queue_free()
	_row_btns.clear()
	_sel_idx = 0

	match active_tab:
		0:
			for tm_e in get_visible_tm_entries():
				_add_tm_row(tm_e)
		1:
			for rel_e in get_visible_relic_entries():
				_add_relic_row(rel_e)
		2:
			for t in BP_TUNING:
				_add_standard_bp_row(t, "MEDICINE")


func _add_tm_row(tm_e: Dictionary) -> void:
	var tm_id := str(tm_e["tm_id"])
	var bp_cost := int(tm_e["price_bp"])
	var unlocked := bool(tm_e["unlocked"])
	var is_owned := GameState.has_tm(tm_id)
	var lock_txt := str(tm_e["lock_reason"])

	var row := PanelContainer.new()
	row.name = "TowerTMRow_%s" % tm_id
	row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row" if (unlocked and not is_owned) else "recessed_slate_pill", 6.0, 3.0, 6.0, 3.0)
	)
	if not unlocked:
		row.modulate = Color(0.74, 0.76, 0.82, 0.90)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)

	var ico := TextureRect.new()
	ico.texture = HD2DMenuIcons.get_item_preview_icon(tm_id, "TM DISC", Color("#F4A236"))
	ico.custom_minimum_size = Vector2(16.0, 16.0)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not unlocked:
		ico.modulate = Color(0.45, 0.45, 0.52, 0.75)
	hb.add_child(ico)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	hb.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	info.add_child(top)

	var nm := Label.new()
	nm.text = TMDistributionDB.format_tm_display_title(tm_e).to_upper()
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(nm, 6, Color("#F6EFE2") if unlocked else Color("#8E96A6"))
	top.add_child(nm)

	if is_owned:
		var badge := PanelContainer.new()
		badge.name = "TowerTMOwnedBadge"
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		badge.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
		var bl := Label.new()
		bl.text = "OWNED"
		_style_label(bl, 4, Color("#62EE98"))
		badge.add_child(bl)
		top.add_child(badge)

	var mv := MoveDatabase.get_move(str(tm_e.get("move_id", "")))
	var sub := Label.new()
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.custom_minimum_size = Vector2(40.0, 0.0)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if unlocked:
		var pwr_s := ("PWR %d" % mv.power) if (mv != null and mv.power > 0) else "STATUS"
		var el_s := mv.element_type.to_upper() if mv != null else "NORMAL"
		sub.text = "%s · %s · TIER %d · Reusable Move Manual (∞)" % [el_s, pwr_s, int(tm_e.get("power_tier", 1))]
		_style_label(sub, 5, Color("#B8C8DC"))
	else:
		sub.text = "%s — Clear Story Act / Warden Trials to unlock." % lock_txt
		_style_label(sub, 5, Color("#D87872"))
	info.add_child(sub)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(62.0, 16.0)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.text = "OWNED" if is_owned else (lock_txt.replace("LOCKED · ", "") if not unlocked else "%d BP" % bp_cost)
	MesozoicUIStyle.style_bronze_button(btn, pixel_font, 5, unlocked and not is_owned, false)
	btn.disabled = (not unlocked) or is_owned or GameState.battle_points < bp_cost
	var cap_id := tm_id
	var cap_bp := bp_cost
	btn.pressed.connect(func() -> void: exchange_item(cap_id, cap_bp, true))
	hb.add_child(btn)
	_row_btns.append(btn)
	_list_box.add_child(row)


func _add_relic_row(rel_e: Dictionary) -> void:
	var rel_id := str(rel_e["relic_id"])
	var bp_cost := int(rel_e["price_bp"])
	var unlocked := bool(rel_e["unlocked"])
	var owned := int(GameState.bag.get(rel_id, 0))
	var lock_txt := str(rel_e["lock_reason"])

	var row := PanelContainer.new()
	row.name = "TowerRelicRow_%s" % rel_id
	row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row" if unlocked else "recessed_slate_pill", 6.0, 3.0, 6.0, 3.0)
	)
	if not unlocked:
		row.modulate = Color(0.74, 0.76, 0.82, 0.90)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)

	var ico := TextureRect.new()
	var rtex := RelicManager.get_relic_icon_texture(rel_id)
	ico.texture = rtex if rtex != null else HD2DMenuIcons.get_item_preview_icon(rel_id, "RELICS", Color("#F4A236"))
	ico.custom_minimum_size = Vector2(16.0, 16.0)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not unlocked:
		ico.modulate = Color(0.45, 0.45, 0.52, 0.75)
	hb.add_child(ico)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	hb.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	info.add_child(top)

	var nm := Label.new()
	nm.text = "%s  (BAG: %d)" % [str(rel_e["display_name"]).to_upper(), owned]
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(nm, 6, Color("#F6EFE2") if unlocked else Color("#8E96A6"))
	top.add_child(nm)

	var badge := PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	badge.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0))
	var bl := Label.new()
	bl.text = RelicDistributionDB.format_category_badge(str(rel_e["category"]))
	_style_label(bl, 4, Color("#FFE278") if unlocked else Color("#8E96A6"))
	badge.add_child(bl)
	top.add_child(badge)

	var sub := Label.new()
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.custom_minimum_size = Vector2(40.0, 0.0)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if unlocked:
		sub.text = str(rel_e["desc"])
		_style_label(sub, 5, Color("#B8C8DC"))
	else:
		sub.text = "%s — Advance Story Act / Warden Trials to unlock." % lock_txt
		_style_label(sub, 5, Color("#D87872"))
	info.add_child(sub)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(62.0, 16.0)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.text = lock_txt.replace("LOCKED · ", "") if not unlocked else "%d BP" % bp_cost
	MesozoicUIStyle.style_bronze_button(btn, pixel_font, 5, unlocked, false)
	btn.disabled = (not unlocked) or GameState.battle_points < bp_cost
	var cap_id := rel_id
	var cap_name := str(rel_e["display_name"]).to_upper()
	var cap_bp := bp_cost
	btn.pressed.connect(func() -> void: _open_bp_qty_modal(cap_id, cap_name, cap_bp))
	var row_i: int = _row_btns.size()
	btn.focus_entered.connect(func() -> void: _sel_idx = row_i)
	btn.mouse_entered.connect(func() -> void: _sel_idx = row_i)
	hb.add_child(btn)
	_row_btns.append(btn)
	_list_box.add_child(row)


func _add_standard_bp_row(entry: Dictionary, cat_hint: String) -> void:
	var item_id := str(entry["id"])
	var bp_cost := int(entry["bp"])
	var owned := int(GameState.bag.get(item_id, 0))

	var row := PanelContainer.new()
	row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 3.0, 6.0, 3.0))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)

	var ico := TextureRect.new()
	ico.texture = HD2DMenuIcons.get_item_preview_icon(item_id, cat_hint, Color("#F4A236"))
	ico.custom_minimum_size = Vector2(16.0, 16.0)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(ico)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	hb.add_child(info)

	var nm := Label.new()
	nm.text = "%s  (BAG: %d)" % [item_id.replace("_", " ").to_upper(), owned]
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(nm, 6, Color("#F6EFE2"))
	info.add_child(nm)

	var sub := Label.new()
	sub.text = str(entry["desc"])
	_style_label(sub, 5, Color("#B8C8DC"))
	info.add_child(sub)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(62.0, 16.0)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.text = "%d BP" % bp_cost
	MesozoicUIStyle.style_bronze_button(btn, pixel_font, 5, true, false)
	btn.disabled = GameState.battle_points < bp_cost
	var cap_id := item_id
	var cap_name := item_id.replace("_", " ").to_upper()
	var cap_bp := bp_cost
	btn.pressed.connect(func() -> void: _open_bp_qty_modal(cap_id, cap_name, cap_bp))
	var row_i: int = _row_btns.size()
	btn.focus_entered.connect(func() -> void: _sel_idx = row_i)
	btn.mouse_entered.connect(func() -> void: _sel_idx = row_i)
	hb.add_child(btn)
	_row_btns.append(btn)
	_list_box.add_child(row)


func _set_status(msg: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
