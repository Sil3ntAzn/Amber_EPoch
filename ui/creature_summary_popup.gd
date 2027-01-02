class_name CreatureSummaryPopup
extends CanvasLayer

## Modernized Pokémon Black 2 & White 2 Creature Summary Dossier (res://ui/creature_summary_popup.gd).
## Unified Carved-Basalt (#1A1B20), Aged-Bronze (#8C6239), and Warm Amber (#F4A236) aesthetic matching
## Paleodex, Trophy Room, and Resonance Splicer, with strict TEXTURE_FILTER_NEAREST and integer 6px/8px typography.
##
## Controls:
##   - [Q/E] (or LB/RB): Switch tabs (OVERVIEW | STATS & EVs | MOVESET | MANAGE MOVES)
##   - [Left/Right] or [Up/Down]: Cycle party / box members
##   - [C]: Play creature cry + lively stage hop
##   - [F]: Equip / Swap Held Relic (OVERVIEW tab, outside battle)
##   - [S]: Open Sprite Gallery | [R]: Inline Rename | [V]: Cycle Fusion variant | [ESC]: Close

const DexArt := preload("res://ui/paleodex_art.gd")

signal closed
signal tab_changed(tab_index: int)
signal member_changed(party_index: int)
signal fusion_variant_changed(party_index: int, variant: String, index: int)
signal fusion_reversed(party_index: int, new_head: String, new_body: String)
signal sprite_changed(party_index: int, sprite_key: String)
signal creature_renamed(index: int, new_name: String)
signal move_swapped(index: int, slot_index: int, new_move_id: String)
signal relic_changed(index: int, relic_id: String)

@export var pixel_font: Font
@export var is_at_valencius_lab: bool = false
@export var in_battle_locked: bool = false

const TAB_TITLES: Array[String] = ["OVERVIEW", "STATS & EVs", "MOVESET", "MANAGE MOVES"]
const TAB_RATIOS: Array[float] = [0.92, 1.04, 0.90, 1.18]
const FONT_SZ_TITLE: int = 8
const FONT_SZ_BODY: int = 6

static var _micro_icon_cache: Dictionary = {}

var party_index: int = 0
var from_box: bool = false
var active_tab: int = 0
var selected_manage_slot: int = 0
var _move_pool_scroll: ScrollContainer

var _font: Font = null
var _title_font: Font = null
var _tab_btns: Array[Button] = []
var _member_lbl: Label = null
var _level_lbl: Label = null
var _count_lbl: Label = null
var _paused_badge: PanelContainer = null
var _caught_ball_icon: TextureRect = null
var _rename_btn: Button = null
var _content_box: Control = null
var _overview_page: Control = null
var _stats_page: Control = null
var _moves_page: Control = null
var _radar_ctrl: _HexStatRadar = null
var _sprite_stage: _SummarySpriteStage = null
var _active_sprite_rect: TextureRect = null
var _sprite_anim_t: float = 0.0
var _sprite_hop_t: float = 0.0
var _active_gallery: SpriteGalleryStrip = null
var _rename_modal: Control = null
var _rename_edit: LineEdit = null
var _relic_modal: Control = null
var _manage_feedback_lbl: Label = null
var _footer_lbl: Label = null
var overlay_layer_override: int = -1


func setup(p_party_index: int = 0, p_font: Font = null, p_from_box: bool = false, p_in_battle: bool = false) -> void:
	from_box = p_from_box
	in_battle_locked = p_in_battle
	var src_list := _get_source_list()
	party_index = clampi(p_party_index, 0, maxi(0, src_list.size() - 1))
	if p_font != null:
		pixel_font = p_font


func _get_source_list() -> Array:
	return GameState.storage_box if from_box else GameState.party


func _ready() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	layer = overlay_layer_override if overlay_layer_override >= 0 else (88 if from_box else (87 if in_battle_locked else 78))
	if process_mode == Node.PROCESS_MODE_INHERIT:
		process_mode = Node.PROCESS_MODE_WHEN_PAUSED if in_battle_locked else Node.PROCESS_MODE_ALWAYS
	_font = MesozoicUIStyle.get_pixel_font()
	_title_font = MesozoicUIStyle.get_title_font()
	pixel_font = _font
	_build_ui()
	if not GameState.party_changed.is_connected(_on_party_changed):
		GameState.party_changed.connect(_on_party_changed)
	if not GameState.storage_box_changed.is_connected(_on_party_changed):
		GameState.storage_box_changed.connect(_on_party_changed)
	_refresh_view()
	var src_list := _get_source_list()
	if AudioManager != null and party_index >= 0 and party_index < src_list.size():
		var m_init: Dictionary = src_list[party_index]
		if not bool(m_init.get("is_egg", false)):
			AudioManager.play_cry(m_init, 1.0)


func _exit_tree() -> void:
	if GameState.party_changed.is_connected(_on_party_changed):
		GameState.party_changed.disconnect(_on_party_changed)
	if GameState.storage_box_changed.is_connected(_on_party_changed):
		GameState.storage_box_changed.disconnect(_on_party_changed)


func _process(delta: float) -> void:
	if not is_instance_valid(_active_sprite_rect):
		return
	_sprite_anim_t += delta
	var bob_y := roundf(sin(_sprite_anim_t * 3.1) * 1.0)
	if _sprite_hop_t > 0.0:
		_sprite_hop_t = maxf(0.0, _sprite_hop_t - delta)
		var prog := 1.0 - (_sprite_hop_t / 0.28)
		bob_y -= roundf(sin(prog * PI) * 5.0)
	_active_sprite_rect.offset_top = 5.0 + bob_y
	_active_sprite_rect.offset_bottom = -9.0 + bob_y


func _on_party_changed() -> void:
	_refresh_view()


func _input(event: InputEvent) -> void:
	# Handle arrows before Godot moves focus to another button in the panel.
	if active_tab != 3 or not is_instance_valid(_move_pool_scroll) or not _move_pool_scroll.is_visible_in_tree():
		return
	if is_instance_valid(_active_gallery) or is_instance_valid(_relic_modal) or is_instance_valid(_rename_modal):
		return
	var direction := int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true))
	if direction != 0:
		get_viewport().set_input_as_handled()
		_move_pool_scroll.scroll_vertical += direction * 16


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_active_gallery):
		return
	if is_instance_valid(_relic_modal):
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_relic_picker()
		return
	if is_instance_valid(_rename_modal):
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_rename_modal()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_popup()
		return
	var src_list := _get_source_list()
	# Handle the advertised shortcut before directional bindings such as WASD.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_S:
		get_viewport().set_input_as_handled()
		open_sprite_gallery()
		return
	# [←/→] (and [↑/↓] fallback) cycle party/box creatures
	if event.is_action_pressed("ui_left") and src_list.size() > 1:
		get_viewport().set_input_as_handled()
		set_party_index((party_index - 1 + src_list.size()) % src_list.size())
		return
	if event.is_action_pressed("ui_right") and src_list.size() > 1:
		get_viewport().set_input_as_handled()
		set_party_index((party_index + 1) % src_list.size())
		return
	if event.is_action_pressed("ui_up") and src_list.size() > 1 and active_tab != 3:
		get_viewport().set_input_as_handled()
		set_party_index((party_index - 1 + src_list.size()) % src_list.size())
		return
	if event.is_action_pressed("ui_down") and src_list.size() > 1 and active_tab != 3:
		get_viewport().set_input_as_handled()
		set_party_index((party_index + 1) % src_list.size())
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				set_tab((active_tab - 1 + TAB_TITLES.size()) % TAB_TITLES.size())
			elif k.keycode == KEY_E:
				get_viewport().set_input_as_handled()
				set_tab((active_tab + 1) % TAB_TITLES.size())
			elif k.keycode == KEY_C:
				get_viewport().set_input_as_handled()
				play_active_cry()
			elif k.keycode == KEY_F:
				if active_tab == 0 and not in_battle_locked and not from_box:
					if party_index >= 0 and party_index < GameState.party.size() and not bool(GameState.party[party_index].get("is_egg", false)):
						get_viewport().set_input_as_handled()
						open_relic_picker()
			elif k.keycode == KEY_R:
				if party_index >= 0 and party_index < src_list.size() and not bool((src_list[party_index] as Dictionary).get("is_egg", false)):
					get_viewport().set_input_as_handled()
					open_rename_modal()
			elif k.keycode == KEY_V:
				if not from_box and party_index >= 0 and party_index < GameState.party.size() and not bool(GameState.party[party_index].get("is_egg", false)) and bool(GameState.party[party_index].get("is_fused", false)):
					get_viewport().set_input_as_handled()
					cycle_active_fusion_variant()
			elif k.keycode == KEY_BRACKETLEFT:
				if cycle_sprite_alt(-1) >= 0:
					get_viewport().set_input_as_handled()
			elif k.keycode == KEY_BRACKETRIGHT:
				if cycle_sprite_alt(1) >= 0:
					get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_LEFT_SHOULDER:
					get_viewport().set_input_as_handled()
					set_tab((active_tab - 1 + TAB_TITLES.size()) % TAB_TITLES.size())
				JOY_BUTTON_RIGHT_SHOULDER:
					get_viewport().set_input_as_handled()
					set_tab((active_tab + 1) % TAB_TITLES.size())
				JOY_BUTTON_Y:
					get_viewport().set_input_as_handled()
					play_active_cry()
				JOY_BUTTON_X:
					if party_index >= 0 and party_index < src_list.size() and not bool(src_list[party_index].get("is_egg", false)):
						get_viewport().set_input_as_handled()
						open_sprite_gallery()
				JOY_BUTTON_START:
					if party_index >= 0 and party_index < src_list.size() and not bool((src_list[party_index] as Dictionary).get("is_egg", false)):
						get_viewport().set_input_as_handled()
						open_rename_modal()


func play_active_cry() -> void:
	var src_list := _get_source_list()
	if party_index < 0 or party_index >= src_list.size():
		return
	var mon: Dictionary = src_list[party_index]
	if bool(mon.get("is_egg", false)):
		return
	_sprite_hop_t = 0.28
	if AudioManager != null:
		AudioManager.play_cry(mon, 1.0)


func set_tab(idx: int) -> void:
	active_tab = clampi(idx, 0, TAB_TITLES.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_view()
	tab_changed.emit(active_tab)


func set_party_index(idx: int) -> void:
	var src_list := _get_source_list()
	if src_list.is_empty():
		return
	party_index = clampi(idx, 0, src_list.size() - 1)
	selected_manage_slot = 0
	if AudioManager != null:
		AudioManager.play_ui_sfx("cursor", -2.0)
		var mon: Dictionary = src_list[party_index]
		if not bool(mon.get("is_egg", false)):
			AudioManager.play_cry(mon, 1.0)
	_refresh_view()
	member_changed.emit(party_index)


# ==============================================================================
# INLINE RENAME & HELD RELIC PICKER MODALS (CARVED-BASALT & BRONZE)
# ==============================================================================

func open_rename_modal() -> Control:
	if is_instance_valid(_rename_modal):
		return _rename_modal
	var src_list := _get_source_list()
	if party_index < 0 or party_index >= src_list.size():
		return null
	var mon: Dictionary = src_list[party_index]
	if bool(mon.get("is_egg", false)):
		return null

	var overlay := Control.new()
	overlay.name = "InlineRenameModal"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	MesozoicUIStyle.apply_theme(overlay)
	add_child(overlay)
	_rename_modal = overlay

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.03, 0.05, 0.76)
	overlay.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(226.0, 96.0)
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 7, true))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)

	var def_sp := GameState.get_species_default_display_name(mon)
	var title := Label.new()
	title.text = "RENAME %s (MAX 14)" % def_sp.to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, FONT_SZ_TITLE, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	v.add_child(title)

	var sub := Label.new()
	sub.text = "Leave blank to reset to default (%s)." % def_sp
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(sub, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	v.add_child(sub)

	_rename_edit = LineEdit.new()
	_rename_edit.name = "NicknameLineEdit"
	_rename_edit.max_length = GameState.MAX_NICKNAME_LENGTH
	_rename_edit.text = str(mon.get("nickname", mon.get("display_name", def_sp)))
	_rename_edit.placeholder_text = def_sp
	_rename_edit.select_all_on_focus = true
	if _font != null:
		_rename_edit.add_theme_font_override("font", _font)
	_rename_edit.add_theme_font_size_override("font_size", FONT_SZ_TITLE)
	_rename_edit.add_theme_stylebox_override("normal", MesozoicUIStyle.make_flat_style(MesozoicUIStyle.COL_BASALT_DEEP, MesozoicUIStyle.COL_BRONZE_BORDER, 1, 2, 5, 3))
	_rename_edit.add_theme_stylebox_override("focus", MesozoicUIStyle.make_flat_style(MesozoicUIStyle.COL_BASALT_DEEP, MesozoicUIStyle.COL_AMBER_GOLD, 1, 2, 5, 3))
	_rename_edit.add_theme_color_override("font_color", MesozoicUIStyle.COL_CREAM_TEXT)
	_rename_edit.text_submitted.connect(func(txt: String) -> void:
		rename_active_creature(txt)
		close_rename_modal()
	)
	v.add_child(_rename_edit)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	v.add_child(row)

	var ok_btn := _make_compact_button("CONFIRM", true, 6, 2, 1)
	ok_btn.pressed.connect(func() -> void:
		if is_instance_valid(_rename_edit):
			rename_active_creature(_rename_edit.text)
		close_rename_modal()
	)
	row.add_child(ok_btn)

	var rst_btn := _make_compact_button("DEFAULT", false, 6, 2, 1)
	rst_btn.pressed.connect(func() -> void:
		rename_active_creature("")
		close_rename_modal()
	)
	row.add_child(rst_btn)

	var cancel_btn := _make_danger_button("CANCEL", 6, 2, 1)
	cancel_btn.pressed.connect(close_rename_modal)
	row.add_child(cancel_btn)

	_rename_edit.call_deferred("grab_focus")
	return overlay


func close_rename_modal() -> void:
	if is_instance_valid(_rename_modal):
		_rename_modal.queue_free()
	_rename_modal = null
	_rename_edit = null


func open_relic_picker() -> Control:
	if is_instance_valid(_relic_modal) or in_battle_locked or from_box:
		return _relic_modal
	if party_index < 0 or party_index >= GameState.party.size():
		return null
	var mon: Dictionary = GameState.party[party_index]
	if bool(mon.get("is_egg", false)):
		return null

	var overlay := Control.new()
	overlay.name = "InlineRelicPickerModal"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	MesozoicUIStyle.apply_theme(overlay)
	add_child(overlay)
	_relic_modal = overlay

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.03, 0.05, 0.76)
	overlay.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(244.0, 148.0)
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 6, true))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)

	var title := Label.new()
	title.text = "EQUIP HELD RELIC"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, FONT_SZ_TITLE, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	hdr.add_child(title)

	var close_b := _make_danger_button("CLOSE", 5, 2, 1)
	close_b.pressed.connect(close_relic_picker)
	hdr.add_child(close_b)

	var cur_held := str(mon.get("held_item", "")).strip_edges().to_lower()
	if not cur_held.is_empty():
		var un_btn := _make_compact_button("UNEQUIP: %s" % _get_relic_display_name(cur_held).to_upper(), true, 5, 2, 1)
		un_btn.pressed.connect(func() -> void:
			GameState.unequip_held_item_to_bag(party_index, false)
			if AudioManager != null:
				AudioManager.play_sfx("ui_confirm", 0.02, -3.0)
			relic_changed.emit(party_index, "")
			close_relic_picker()
			_refresh_view()
		)
		v.add_child(un_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	DexArt.apply_bronze_scrollbar(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)

	var found_any := false
	for raw_id in GameState.bag.keys():
		var iid := str(raw_id).strip_edges().to_lower()
		var cnt := int(GameState.bag.get(raw_id, 0))
		if cnt <= 0:
			continue
		if not GameState.HELD_RELIC_CATALOG.has(iid) and not RelicManager.RELICS.has(iid):
			continue
		found_any = true
		var rname := _get_relic_display_name(iid)
		var rbtn := _make_compact_button("%s  (x%d)" % [rname.to_upper(), cnt], false, 5, 2, 1)
		rbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rbtn.icon = _get_relic_icon(true, _get_relic_color(iid))
		rbtn.add_theme_constant_override("h_separation", 4)
		rbtn.tooltip_text = _get_relic_description(iid)
		var cap_iid := iid
		rbtn.pressed.connect(func() -> void:
			var res := GameState.equip_held_item_from_bag(party_index, cap_iid, false)
			if bool(res.get("ok", false)):
				if AudioManager != null:
					AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
				relic_changed.emit(party_index, cap_iid)
			close_relic_picker()
			_refresh_view()
		)
		list.add_child(rbtn)

	if not found_any:
		var empty_l := Label.new()
		empty_l.text = "No Held Relics in your Bag yet.\nVisit the Trading Post or win Warden Trials!"
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(empty_l, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
		list.add_child(empty_l)

	return overlay


func close_relic_picker() -> void:
	if is_instance_valid(_relic_modal):
		_relic_modal.queue_free()
	_relic_modal = null


func rename_active_creature(new_nickname: String) -> Dictionary:
	var res := GameState.rename_creature(party_index, new_nickname, from_box, false)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		_refresh_view()
		creature_renamed.emit(party_index, str(res.get("display_name", "")))
		if not new_nickname.strip_edges().is_empty() and GagEncounterManager != null:
			GagEncounterManager.trigger_nickname_easter_egg(new_nickname.strip_edges(), true)
	return res


func swap_active_move(slot_index: int, new_move_id: String) -> Dictionary:
	if in_battle_locked:
		return { "ok": false, "reason": "in_battle" }
	# Changing the loadout emits party_changed or storage_box_changed
	# synchronously, rebuilding the panel before the call returns.
	var previous_offset := _move_pool_scroll.scroll_vertical if is_instance_valid(_move_pool_scroll) else 0
	var res := GameState.swap_creature_active_move(party_index, slot_index, new_move_id, from_box, false)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		if is_instance_valid(_move_pool_scroll) and previous_offset > 0:
			_restore_pool_offset(_move_pool_scroll, previous_offset)
		move_swapped.emit(party_index, slot_index, str(res.get("move_id", new_move_id)))
	elif AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	return res


func _restore_pool_offset(pool: ScrollContainer, previous_offset: int) -> void:
	# The rebuilt rows do not contribute to the scroll range until layout runs.
	if not pool.is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(pool) and pool == _move_pool_scroll:
		pool.scroll_vertical = previous_offset


func close_popup() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func cycle_active_fusion_variant() -> Dictionary:
	if party_index < 0 or party_index >= GameState.party.size():
		return {}
	if bool(GameState.party[party_index].get("is_triple_fused", false)):
		var next := cycle_sprite_alt(1)
		return {"index":next, "variant":"triple"} if next >= 0 else {}
	var next_slot := GameState.cycle_party_fusion_variant(party_index, false)
	if next_slot.is_empty():
		return {}
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.03, -2.0)
	_refresh_view()
	fusion_variant_changed.emit(party_index, str(next_slot["variant"]), int(next_slot["index"]))
	return next_slot


func cycle_sprite_alt(delta: int) -> int:
	var src_list := _get_source_list()
	if party_index < 0 or party_index >= src_list.size():
		return -1
	var mon: Dictionary = src_list[party_index]
	if bool(mon.get("is_egg", false)):
		return -1
	var choices := FusionSpriteBuilder.get_available_sprites(mon)
	if choices.size() < 2:
		return -1
	var next_alt := posmod(FusionSpriteBuilder.option_index(mon, choices) + delta, choices.size())
	var option := choices[next_alt]
	if from_box:
		GameState.set_box_member_sprite(party_index, option.key)
	else:
		GameState.set_party_member_sprite(party_index, option.key)
	sprite_changed.emit(party_index, option.key)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.03, -2.0)
	_refresh_view()
	fusion_variant_changed.emit(party_index, str(option.category).to_lower(), next_alt)
	return next_alt


func open_sprite_gallery() -> SpriteGalleryStrip:
	var pool := _get_source_list()
	if is_instance_valid(_active_gallery) or party_index < 0 or party_index >= pool.size():
		return _active_gallery
	var mon: Dictionary = pool[party_index]
	if bool(mon.get("is_egg", false)):
		return null
	var disp := str(mon.get("display_name", str(mon.get("species_id", "???")).capitalize())).to_upper()
	var strip := SpriteGalleryStrip.new()
	strip.setup(mon, false, "CHOOSE SPRITE — %s" % disp, _font)
	var target_idx := party_index
	strip.sprite_selected.connect(func(sprite_key: String, _opt: Dictionary, set_as_default: bool) -> void:
		if target_idx >= pool.size() or not is_same(mon, pool[target_idx]):
			return
		if from_box:
			GameState.set_box_member_sprite(target_idx, sprite_key)
		else:
			GameState.set_party_member_sprite(target_idx, sprite_key)
		if set_as_default:
			var m := mon
			var pref_target := ""
			if bool(m.get("is_triple_fused", false)):
				var tids: Array = m.get("triple_species_ids", []) as Array
				if tids.size() == 3:
					pref_target = "%s.%s.%s" % [str(tids[0]), str(tids[1]), str(tids[2])]
			elif bool(m.get("is_fused", false)):
				pref_target = "%s.%s" % [str(m.get("head_species_id", m.get("head_id", ""))), str(m.get("body_species_id", m.get("body_id", "")))]
			else:
				pref_target = str(m.get("species_id", ""))
			GameState.set_preferred_species_sprite(pref_target, sprite_key, false)
		_refresh_view()
		sprite_changed.emit(target_idx, sprite_key)
	)
	strip.closed.connect(func() -> void:
		if _active_gallery == strip:
			_active_gallery = null
	)
	_active_gallery = strip
	add_child(strip)
	return strip


func reverse_active_fusion(free_override: bool = false) -> Dictionary:
	var is_free := free_override or is_at_valencius_lab
	var res := GameState.reverse_party_fusion(party_index, is_free, false)
	if not bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -2.0)
		return res
	if AudioManager != null:
		AudioManager.play_sfx("pc_boot", 0.02, -2.0)
		var reversed_cry_target: Variant = GameState.party[party_index] if (party_index >= 0 and party_index < GameState.party.size()) else str(res.get("head_species_id", ""))
		AudioManager.play_cry(reversed_cry_target, 1.02)
	_refresh_view()
	fusion_reversed.emit(party_index, str(res["head_species_id"]), str(res["body_species_id"]))
	return res


# ==============================================================================
# MAIN CARVED-BASALT FRAME, HEADER, 4-TAB BAR, CONTENT TRAY & FOOTER
# ==============================================================================

func _build_ui() -> void:
	var root := Control.new()
	root.name = "SummaryCarvedBasaltRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	MesozoicUIStyle.apply_theme(root)
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.03, 0.05, 0.78)
	root.add_child(dim)

	var vp_size := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(384.0, 240.0)
	var panel_w := minf(460.0, maxf(374.0, vp_size.x - 10.0))
	var panel_h := minf(272.0, maxf(232.0, vp_size.y - 8.0))

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "SummaryBasaltFrame"
	panel.custom_minimum_size = Vector2(panel_w, panel_h)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(6, 5, true))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	panel.add_child(vbox)

	# 1. Top Header Bar — Left: Ball + #001 NAME + Lv.10 + (1/3) | Center: PAUSED | Right: [R] RENAME + CLOSE
	var header_wrap := Control.new()
	header_wrap.name = "SummaryHeaderBar"
	header_wrap.custom_minimum_size = Vector2(0.0, 15.0)
	header_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(header_wrap)

	var left_hdr := HBoxContainer.new()
	left_hdr.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	left_hdr.offset_top = -7.0
	left_hdr.offset_bottom = 8.0
	left_hdr.offset_right = 188.0
	left_hdr.add_theme_constant_override("separation", 3)
	left_hdr.alignment = BoxContainer.ALIGNMENT_BEGIN
	header_wrap.add_child(left_hdr)

	_caught_ball_icon = TextureRect.new()
	_caught_ball_icon.name = "SummaryCaughtBallIcon"
	_caught_ball_icon.custom_minimum_size = Vector2(10.0, 10.0)
	_caught_ball_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_caught_ball_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_caught_ball_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_caught_ball_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left_hdr.add_child(_caught_ball_icon)

	_member_lbl = Label.new()
	_member_lbl.name = "SummarySpeciesTitle"
	_member_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_member_lbl, FONT_SZ_TITLE, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	left_hdr.add_child(_member_lbl)

	var lv_wrap := MarginContainer.new()
	lv_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv_wrap.add_theme_constant_override("margin_top", 1)
	lv_wrap.add_theme_constant_override("margin_left", 2)
	left_hdr.add_child(lv_wrap)

	_level_lbl = Label.new()
	_level_lbl.name = "SummaryLevelLabel"
	_level_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_level_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, true)
	lv_wrap.add_child(_level_lbl)

	var cnt_wrap := MarginContainer.new()
	cnt_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cnt_wrap.add_theme_constant_override("margin_top", 1)
	left_hdr.add_child(cnt_wrap)

	_count_lbl = Label.new()
	_count_lbl.name = "SummaryPartyCounter"
	_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_count_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	cnt_wrap.add_child(_count_lbl)

	# Centered subtle PAUSED badge
	var mid_center := CenterContainer.new()
	mid_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_wrap.add_child(mid_center)

	_paused_badge = PanelContainer.new()
	_paused_badge.name = "SummaryPausedBadge"
	_paused_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paused_badge.add_theme_stylebox_override(
		"panel",
		_make_beveled_pill_style(
			Color("#201A13") if in_battle_locked else Color("#15161C"),
			MesozoicUIStyle.COL_AMBER_GOLD if in_battle_locked else MesozoicUIStyle.COL_BRONZE_DIM,
			2.0,
			1.0
		)
	)
	mid_center.add_child(_paused_badge)

	var paused_lbl := Label.new()
	paused_lbl.text = "PAUSED"
	paused_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paused_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	paused_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_label(paused_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT if in_battle_locked else Color("#C8A464"), true)
	_paused_badge.add_child(paused_lbl)

	# Right Actions: [R] RENAME + CLOSE
	var right_hdr := HBoxContainer.new()
	right_hdr.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	right_hdr.offset_left = -124.0
	right_hdr.offset_top = -7.0
	right_hdr.offset_bottom = 8.0
	right_hdr.alignment = BoxContainer.ALIGNMENT_END
	right_hdr.add_theme_constant_override("separation", 3)
	header_wrap.add_child(right_hdr)

	_rename_btn = _make_compact_button("[R] RENAME", false, 5, 2, 1)
	_rename_btn.name = "RenameCreatureButton"
	_rename_btn.pressed.connect(func() -> void: open_rename_modal())
	right_hdr.add_child(_rename_btn)

	var close_btn := _make_danger_button("CLOSE", 5, 2, 1)
	close_btn.name = "SummaryCloseButton"
	close_btn.pressed.connect(close_popup)
	right_hdr.add_child(close_btn)

	# 2. Styled 4-Tab Bar with [Q] / [E] hints and active amber highlight
	var tabs := HBoxContainer.new()
	tabs.name = "SummaryTabBar"
	tabs.add_theme_constant_override("separation", 2)
	vbox.add_child(tabs)

	tabs.add_child(_make_keycap_hint("[Q]"))

	_tab_btns.clear()
	for i in range(TAB_TITLES.size()):
		var b := _make_compact_button(TAB_TITLES[i], i == active_tab, 4, 3, 1)
		b.name = "SummaryTab_%d" % i
		b.clip_text = false
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = TAB_RATIOS[i] if i < TAB_RATIOS.size() else 1.0
		var ti := i
		b.pressed.connect(func() -> void: set_tab(ti))
		tabs.add_child(b)
		_tab_btns.append(b)

	tabs.add_child(_make_keycap_hint("[E]"))

	# 3. Main Content Tray (recessed carved-basalt container)
	_content_box = PanelContainer.new()
	_content_box.name = "SummaryContentTray"
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 3, MesozoicUIStyle.COL_BRONZE_BORDER))
	vbox.add_child(_content_box)

	# 4. Clean Keyboard Footer
	var hint_row := HBoxContainer.new()
	hint_row.name = "InputPromptFooter"
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("separation", 6)
	vbox.add_child(hint_row)

	_footer_lbl = Label.new()
	_footer_lbl.name = "SummaryFooterPromptLabel"
	_footer_lbl.text = "[Q/E] TAB · [←/→] PARTY · [C] CRY · [S] SPRITE · [ESC] CLOSE"
	_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_footer_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	hint_row.add_child(_footer_lbl)


func _update_footer_prompt(is_egg: bool) -> void:
	if not is_instance_valid(_footer_lbl):
		return
	var show_equip := (active_tab == 0 and not in_battle_locked and not from_box and not is_egg)
	if show_equip:
		_footer_lbl.text = "[Q/E] TAB · [←/→] PARTY · [F] EQUIP · [C] CRY · [S] SPRITE · [ESC] CLOSE"
	else:
		_footer_lbl.text = "[Q/E] TAB · [←/→] PARTY · [C] CRY · [S] SPRITE · [ESC] CLOSE"


func _refresh_view() -> void:
	_move_pool_scroll = null
	for i in range(_tab_btns.size()):
		_style_compact_button(_tab_btns[i], i == active_tab, 4, 3, 1)

	if _content_box == null:
		return
	for ch in _content_box.get_children():
		_content_box.remove_child(ch)
		ch.queue_free()
	_radar_ctrl = null
	_sprite_stage = null
	_active_sprite_rect = null

	var src_list := _get_source_list()
	if src_list.is_empty():
		_member_lbl.text = "NO CREATURES"
		if is_instance_valid(_level_lbl):
			_level_lbl.text = ""
		if is_instance_valid(_count_lbl):
			_count_lbl.text = ""
		if is_instance_valid(_rename_btn):
			_rename_btn.disabled = true
		return

	party_index = clampi(party_index, 0, src_list.size() - 1)
	var mon: Dictionary = src_list[party_index]
	var is_egg := bool(mon.get("is_egg", false))
	_update_footer_prompt(is_egg)
	if is_instance_valid(_rename_btn):
		_rename_btn.disabled = is_egg
	if is_egg:
		if is_instance_valid(_caught_ball_icon):
			_caught_ball_icon.visible = false
		_member_lbl.text = "FOSSIL EGG"
		if is_instance_valid(_level_lbl):
			_level_lbl.text = ""
		if is_instance_valid(_count_lbl):
			_count_lbl.text = "(%d/%d)" % [party_index + 1, src_list.size()]
		_build_egg_summary_card(mon)
		return

	if is_instance_valid(_caught_ball_icon):
		_caught_ball_icon.visible = true
		var cball_id := str(mon.get("caught_ball_id", "poke_ball"))
		_caught_ball_icon.texture = PokeBallDatabase.get_ball_icon(cball_id, 10, false)
		_caught_ball_icon.tooltip_text = PokeBallDatabase.get_display_name(cball_id)

	var sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var dex_no := _resolve_dex_number(sp_id)
	var disp_name: String = str(mon.get("display_name", sp_id.capitalize())).to_upper()
	var shiny_str: String = "★ " if bool(mon.get("is_shiny", false)) else ""
	var dex_prefix := ("#%03d " % dex_no) if dex_no > 0 else ""
	_member_lbl.text = "%s%s%s" % [shiny_str, dex_prefix, disp_name]
	if is_instance_valid(_level_lbl):
		_level_lbl.text = "Lv. %d" % int(mon.get("level", 1))
	if is_instance_valid(_count_lbl):
		var box_tag := "BOX " if from_box else ""
		_count_lbl.text = "(%s%d/%d)" % [box_tag, party_index + 1, src_list.size()]

	match active_tab:
		0:
			_build_overview_tab(mon)
		1:
			_build_stats_tab(mon)
		2:
			_build_moveset_tab(mon)
		3:
			_build_manage_moves_tab(mon)


func _build_egg_summary_card(egg: Dictionary) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_subcard_style(Color("#15161D"), MesozoicUIStyle.COL_AMBER_GOLD, 6, 5))
	_content_box.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var rem: int = maxi(0, int(egg.get("hatch_steps_remaining", NurseryManager.DEFAULT_HATCH_STEPS)))
	var tot: int = maxi(1, int(egg.get("hatch_steps_total", NurseryManager.DEFAULT_HATCH_STEPS)))
	var pct: int = clampi(int(round((1.0 - float(rem) / float(tot)) * 100.0)), 0, 100)
	var flame_active := NurseryManager.has_hatch_accelerator_in_party()

	var hdr := Label.new()
	hdr.text = "MYSTERY FOSSIL EGG — INCUBATION %d%%" % pct
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(hdr, FONT_SZ_TITLE, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	v.add_child(hdr)

	var bar := _SummaryMeterBar.new()
	bar.ratio = clampf(float(pct) / 100.0, 0.0, 1.0)
	bar.fill_color = MesozoicUIStyle.COL_AMBER_GOLD
	bar.segmented = true
	bar.segments = 14
	bar.custom_minimum_size = Vector2(180.0, 7.0)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(bar)

	var flavor := "It's warm and vibrating faintly! Ready to hatch very soon!" if rem <= 64 else ("Subtle amber pulses radiate from inside the obsidian shell." if rem <= 160 else "Still quiet inside. Keep walking through the Basin to warm it up!")
	var body := Label.new()
	body.text = "%s\n\nSTEPS REMAINING: %d / %d%s\nORIGIN: ROUTE 1 FOSSIL NURSERY" % [
		flavor, rem, tot,
		" (2x FIRE / FLAME BODY ACTIVE!)" if flame_active else " (Carry a Fire-type partner for 2x speed!)",
	]
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(body, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, false)
	v.add_child(body)


# ==============================================================================
# TAB 0: OVERVIEW — B2W2 LIVING STAGE (LEFT) + STRUCTURED DOSSIER (RIGHT)
# ==============================================================================

func _build_overview_tab(mon: Dictionary) -> void:
	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 5)
	_content_box.add_child(hbox)

	var sp_id := str(mon.get("species_id", "kindlony")).strip_edges().to_lower()
	var is_shiny := bool(mon.get("is_shiny", false))
	var is_fused := bool(mon.get("is_fused", false))
	var is_triple := bool(mon.get("is_triple_fused", false))
	var lv: int = int(mon.get("level", 1))
	var is_primal_ready := (lv >= 20 or bool(mon.get("primal_ready", false)) or is_triple)
	var era := "Tri-Core" if is_triple else ("Fusion" if is_fused else GameState.get_species_era(sp_id))

	var raw_types: Array = mon.get("types", ["Normal"]) as Array
	var clean_types: Array[String] = []
	for tp in raw_types:
		var ts := str(tp).strip_edges()
		if not ts.is_empty() and not clean_types.has(ts) and clean_types.size() < 4:
			clean_types.append(ts)
	if clean_types.is_empty():
		clean_types = ["Normal"]
	var primary_type := clean_types[0].to_lower()

	# ------------------------------------------------------------------
	# LEFT PANE (118px): Living Elemental Stage + Types/Era + Loyalty + [C] CRY / [S] SPRITE
	# ------------------------------------------------------------------
	var left := VBoxContainer.new()
	left.name = "SummaryLeftStagePane"
	left.custom_minimum_size = Vector2(118.0, 0.0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 3)
	hbox.add_child(left)

	# 1. Elemental-Tinted Diorama Stage + Carved Stone Pedestal + Living Sprite
	var stage_bd := MesozoicUIStyle.COL_AMBER_GOLD if (is_shiny or is_triple) else (Color("#A86CE8") if is_fused else MesozoicUIStyle.COL_BRONZE_BORDER)
	var spr_frame := PanelContainer.new()
	spr_frame.name = "SummarySpriteStageFrame"
	spr_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spr_frame.custom_minimum_size = Vector2(116.0, 84.0)
	spr_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_flat_style(Color("#0D0E13"), stage_bd, 1, 2, 2, 2))
	left.add_child(spr_frame)

	var stage_stack := Control.new()
	stage_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_stack.clip_contents = true
	stage_stack.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr_frame.add_child(stage_stack)

	_sprite_stage = _SummarySpriteStage.new()
	_sprite_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sprite_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprite_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_stage.set_theme_context(primary_type, era, is_shiny or is_primal_ready)
	stage_stack.add_child(_sprite_stage)

	var tex_rect := TextureRect.new()
	tex_rect.name = "SummarySpriteRect"
	tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex_rect.offset_left = 8.0
	tex_rect.offset_right = -8.0
	tex_rect.offset_top = 5.0
	tex_rect.offset_bottom = -9.0
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	FusionSpriteBuilder.apply_creature_visual(tex_rect, mon)
	SpriteIdleAnimator.apply_to_canvas_item(tex_rect, mon)
	stage_stack.add_child(tex_rect)
	_active_sprite_rect = tex_rect

	if is_shiny:
		var sh_vfx := ShinySparkleVFX.new()
		sh_vfx.name = "SummaryShinySparkleVFX"
		sh_vfx.z_index = 2
		sh_vfx.scale = Vector2(0.62, 0.62)
		stage_stack.add_child(sh_vfx)
		# Hollow ring perimeter (~26px..44px screen radius at 0.62x scale) so stars frame the silhouette without covering the face
		sh_vfx.set_ring_emission(44.0, 70.0, Vector2(1.0, 0.80))
		sh_vfx.position = Vector2(58.0, 42.0)
		stage_stack.resized.connect(func() -> void:
			if is_instance_valid(sh_vfx):
				sh_vfx.position = stage_stack.size * 0.5
		)
		sh_vfx.set_ambient_active(true)
		sh_vfx.play_entry_burst()

	# Subtle corner ★ indicator if Shiny or Primal-ready
	if is_shiny or is_primal_ready:
		var star_badge := PanelContainer.new()
		star_badge.name = "StageStarBadge"
		star_badge.anchor_left = 1.0
		star_badge.anchor_right = 1.0
		star_badge.anchor_top = 0.0
		star_badge.anchor_bottom = 0.0
		star_badge.offset_left = -36.0 if is_shiny else -16.0
		star_badge.offset_right = -2.0
		star_badge.offset_top = 2.0
		star_badge.offset_bottom = 12.0
		star_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star_badge.add_theme_stylebox_override("panel", _make_beveled_pill_style(Color("#2B1E0E"), MesozoicUIStyle.COL_AMBER_GOLD, 1.0, 1.0))
		var slbl := Label.new()
		slbl.text = "★ SHINY" if is_shiny else "★"
		slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_label(slbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
		star_badge.add_child(slbl)
		stage_stack.add_child(star_badge)

	# 1b. Carved-Bronze < / > Infinite Fusion Custom Alt Sprite Cycler (shown when alt_count > 1)
	var sr_key := SpriteRegistry.resolve_creature_key(mon)
	var sr_alt_cnt := SpriteRegistry.get_alt_count(sr_key)
	if sr_alt_cnt > 1:
		var sr_cur_alt := SpriteRegistry.get_creature_alt_index(mon)
		var alt_bar := PanelContainer.new()
		alt_bar.name = "SummarySpriteAltCycler"
		alt_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		alt_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 3.0, 2.0, 3.0, 2.0))
		left.add_child(alt_bar)

		var alt_hb := HBoxContainer.new()
		alt_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		alt_hb.add_theme_constant_override("separation", 3)
		alt_bar.add_child(alt_hb)

		var prev_alt_btn := Button.new()
		prev_alt_btn.name = "SummaryAltPrevBtn"
		prev_alt_btn.text = "<"
		prev_alt_btn.custom_minimum_size = Vector2(16.0, 13.0)
		prev_alt_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_style_alt_arrow_button(prev_alt_btn)
		prev_alt_btn.pressed.connect(func() -> void: cycle_sprite_alt(-1))
		alt_hb.add_child(prev_alt_btn)

		var alt_lbl := Label.new()
		alt_lbl.name = "SummaryAltLabel"
		alt_lbl.text = SpriteRegistry.get_alt_label(sr_key, sr_cur_alt)
		alt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		alt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		alt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_label(alt_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
		alt_hb.add_child(alt_lbl)

		var next_alt_btn := Button.new()
		next_alt_btn.name = "SummaryAltNextBtn"
		next_alt_btn.text = ">"
		next_alt_btn.custom_minimum_size = Vector2(16.0, 13.0)
		next_alt_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_style_alt_arrow_button(next_alt_btn)
		next_alt_btn.pressed.connect(func() -> void: cycle_sprite_alt(1))
		alt_hb.add_child(next_alt_btn)

	# 2. Type Badge(s) + Era Pill directly below the stage
	var type_box := VBoxContainer.new()
	type_box.name = "SummaryTypePillsBox"
	type_box.add_theme_constant_override("separation", 2)
	left.add_child(type_box)

	var compact_types: bool = clean_types.size() >= 3
	if not compact_types and clean_types.size() == 1:
		# Single type + Era pill cleanly paired on one row!
		var pair_row := HBoxContainer.new()
		pair_row.alignment = BoxContainer.ALIGNMENT_CENTER
		pair_row.add_theme_constant_override("separation", 3)
		type_box.add_child(pair_row)
		pair_row.add_child(_make_type_pill(clean_types[0], false))
		pair_row.add_child(_make_era_pill(era))
	else:
		# 2–4 types: put types on centered row(s) + Era pill right alongside/underneath
		var per_row: int = 2 if clean_types.size() >= 3 else clean_types.size()
		var row_start: int = 0
		while row_start < clean_types.size():
			var trow := HBoxContainer.new()
			trow.alignment = BoxContainer.ALIGNMENT_CENTER
			trow.add_theme_constant_override("separation", 2)
			type_box.add_child(trow)
			var row_end: int = mini(clean_types.size(), row_start + per_row)
			for ti in range(row_start, row_end):
				trow.add_child(_make_type_pill(clean_types[ti], compact_types))
			if row_start == 0 and clean_types.size() == 2:
				trow.add_child(_make_era_pill(era))
			row_start = row_end
		if compact_types:
			var era_row := HBoxContainer.new()
			era_row.alignment = BoxContainer.ALIGNMENT_CENTER
			era_row.add_child(_make_era_pill(era))
			type_box.add_child(era_row)

	# 3. Compact Loyalty / Friendship Bar (♥ 227/255)
	var friendship: int = clampi(int(mon.get("friendship", 70)), 0, 255)
	var high_bond := friendship >= 200
	var loy_card := PanelContainer.new()
	loy_card.name = "SummaryLoyaltyCard"
	loy_card.add_theme_stylebox_override("panel", _make_subcard_style(Color("#121318"), Color("#785630") if high_bond else MesozoicUIStyle.COL_BRONZE_DIM, 4, 2))
	left.add_child(loy_card)

	var loy_vb := VBoxContainer.new()
	loy_vb.add_theme_constant_override("separation", 2)
	loy_card.add_child(loy_vb)

	var loy_top := HBoxContainer.new()
	loy_top.add_theme_constant_override("separation", 3)
	loy_vb.add_child(loy_top)

	var heart_ico := TextureRect.new()
	heart_ico.texture = _get_heart_icon(high_bond)
	heart_ico.custom_minimum_size = Vector2(7.0, 7.0)
	heart_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heart_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heart_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	loy_top.add_child(heart_ico)

	var loy_lbl := Label.new()
	loy_lbl.text = "LOYALTY"
	loy_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loy_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(loy_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	loy_top.add_child(loy_lbl)

	var loy_val := Label.new()
	loy_val.name = "SummaryLoyaltyValueLabel"
	loy_val.text = "%d/255" % friendship
	loy_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	loy_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(loy_val, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT if high_bond else Color("#FFA6C4"), true)
	loy_top.add_child(loy_val)

	var loy_bar := _SummaryMeterBar.new()
	loy_bar.ratio = float(friendship) / 255.0
	loy_bar.fill_color = Color("#F4B83C") if high_bond else Color("#F06896")
	loy_bar.segmented = false
	loy_bar.custom_minimum_size = Vector2(0.0, 4.0)
	loy_vb.add_child(loy_bar)

	# 4. Clean Two-Button Row: [C] CRY | [S] SPRITE
	var act_row := HBoxContainer.new()
	act_row.name = "SummaryStageActionRow"
	act_row.add_theme_constant_override("separation", 3)
	left.add_child(act_row)

	var cry_btn := _make_compact_button("[C] CRY", true, 3, 2, 1)
	cry_btn.name = "SummaryCryButton"
	cry_btn.icon = DexArt.get_cry_speaker_icon()
	cry_btn.expand_icon = false
	cry_btn.add_theme_constant_override("h_separation", 2)
	cry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cry_btn.size_flags_stretch_ratio = 0.90
	cry_btn.pressed.connect(play_active_cry)
	act_row.add_child(cry_btn)

	var change_spr_btn := _make_compact_button("[S] SPRITE", false, 3, 2, 1)
	change_spr_btn.name = "ChangeSpriteButton"
	change_spr_btn.icon = DexArt.get_sprite_spark_icon()
	change_spr_btn.expand_icon = false
	change_spr_btn.add_theme_constant_override("h_separation", 2)
	change_spr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	change_spr_btn.size_flags_stretch_ratio = 1.10
	change_spr_btn.pressed.connect(func() -> void: open_sprite_gallery())
	act_row.add_child(change_spr_btn)

	# ------------------------------------------------------------------
	# RIGHT PANE: Structured B2W2 Dossier (Vitals + Memo + Ability/Relic + Marks)
	# ------------------------------------------------------------------
	var right := VBoxContainer.new()
	right.name = "SummaryRightDossierPane"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 3)
	hbox.add_child(right)

	# Card 1: VITALS CARD (Segmented HP Bar + Cyan EXP Bar + NEXT LV. readout)
	var cur_exp: int = int(mon.get("exp", 0))
	var next_exp: int = maxi(1, GameState.get_exp_for_next_level(lv))
	var rem_exp: int = maxi(0, next_exp - cur_exp)
	var hp_v: int = int(mon.get("hp", 0))
	var max_hp_v: int = maxi(1, int(mon.get("max_hp", 1)))
	var hp_ratio := clampf(float(hp_v) / float(max_hp_v), 0.0, 1.0)
	var hp_col := Color("#4CE07A") if hp_ratio > 0.50 else (Color("#F4B642") if hp_ratio > 0.20 else Color("#E84C42"))

	var vitals_card := PanelContainer.new()
	vitals_card.name = "SummaryVitalsCard"
	vitals_card.add_theme_stylebox_override("panel", _make_subcard_style(Color("#14151B"), MesozoicUIStyle.COL_BRONZE_DIM, 5, 4))
	right.add_child(vitals_card)

	var vit_vb := VBoxContainer.new()
	vit_vb.add_theme_constant_override("separation", 4)
	vitals_card.add_child(vit_vb)

	# HP Row
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 4)
	vit_vb.add_child(hp_row)

	var hp_tag := Label.new()
	hp_tag.text = "HP"
	hp_tag.custom_minimum_size = Vector2(18.0, 0.0)
	hp_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(hp_tag, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, true)
	hp_row.add_child(hp_tag)

	var hp_bar := _SummaryMeterBar.new()
	hp_bar.name = "SummaryHpBar"
	hp_bar.ratio = hp_ratio
	hp_bar.fill_color = hp_col
	hp_bar.segmented = true
	hp_bar.segments = 12
	hp_bar.custom_minimum_size = Vector2(86.0, 6.0)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(hp_bar)

	var hp_val_lbl := Label.new()
	hp_val_lbl.name = "SummaryHpValueLabel"
	hp_val_lbl.text = "%d / %d" % [hp_v, max_hp_v]
	hp_val_lbl.custom_minimum_size = Vector2(42.0, 0.0)
	hp_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(hp_val_lbl, FONT_SZ_BODY, hp_col.lightened(0.18), true)
	hp_row.add_child(hp_val_lbl)

	var pkrs_state := int(mon.get("pokerus_state", 0))
	var pkrs_badge := HD2DMenuIcons.make_pokerus_badge_node(pkrs_state, _font, false)
	if pkrs_badge != null:
		hp_row.add_child(pkrs_badge)

	# EXP Row
	var exp_row := HBoxContainer.new()
	exp_row.add_theme_constant_override("separation", 4)
	vit_vb.add_child(exp_row)

	var exp_tag := Label.new()
	exp_tag.text = "EXP"
	exp_tag.custom_minimum_size = Vector2(18.0, 0.0)
	exp_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(exp_tag, FONT_SZ_BODY, Color("#76C8E2"), true)
	exp_row.add_child(exp_tag)

	var exp_bar := _SummaryMeterBar.new()
	exp_bar.name = "SummaryExpBar"
	exp_bar.ratio = clampf(float(cur_exp) / float(next_exp), 0.0, 1.0)
	exp_bar.fill_color = Color("#2ED0F0")
	exp_bar.segmented = false
	exp_bar.custom_minimum_size = Vector2(64.0, 5.0)
	exp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exp_row.add_child(exp_bar)

	var exp_val_lbl := Label.new()
	exp_val_lbl.name = "SummaryExpValueLabel"
	exp_val_lbl.text = "%d / %d · NEXT LV. %d" % [cur_exp, next_exp, rem_exp]
	exp_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	exp_val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(exp_val_lbl, FONT_SZ_BODY, Color("#B4DDE8"), false)
	exp_row.add_child(exp_val_lbl)

	# Card 2: B2W2 TRAINER MEMO CARD (Nature + Origin + Caught Ball + Personality Trait)
	var memo_card := PanelContainer.new()
	memo_card.name = "SummaryTrainerMemoCard"
	memo_card.add_theme_stylebox_override("panel", _make_subcard_style(Color("#14151B"), MesozoicUIStyle.COL_BRONZE_DIM, 5, 4))
	right.add_child(memo_card)

	var memo_vb := VBoxContainer.new()
	memo_vb.add_theme_constant_override("separation", 3)
	memo_card.add_child(memo_vb)

	var memo_hdr_row := HBoxContainer.new()
	memo_hdr_row.add_theme_constant_override("separation", 4)
	memo_vb.add_child(memo_hdr_row)

	var memo_hdr := Label.new()
	memo_hdr.text = "TRAINER MEMO"
	memo_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(memo_hdr, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD, true)
	memo_hdr_row.add_child(memo_hdr)

	var origin_pretty := _format_zone_title(str(mon.get("origin_zone", "basalt_haven")))
	var origin_lbl := Label.new()
	origin_lbl.name = "SummaryOriginLabel"
	origin_lbl.text = "Met at %s" % origin_pretty
	origin_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(origin_lbl, FONT_SZ_BODY, Color("#DECBA8"), false)
	memo_hdr_row.add_child(origin_lbl)

	var memo_div := ColorRect.new()
	memo_div.custom_minimum_size = Vector2(0.0, 1.0)
	memo_div.color = Color("#2C241B")
	memo_vb.add_child(memo_div)

	var base_nat := str(mon.get("nature", "hardy")).strip_edges().to_lower()
	var ov_nat := str(mon.get("nature_stat_override", "")).strip_edges().to_lower()
	var nat_row := HBoxContainer.new()
	nat_row.add_theme_constant_override("separation", 4)
	memo_vb.add_child(nat_row)

	var nat_lbl := Label.new()
	nat_lbl.name = "NatureLabel"
	nat_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not ov_nat.is_empty() and ov_nat != base_nat:
		nat_lbl.text = "NATURE: %s · MINT %s" % [base_nat.capitalize(), _format_nature_inline(ov_nat)]
	else:
		nat_lbl.text = "NATURE: %s" % _format_nature_inline(GameState.get_effective_nature(mon))
	_style_label(nat_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, true)
	nat_row.add_child(nat_lbl)

	var ball_tag := Label.new()
	ball_tag.text = PokeBallDatabase.get_display_name(str(mon.get("caught_ball_id", "poke_ball"))).to_upper()
	ball_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(ball_tag, FONT_SZ_BODY, Color("#A8987D"), false)
	nat_row.add_child(ball_tag)

	var trait_lbl := Label.new()
	trait_lbl.name = "SummaryPersonalityLabel"
	trait_lbl.text = _get_personality_trait(mon)
	trait_lbl.clip_text = true
	_style_label(trait_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	memo_vb.add_child(trait_lbl)

	# Card 3: ABILITY & HELD RELIC SPLIT SUB-PANELS
	var ab_rel_row := HBoxContainer.new()
	ab_rel_row.name = "SummaryAbilityRelicRow"
	ab_rel_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab_rel_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ab_rel_row.add_theme_constant_override("separation", 4)
	right.add_child(ab_rel_row)

	# 3A. Ability Sub-Card
	var ab_card := PanelContainer.new()
	ab_card.name = "SummaryAbilityCard"
	ab_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab_card.size_flags_stretch_ratio = 1.06
	ab_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ab_card.add_theme_stylebox_override("panel", _make_subcard_style(Color("#14151B"), MesozoicUIStyle.COL_BRONZE_BORDER, 5, 4))
	ab_rel_row.add_child(ab_card)

	var ab_vb := VBoxContainer.new()
	ab_vb.add_theme_constant_override("separation", 3)
	ab_card.add_child(ab_vb)

	var ab_raw := str(mon.get("ability", "")).strip_edges()
	var ab_disp := ab_raw.replace("_", " ").capitalize() if not ab_raw.is_empty() else "Prehistoric Instinct"
	var ab_hdr := HBoxContainer.new()
	ab_hdr.add_theme_constant_override("separation", 3)
	ab_vb.add_child(ab_hdr)

	var ab_k := Label.new()
	ab_k.text = "ABILITY"
	_style_label(ab_k, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	ab_hdr.add_child(ab_k)

	var ab_lbl := Label.new()
	ab_lbl.name = "AbilityLabel"
	ab_lbl.text = ab_disp.to_upper()
	ab_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab_lbl.clip_text = true
	_style_label(ab_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	ab_hdr.add_child(ab_lbl)

	var ab_div := ColorRect.new()
	ab_div.custom_minimum_size = Vector2(0.0, 1.0)
	ab_div.color = Color("#2C241B")
	ab_vb.add_child(ab_div)

	var ab_desc := Label.new()
	ab_desc.text = GameState.get_ability_description(ab_raw)
	ab_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ab_desc.max_lines_visible = 3
	ab_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ab_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(ab_desc, FONT_SZ_BODY, Color("#DDD4C0"), false)
	ab_vb.add_child(ab_desc)

	var is_ha := (ab_raw.to_lower() == GameState.get_species_hidden_ability(sp_id).to_lower() and not ab_raw.is_empty())
	var ab_foot := Label.new()
	ab_foot.text = "TRAIT SLOT: HIDDEN ★" if is_ha else "TRAIT SLOT: SPECIES INNATE"
	_style_label(ab_foot, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD if is_ha else Color("#807564"), false)
	ab_vb.add_child(ab_foot)

	# 3B. Held Relic Sub-Card (clickable to equip/unequip outside battle!)
	var held_raw := str(mon.get("held_item", "")).strip_edges().to_lower()
	var has_relic := not held_raw.is_empty()
	var rel_card := PanelContainer.new()
	rel_card.name = "SummaryHeldRelicCard"
	rel_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rel_card.size_flags_stretch_ratio = 0.94
	rel_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rel_card.add_theme_stylebox_override(
		"panel",
		_make_subcard_style(Color("#14151B"), MesozoicUIStyle.COL_AMBER_GOLD if has_relic else MesozoicUIStyle.COL_BRONZE_DIM, 5, 4)
	)
	if not in_battle_locked and not from_box:
		rel_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		rel_card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				open_relic_picker()
		)
	ab_rel_row.add_child(rel_card)

	var rel_vb := VBoxContainer.new()
	rel_vb.add_theme_constant_override("separation", 3)
	rel_card.add_child(rel_vb)

	var rel_hdr := HBoxContainer.new()
	rel_vb.add_child(rel_hdr)

	var rel_tag := Label.new()
	rel_tag.text = "HELD RELIC"
	rel_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(rel_tag, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
	rel_hdr.add_child(rel_tag)

	var rel_state_lbl := Label.new()
	rel_state_lbl.text = "EQUIPPED" if has_relic else "OPEN"
	_style_label(rel_state_lbl, FONT_SZ_BODY, Color("#8CE0F4") if has_relic else Color("#6E6557"), true)
	rel_hdr.add_child(rel_state_lbl)

	var rel_div := ColorRect.new()
	rel_div.custom_minimum_size = Vector2(0.0, 1.0)
	rel_div.color = Color("#2C241B")
	rel_vb.add_child(rel_div)

	var rel_top := HBoxContainer.new()
	rel_top.add_theme_constant_override("separation", 3)
	rel_vb.add_child(rel_top)

	var rel_ico := TextureRect.new()
	rel_ico.name = "SummaryHeldRelicIcon"
	rel_ico.texture = _get_relic_icon(has_relic, _get_relic_color(held_raw))
	rel_ico.custom_minimum_size = Vector2(9.0, 9.0)
	rel_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rel_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rel_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rel_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rel_top.add_child(rel_ico)

	var rel_name := Label.new()
	rel_name.name = "SummaryHeldRelicName"
	rel_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rel_name.clip_text = true
	var relic_equip_locked := in_battle_locked or from_box
	if has_relic:
		rel_name.text = _get_relic_display_name(held_raw).to_upper()
		_style_label(rel_name, FONT_SZ_BODY, Color("#98E2F4") if not relic_equip_locked else Color("#729BA8"), true)
	else:
		rel_name.text = "NONE" if relic_equip_locked else "NONE — [F] EQUIP"
		_style_label(rel_name, FONT_SZ_BODY, Color("#6A6256") if relic_equip_locked else Color("#B4A68E"), false)
		if relic_equip_locked:
			rel_ico.modulate = Color(0.68, 0.65, 0.60, 0.65)
	rel_top.add_child(rel_name)

	var rel_desc := Label.new()
	rel_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rel_desc.max_lines_visible = 4
	rel_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rel_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if has_relic:
		rel_desc.text = _get_relic_description(held_raw)
		_style_label(rel_desc, FONT_SZ_BODY, Color("#CFC6B2"), false)
	else:
		rel_desc.text = "Attach a Paleo-Relic from Bag outside battle." if in_battle_locked else "Press [F] or click to attach a Paleo-Relic."
		_style_label(rel_desc, FONT_SZ_BODY, Color("#7A7060") if relic_equip_locked else Color("#8E8372"), false)
	rel_vb.add_child(rel_desc)

	# Only show the footer when battle-locked, storage-locked, or a relic is equipped
	# (omit redundant "[F] / CLICK TO EQUIP" when open so "NONE — [F] EQUIP" + helper line breathe cleanly)
	if in_battle_locked or from_box or has_relic:
		var rel_foot := Label.new()
		rel_foot.name = "SummaryHeldRelicFooter"
		rel_foot.text = "STATUS: BATTLE LOCKED" if in_battle_locked else ("STORAGE LOCKED" if from_box else "[F] / CLICK TO SWAP")
		_style_label(rel_foot, FONT_SZ_BODY, Color("#7A7060") if relic_equip_locked else MesozoicUIStyle.COL_AMBER_GOLD, false)
		rel_vb.add_child(rel_foot)

	# Optional Fusion Controls Row (for 2-part spliced creatures)
	if is_fused and not is_triple:
		var fusion_row := HBoxContainer.new()
		fusion_row.name = "FusionControlsRow"
		fusion_row.add_theme_constant_override("separation", 4)
		right.add_child(fusion_row)

		var cur_var := FusionSpriteBuilder.normalize_variant(str(mon.get("fusion_sprite_variant", FusionSpriteBuilder.VARIANT_BADASS)))
		var cur_idx := maxi(0, int(mon.get("fusion_sprite_index", 0)))
		var cur_var_lbl := "CLASSIC" if cur_var == FusionSpriteBuilder.VARIANT_REFERENCE else "APEX"
		var var_btn := _make_compact_button("[V] %s%s" % [cur_var_lbl, " #%d" % (cur_idx + 1) if cur_idx > 0 else ""], true, 4, 2, 1)
		var_btn.name = "VariantToggleButton"
		var_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var_btn.pressed.connect(func() -> void: cycle_active_fusion_variant())
		fusion_row.add_child(var_btn)

		var rev_count := int(GameState.bag.get("helix_reverser", 0)) + int(GameState.bag.get("amber_reverser", 0)) + int(GameState.bag.get("dna_reverser", 0))
		var can_rev := GameState.can_reverse_party_fusion(party_index, is_at_valencius_lab)
		var rev_txt := "REVERSE (LAB)" if is_at_valencius_lab else "REVERSE (x%d)" % rev_count
		var rev_btn := _make_compact_button(rev_txt, false, 4, 2, 1)
		rev_btn.name = "DnaReverseButton"
		rev_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rev_btn.disabled = not can_rev
		rev_btn.tooltip_text = "Swap Head <-> Body DNA" if can_rev else "Requires a DNA Reverser (or visit Prof. von Valencius's Lab)"
		rev_btn.pressed.connect(func() -> void: reverse_active_fusion())
		fusion_row.add_child(rev_btn)

	# Card 4: APEX RIBBONS / MARKS STRIP (Slim bottom row inside right pane)
	var marks_card := PanelContainer.new()
	marks_card.name = "SummaryMarksStrip"
	marks_card.add_theme_stylebox_override("panel", _make_subcard_style(Color("#111217"), MesozoicUIStyle.COL_BRONZE_DIM, 5, 2))
	right.add_child(marks_card)

	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 4)
	marks_card.add_child(m_row)

	var m_hdr := Label.new()
	m_hdr.text = "MARKS"
	m_hdr.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(m_hdr, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, true)
	m_row.add_child(m_hdr)

	var earned_loyalty := friendship >= 200
	var earned_trial := (not GameState.badges.is_empty()) or (not GameState.cleared_apex_trials.is_empty()) or (not GameState.trial_emblems.is_empty())
	var earned_fusion := is_fused or is_triple
	var earned_primal := is_shiny or is_primal_ready
	var earned_apex := bool(mon.get("epoch_champion", false)) or lv >= 50

	var mark_defs: Array[Dictionary] = [
		{ "id": "loyalty", "label": "LOYALTY ★", "earned": earned_loyalty, "tip": "Max-Bond Loyalty Mark (200+ Friendship)" },
		{ "id": "trial",   "label": "TRIAL",     "earned": earned_trial,   "tip": "Warden Trial Ribbon (Cleared an Warden Trial)" },
		{ "id": "fusion",  "label": "FUSION",    "earned": earned_fusion,  "tip": "Resonance Splice Mark (DNA Fused Species)" },
		{ "id": "primal",  "label": "PRIMAL",    "earned": earned_primal,  "tip": "Primal Awakening / Shiny Spark Mark" },
		{ "id": "apex",    "label": "EPOCH",     "earned": earned_apex,    "tip": "Hall of Epochs Champion Mark" },
	]
	var earned_names: PackedStringArray = PackedStringArray()
	for md in mark_defs:
		var is_on := bool(md["earned"])
		var ico := TextureRect.new()
		ico.texture = _get_mark_icon(str(md["id"]), is_on)
		ico.custom_minimum_size = Vector2(9.0, 9.0)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.tooltip_text = str(md["tip"])
		m_row.add_child(ico)
		if is_on:
			earned_names.append(str(md["label"]))

	var m_spacer := Control.new()
	m_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_row.add_child(m_spacer)

	var m_summary := Label.new()
	m_summary.name = "SummaryMarksCountLabel"
	m_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	m_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if earned_names.is_empty():
		m_summary.text = "0/5 EARNED"
		_style_label(m_summary, FONT_SZ_BODY, Color("#736B5E"), false)
	else:
		var first_tags := earned_names.slice(0, mini(2, earned_names.size()))
		m_summary.text = "%s (%d/5)" % [" · ".join(first_tags), earned_names.size()]
		_style_label(m_summary, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	m_row.add_child(m_summary)


# ==============================================================================
# TAB 1: STATS & EVs (CARVED-BASALT RADAR + SEGMENTED EV METERS)
# ==============================================================================

func _build_stats_tab(mon: Dictionary) -> void:
	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 6)
	_content_box.add_child(hbox)

	# Left: Recessed Basalt Hexagonal Stat Radar
	var radar_frame := PanelContainer.new()
	radar_frame.custom_minimum_size = Vector2(126.0, 0.0)
	radar_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	radar_frame.add_theme_stylebox_override("panel", _make_subcard_style(Color("#111217"), MesozoicUIStyle.COL_BRONZE_BORDER, 3, 3))
	hbox.add_child(radar_frame)

	var radar_vb := VBoxContainer.new()
	radar_vb.add_theme_constant_override("separation", 2)
	radar_frame.add_child(radar_vb)

	var rad_title := Label.new()
	rad_title.text = "STAT PROFILE"
	rad_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(rad_title, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD, true)
	radar_vb.add_child(rad_title)

	_radar_ctrl = _HexStatRadar.new()
	_radar_ctrl.custom_minimum_size = Vector2(116.0, 112.0)
	_radar_ctrl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_radar_ctrl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_radar_ctrl.label_font = _font
	_radar_ctrl.set_stats({
		"hp": int(mon.get("max_hp", 20)),
		"atk": int(mon.get("atk", 10)),
		"def": int(mon.get("def", 10)),
		"sp_atk": int(mon.get("sp_atk", 10)),
		"sp_def": int(mon.get("sp_def", 10)),
		"spd": int(mon.get("spd", 10)),
	}, GameState._ensure_member_evs(mon))
	radar_vb.add_child(_radar_ctrl)

	var legend_row := HBoxContainer.new()
	legend_row.alignment = BoxContainer.ALIGNMENT_CENTER
	legend_row.add_theme_constant_override("separation", 4)
	radar_vb.add_child(legend_row)

	var sw_stat := ColorRect.new()
	sw_stat.custom_minimum_size = Vector2(5.0, 5.0)
	sw_stat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw_stat.color = Color("#FFB84D")
	legend_row.add_child(sw_stat)

	var lg_s := Label.new()
	lg_s.text = "STAT"
	_style_label(lg_s, FONT_SZ_BODY, Color("#FFE28A"), false)
	legend_row.add_child(lg_s)

	var sw_gap := Control.new()
	sw_gap.custom_minimum_size = Vector2(4.0, 1.0)
	legend_row.add_child(sw_gap)

	var sw_ev := ColorRect.new()
	sw_ev.custom_minimum_size = Vector2(5.0, 5.0)
	sw_ev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw_ev.color = Color("#56D8F8")
	legend_row.add_child(sw_ev)

	var lg_e := Label.new()
	lg_e.text = "EVs"
	_style_label(lg_e, FONT_SZ_BODY, Color("#9AE8FC"), false)
	legend_row.add_child(lg_e)

	# Right: Stat Values + EV Progress Bars highlighting 252 Maxed Stats
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 3)
	hbox.add_child(right)

	var evs: Dictionary = GameState._ensure_member_evs(mon)
	var total_ev: int = GameState.get_total_evs(mon)
	var nat_id: String = GameState.get_effective_nature(mon)

	var hdr_card := PanelContainer.new()
	hdr_card.add_theme_stylebox_override("panel", _make_subcard_style(Color("#14151B"), MesozoicUIStyle.COL_BRONZE_DIM, 5, 3))
	right.add_child(hdr_card)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 4)
	hdr_card.add_child(hdr_row)

	var min_grind: bool = DifficultyManager.is_minimal_grinding_enabled()
	var hdr := Label.new()
	if min_grind:
		hdr.text = "MINIMAL GRINDING · ALL 31 IVs · 0 EVs"
		hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_label(hdr, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT, true)
	else:
		var pkrs_ev_tag := " · 2x EV" if GameState.has_pokerus_ev_boost(mon) else ""
		hdr.text = "EFFORT VALUES: %d / %d%s" % [total_ev, GameState.MAX_TOTAL_EV, pkrs_ev_tag]
		hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_label(hdr, FONT_SZ_BODY, Color("#DC96FF") if GameState.has_pokerus_ev_boost(mon) else (MesozoicUIStyle.COL_AMBER_BRIGHT if total_ev >= GameState.MAX_TOTAL_EV else MesozoicUIStyle.COL_AMBER_GOLD), true)
	hdr_row.add_child(hdr)

	var ev_pkrs_badge := HD2DMenuIcons.make_pokerus_badge_node(int(mon.get("pokerus_state", 0)), _font, true)
	if ev_pkrs_badge != null:
		hdr_row.add_child(ev_pkrs_badge)

	var stats_card := PanelContainer.new()
	stats_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_card.add_theme_stylebox_override("panel", _make_subcard_style(Color("#121318"), MesozoicUIStyle.COL_BRONZE_DIM, 5, 4))
	right.add_child(stats_card)

	var stats_vb := VBoxContainer.new()
	stats_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_vb.add_theme_constant_override("separation", 8)
	stats_card.add_child(stats_vb)

	var stat_rows: Array[Array] = [
		["HP",     "max_hp", "hp"],
		["ATK",    "atk",    "atk"],
		["DEF",    "def",    "def"],
		["SP.ATK", "sp_atk", "sp_atk"],
		["SP.DEF", "sp_def", "sp_def"],
		["SPEED",  "spd",    "spd"],
	]
	var ht_list: Array = mon.get("hyper_trained_stats", []) as Array if (mon.get("hyper_trained_stats") is Array) else []
	for spec in stat_rows:
		var lbl_txt: String = str(spec[0])
		var stat_k: String = str(spec[1])
		var ev_k: String = str(spec[2])
		var val: int = int(mon.get(stat_k, 10))
		var ev_v: int = int(evs.get(ev_k, 0))
		var is_max_ev: bool = ev_v >= GameState.MAX_EV_PER_STAT
		var is_ht: bool = (not min_grind) and ht_list.has(ev_k)
		var nat_mod: float = GameState.get_nature_modifier(nat_id, ev_k)
		var nat_mark: String = "▲" if nat_mod > 1.01 else ("▼" if nat_mod < 0.99 else "")

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		stats_vb.add_child(row)

		var name_l := Label.new()
		name_l.custom_minimum_size = Vector2(64.0, 0.0)
		name_l.text = "%s%s %d" % [lbl_txt, nat_mark, val]
		var n_col := Color("#FF8866") if nat_mod > 1.01 else (Color("#70B8FF") if nat_mod < 0.99 else MesozoicUIStyle.COL_CREAM_TEXT)
		_style_label(name_l, FONT_SZ_BODY, n_col, nat_mod > 1.01)
		row.add_child(name_l)

		var bar := _SummaryMeterBar.new()
		bar.ratio = 1.0 if min_grind else clampf(float(ev_v) / float(GameState.MAX_EV_PER_STAT), 0.0, 1.0)
		bar.fill_color = Color("#F4B83C") if (min_grind or is_max_ev) else Color("#38C8E8")
		bar.segmented = true
		bar.segments = 10
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(64.0, 6.0)
		row.add_child(bar)

		var ev_l := Label.new()
		ev_l.custom_minimum_size = Vector2(46.0, 0.0)
		ev_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if min_grind:
			ev_l.text = "★31 IV"
		elif is_ht and is_max_ev:
			ev_l.text = "HT·252"
		elif is_ht:
			ev_l.text = "HT %d" % ev_v
		elif is_max_ev:
			ev_l.text = "★252"
		else:
			ev_l.text = "EV %d" % ev_v
		_style_label(ev_l, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT if (min_grind or is_max_ev or is_ht) else MesozoicUIStyle.COL_MUTED_SAND, min_grind or is_max_ev or is_ht)
		row.add_child(ev_l)

	var birth_nat := str(mon.get("nature", nat_id)).strip_edges().to_lower()
	var mint_ov_s := str(mon.get("nature_stat_override", "")).strip_edges().to_lower()
	var mint_tag := " [MINTED]" if (not mint_ov_s.is_empty() and mint_ov_s != birth_nat) else ""
	var nat_foot := Label.new()
	nat_foot.text = "NATURE: %s%s  (▲ +10%% / ▼ -10%%)" % [_format_nature_inline(nat_id), mint_tag]
	nat_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(nat_foot, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD if not mint_tag.is_empty() else MesozoicUIStyle.COL_MUTED_SAND, false)
	right.add_child(nat_foot)


# ==============================================================================
# TAB 2: MOVESET (ELEMENTAL TYPE PILLS + ROLE / POWER / COOLDOWN CARDS)
# ==============================================================================

func _build_moveset_tab(mon: Dictionary) -> void:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	_content_box.add_child(list)

	var known: Array = mon.get("moves", []) as Array
	if known.is_empty():
		var empty := Label.new()
		empty.text = "No moves learned."
		_style_label(empty, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
		list.add_child(empty)
		return

	for raw_id in known:
		var mid := str(raw_id).strip_edges().to_lower()
		var mv: MoveVFXData = MoveDatabase.get_move(mid)
		var elem := mv.element_type if mv != null else "Normal"
		var type_col: Color = MoveDatabase.TYPE_COLORS.get(elem, MesozoicUIStyle.COL_BRONZE_BORDER) as Color

		var card := PanelContainer.new()
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_subcard_style(Color("#15161D"), MesozoicUIStyle.COL_BRONZE_BORDER.lerp(type_col, 0.35), 5, 4))
		list.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.add_theme_constant_override("separation", 2)
		card.add_child(cvb)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		cvb.add_child(row)

		var tpill := _make_type_pill(elem, false)
		tpill.custom_minimum_size = Vector2(58.0, 0.0)
		tpill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tpill)

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.text = mv.display_name.to_upper() if mv != null else mid.replace("_", " ").to_upper()
		_style_label(name_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_CREAM_TEXT, true)
		row.add_child(name_lbl)

		var meta_lbl := Label.new()
		meta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if mv != null:
			var cat_s := "PHY" if mv.category == MoveVFXData.Category.PHYSICAL else ("SPC" if mv.category == MoveVFXData.Category.SPECIAL else "STA")
			var pwr_s := "--" if mv.power <= 0 else str(mv.power)
			var role_tag := get_move_role_tag(mv)
			var tags: PackedStringArray = get_move_tactical_tags(mv)
			var tag_str := (" [%s]" % "/".join(tags)) if not tags.is_empty() else ""
			meta_lbl.text = "%s · %s · PWR %s · %.1fs%s" % [role_tag, cat_s, pwr_s, mv.cooldown, tag_str]
		else:
			meta_lbl.text = "CD 2.0s"
		_style_label(meta_lbl, FONT_SZ_BODY, Color("#D4C8AE"), false)
		row.add_child(meta_lbl)

		var sub_lbl := Label.new()
		sub_lbl.clip_text = true
		sub_lbl.text = _format_move_tactical_summary(mv)
		_style_label(sub_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_MUTED_SAND, false)
		cvb.add_child(sub_lbl)

	# Universal Mega Evolution Status Banner (Rayquaza Dragon Ascent Tutor + All 44 Mega-Capable Species!)
	var sp_clean := str(mon.get("species_id", "")).strip_edges().to_lower()
	if sp_clean == "rayquaza":
		var knows_da := false
		for raw_m in known:
			if str(raw_m).strip_edges().to_lower() == "dragon_ascent":
				knows_da = true
				break
		if knows_da:
			var mega_pill := PanelContainer.new()
			mega_pill.name = "RayquazaMegaReadyPill"
			mega_pill.add_theme_stylebox_override("panel", _make_subcard_style(Color("#122820"), Color("#58FFA8"), 6, 3))
			var mlbl := Label.new()
			mlbl.text = "★ MEGA RAYQUAZA READY — Press [R] MEGA in Battle! (780 BST · Delta Stream)"
			mlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_style_label(mlbl, FONT_SZ_BODY, Color("#A8FFD0"), true)
			mega_pill.add_child(mlbl)
			list.add_child(mega_pill)
		elif not in_battle_locked:
			var teach_btn := _make_compact_button("★ TEACH DRAGON ASCENT (UNLOCKS MEGA RAYQUAZA)", true, 6, 3, 1)
			teach_btn.name = "TeachDragonAscentButton"
			teach_btn.pressed.connect(func() -> void:
				var m_list: Array = mon.get("moves", []) as Array
				if m_list.size() < 4:
					m_list.append("dragon_ascent")
				else:
					m_list[0] = "dragon_ascent"
				mon["moves"] = m_list
				var lrn: Array = mon.get("learned_moves", []) as Array
				if not lrn.has("dragon_ascent"):
					lrn.append("dragon_ascent")
					mon["learned_moves"] = lrn
				if GameState != null:
					GameState.save_game()
				if AudioManager != null:
					AudioManager.play_sfx("item_get", 0.02, -3.0)
				_refresh_view()
			)
			list.add_child(teach_btn)
	else:
		var mega_forms := LegendaryFormManager.get_mega_forms_for_species(sp_clean)
		if not mega_forms.is_empty():
			var held_now := str(mon.get("held_item", "")).strip_edges().to_lower()
			var matched_mega: Dictionary = {}
			var stone_names: Array[String] = []
			for mf in mega_forms:
				var req_st := str(mf.get("required_item_id", "")).strip_edges().to_lower()
				if not req_st.is_empty():
					var st_disp := req_st.replace("_", " ").capitalize()
					if GameState != null and GameState.HELD_RELIC_CATALOG.has(req_st):
						st_disp = str((GameState.HELD_RELIC_CATALOG[req_st] as Dictionary).get("display_name", st_disp))
					if not stone_names.has(st_disp):
						stone_names.append(st_disp)
					if held_now == req_st:
						matched_mega = mf
			if not matched_mega.is_empty():
				var m_name := str(matched_mega.get("display_name", "MEGA FORM")).to_upper()
				var m_ab_id := str(matched_mega.get("ability_id", ""))
				var m_ab_nm := str(AbilityManager.get_ability_data(m_ab_id).get("name", m_ab_id.capitalize()))
				var mega_pill := PanelContainer.new()
				mega_pill.name = "MegaEvolutionReadyPill"
				mega_pill.add_theme_stylebox_override("panel", _make_subcard_style(Color("#122820"), Color("#58FFA8"), 6, 3))
				var mlbl := Label.new()
				mlbl.text = "★ %s READY — Press [R] MEGA in Battle! (%s · Replaces PRML)" % [m_name, m_ab_nm]
				mlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_style_label(mlbl, FONT_SZ_BODY, Color("#A8FFD0"), true)
				mega_pill.add_child(mlbl)
				list.add_child(mega_pill)
			elif not stone_names.is_empty():
				var hint_pill := PanelContainer.new()
				hint_pill.name = "MegaCapableHintPill"
				hint_pill.add_theme_stylebox_override("panel", _make_subcard_style(Color("#182028"), Color("#6CA8B8"), 6, 3))
				var hlbl := Label.new()
				hlbl.text = "★ MEGA CAPABLE — Equip %s for Turn-1 [R] MEGA (Replaces PRML)" % " / ".join(stone_names)
				hlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_style_label(hlbl, FONT_SZ_BODY, Color("#C4E6F0"), false)
				hint_pill.add_child(hlbl)
				list.add_child(hint_pill)

	if not in_battle_locked:
		var manage_btn := _make_compact_button("MANAGE / SWAP MOVES", true, 6, 3, 1)
		manage_btn.name = "OpenManageMovesButton"
		manage_btn.pressed.connect(func() -> void: set_tab(3))
		list.add_child(manage_btn)


# ==============================================================================
# TAB 3: MANAGE MOVES (ACTIVE 4 SLOTS + BRONZE-SCROLLABLE RELEARN POOL)
# ==============================================================================

func _build_manage_moves_tab(mon: Dictionary) -> void:
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 3)
	_content_box.add_child(outer)

	_manage_feedback_lbl = Label.new()
	_manage_feedback_lbl.name = "ManageMovesFeedbackLabel"
	_manage_feedback_lbl.text = "Move swapping is locked during battle." if in_battle_locked else "Select a slot, then EQUIP a move. Scroll with ↑/↓ or the wheel."
	_style_label(_manage_feedback_lbl, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_BRIGHT if not in_battle_locked else Color("#E86A60"), false)
	outer.add_child(_manage_feedback_lbl)

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 5)
	outer.add_child(cols)

	# Left Column: 4 Active PB Ranked Moves
	var left_v := VBoxContainer.new()
	left_v.custom_minimum_size = Vector2(142.0, 0.0)
	left_v.add_theme_constant_override("separation", 3)
	cols.add_child(left_v)

	var active_hdr := Label.new()
	active_hdr.text = "ACTIVE SLOTS (1-4)"
	_style_label(active_hdr, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD, true)
	left_v.add_child(active_hdr)

	var known: Array = mon.get("moves", []) as Array
	selected_manage_slot = clampi(selected_manage_slot, 0, GameState.MAX_MOVES - 1)
	for si in range(GameState.MAX_MOVES):
		var is_sel := (si == selected_manage_slot)
		var slot_btn := Button.new()
		slot_btn.name = "ActiveMoveSlotBtn_%d" % si
		slot_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		slot_btn.clip_text = true
		slot_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if si < known.size():
			var mid := str(known[si]).strip_edges().to_lower()
			var mv: MoveVFXData = MoveDatabase.get_move(mid)
			var elem := mv.element_type if mv != null else "Normal"
			var m_title := mv.display_name.to_upper() if mv != null else mid.replace("_", " ").to_upper()
			var pwr_s := "--" if (mv == null or mv.power <= 0) else str(mv.power)
			var cd_s := ("%.1fs" % mv.cooldown) if mv != null else "2.0s"
			slot_btn.text = "%d. %s\n%s · P:%s · %s" % [si + 1, m_title, elem.left(3).to_upper(), pwr_s, cd_s]
		else:
			slot_btn.text = "%d. [OPEN SLOT]\nClick EQUIP to fill" % (si + 1)
		_style_compact_button(slot_btn, is_sel, 4, 2, 1)
		var cap_si := si
		slot_btn.pressed.connect(func() -> void:
			# Keep the move under the pointer when changing the destination.
			var previous := left_v.get_node("ActiveMoveSlotBtn_%d" % selected_manage_slot) as Button
			_style_compact_button(previous, false, 4, 2, 1)
			selected_manage_slot = cap_si
			_style_compact_button(slot_btn, true, 4, 2, 1)
		)
		left_v.add_child(slot_btn)

	# Right Column: Scrollable Learned & Relearnable Move Pool
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 3)
	cols.add_child(right_v)

	var pool_hdr := Label.new()
	pool_hdr.text = "LEARNED & RELEARNABLE POOL"
	_style_label(pool_hdr, FONT_SZ_BODY, MesozoicUIStyle.COL_AMBER_GOLD, true)
	right_v.add_child(pool_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(scroll)
	_move_pool_scroll = scroll
	scroll.name = "MovePoolScroll"
	DexArt.apply_bronze_scrollbar(scroll)

	var pool_margin := MarginContainer.new()
	pool_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_margin.add_theme_constant_override("margin_right", 2)
	scroll.add_child(pool_margin)

	var pool_list := VBoxContainer.new()
	pool_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_list.add_theme_constant_override("separation", 2)
	pool_margin.add_child(pool_list)

	var pool := GameState.get_creature_manageable_move_pool(mon)
	for entry in pool:
		var p_mid := str(entry.get("move_id", ""))
		var p_src := str(entry.get("source", "LV"))
		var is_eq := bool(entry.get("is_active", false))
		var mv: MoveVFXData = MoveDatabase.get_move(p_mid)
		if mv == null:
			continue
		var type_col: Color = MoveDatabase.TYPE_COLORS.get(mv.element_type, MesozoicUIStyle.COL_BRONZE_DIM) as Color
		var row_p := PanelContainer.new()
		row_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_p.add_theme_stylebox_override(
			"panel",
			_make_subcard_style(Color("#1A2018") if is_eq else Color("#15161D"), MesozoicUIStyle.COL_BRONZE_DIM.lerp(type_col, 0.30), 4, 2)
		)
		pool_list.add_child(row_p)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 4)
		row_p.add_child(rh)

		var info := Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.clip_text = true
		info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var pwr_s := "--" if mv.power <= 0 else str(mv.power)
		info.text = "%s (%s) · %s · P:%s · %.1fs" % [
			mv.display_name.to_upper(), p_src, mv.element_type.left(3).to_upper(), pwr_s, mv.cooldown
		]
		_style_label(info, FONT_SZ_BODY, Color("#A8DCA8") if is_eq else MesozoicUIStyle.COL_CREAM_TEXT, false)
		rh.add_child(info)

		var eq_btn := _make_compact_button("ACTIVE" if is_eq else "EQUIP", not is_eq, 4, 2, 1)
		eq_btn.disabled = in_battle_locked or is_eq
		var cap_mid := p_mid
		eq_btn.pressed.connect(func() -> void:
			# A sliver of the next button may be visible at the viewport edge.
			# Reveal the full move before accepting an equip action there.
			if not scroll.get_global_rect().encloses(row_p.get_global_rect()):
				scroll.ensure_control_visible(row_p)
				return
			swap_active_move(selected_manage_slot, cap_mid)
		)
		rh.add_child(eq_btn)


# ==============================================================================
# DATA & FORMAT HELPERS
# ==============================================================================

static func get_move_role_tag(mv: MoveVFXData) -> String:
	if mv == null:
		return "UTILITY"
	if mv.move_id in [
		"pyroclastic_drift", "deluge_fang", "voltaic_stampede", "amber_lantern",
		"gilded_meteor", "nectar_drain", "sap_scythe", "fossil_clamp", "canopy_gust",
	]:
		return "SIGNATURE"
	if mv.category == MoveVFXData.Category.STATUS or mv.grants_protect or mv.creates_substitute:
		return "UTILITY"
	if mv.priority > 0 or mv.cooldown <= 2.0:
		return "QUICK"
	if mv.power >= 95 or mv.cooldown >= 6.0:
		return "HEAVY"
	if mv.range_px >= 165.0 or mv.vfx_style in ["projectile", "beam"]:
		return "RANGED"
	return "HEAVY" if mv.power >= 80 else "QUICK"


static func get_move_tactical_tags(mv: MoveVFXData) -> PackedStringArray:
	var tags := PackedStringArray()
	if mv == null:
		return tags
	if mv.is_sound_based:
		tags.append("SOUND")
	if mv.max_hits > 1 or mv.is_multi_hit:
		tags.append("MULTI-HIT")
	if mv.triggers_pivot_switch or mv.triggers_baton_pass:
		tags.append("PIVOT")
	if mv.grants_protect:
		tags.append("SHIELD")
	if mv.creates_substitute:
		tags.append("DECOY")
	if mv.applies_taunt:
		tags.append("TAUNT")
	if mv.resets_all_stat_stages:
		tags.append("HAZE")
	if mv.priority > 0:
		tags.append("PRIO+%d" % mv.priority)
	if not mv.sets_hazard.is_empty():
		tags.append("HAZARD")
	return tags


func _format_move_tactical_summary(mv: MoveVFXData) -> String:
	if mv == null:
		return "Standard combat technique."
	var parts := PackedStringArray()
	var acc_pct := int(round(mv.accuracy * 100.0))
	parts.append("ACC %s" % ("SURE" if (mv.accuracy <= 0.0 or mv.cant_be_dodged) else "%d%%" % acc_pct))
	parts.append("RNG %dpx" % int(round(mv.range_px)))
	if mv.priority > 0:
		parts.append("Priority +%d strike" % mv.priority)
	if mv.is_contact:
		parts.append("Contact")
	elif mv.range_px >= 150.0:
		parts.append("Ranged")
	if not mv.status_effect.is_empty():
		parts.append("%d%% %s" % [int(round(mv.status_chance * 100.0)), mv.status_effect.replace("_", " ").capitalize()])
	elif mv.inflicts_status > 0:
		var inf_name := ArenaBattler.status_to_string(mv.inflicts_status).replace("_", " ").capitalize()
		if inf_name.is_empty():
			inf_name = "Status"
		parts.append("%d%% %s" % [int(round(mv.status_chance * 100.0)), inf_name])
	if not mv.self_stat_changes.is_empty():
		var st_k := str(mv.self_stat_changes.keys()[0]).to_upper()
		var st_v := int(mv.self_stat_changes[mv.self_stat_changes.keys()[0]])
		parts.append("Self %s %+d" % [st_k, st_v])
	if not mv.target_stat_changes.is_empty():
		var tk := str(mv.target_stat_changes.keys()[0]).to_upper()
		var tv := int(mv.target_stat_changes[mv.target_stat_changes.keys()[0]])
		parts.append("Foe %s %+d" % [tk, tv])
	if mv.crit_stage_bonus > 0:
		parts.append("High Crit")
	if mv.flinch_duration > 0.0:
		parts.append("Flinch")
	if mv.heal_percent > 0.0:
		parts.append("Heals %d%%" % int(round(mv.heal_percent * 100.0)))
	if mv.drain_percent > 0.0:
		parts.append("Drains HP")
	if mv.grants_protect:
		parts.append("Blocks incoming hit")
	if mv.is_sound_based:
		parts.append("Bypasses Substitute")
	return " · ".join(parts)


func _resolve_dex_number(sp_id: String) -> int:
	for entry in GameState.PALEODEX_CATALOG:
		if str(entry.get("id", "")).strip_edges().to_lower() == sp_id:
			return int(entry.get("dex_no", 0))
	var ported_id := PortedDexLoader.get_dex_id_for_species(sp_id)
	return ported_id if ported_id > 0 else 0


func _format_nature_inline(nature_id: String) -> String:
	var raw := GameState.get_nature_summary(nature_id)
	# Convert "Lax (+DEF / -SP.DEF)" -> "Lax · +DEF / -SP.DEF"
	var lp := raw.find(" (")
	if lp > 0 and raw.ends_with(")"):
		return "%s · %s" % [raw.left(lp), raw.substr(lp + 2, raw.length() - lp - 3)]
	return raw


func _format_zone_title(zone_raw: String) -> String:
	var clean := zone_raw.strip_edges().replace("_", " ")
	if clean.is_empty():
		return "Basalt Haven"
	var parts := clean.split(" ", false)
	for i in range(parts.size()):
		parts[i] = parts[i].capitalize()
	return " ".join(parts)


func _get_personality_trait(mon: Dictionary) -> String:
	var ivs: Dictionary = mon.get("ivs", {}) as Dictionary
	var best_stat := "hp"
	var best_val := -1
	for sk in ["hp", "atk", "def", "sp_atk", "sp_def", "spd"]:
		var v := int(ivs.get(sk, -1))
		if v > best_val:
			best_val = v
			best_stat = sk
	if best_val < 0:
		var nat_k := GameState.get_effective_nature(mon)
		var ndata: Dictionary = GameState.NATURES.get(nat_k, {}) as Dictionary
		best_stat = str(ndata.get("up", "atk"))
		if best_stat.is_empty():
			best_stat = "hp"
	var traits := {
		"hp":     "Loves to eat · Thrives on hearty campfire stew.",
		"atk":    "Proud of its power · Loves to thrash through brush.",
		"def":    "Sturdy body · Shrugs off falling volcanic pebbles.",
		"sp_atk": "Highly curious · Drawn to glowing amber veins.",
		"sp_def": "Strong willed · Calm even under caldera tremors.",
		"spd":    "Alert to sounds · Quick to dash ahead on trails.",
	}
	return str(traits.get(best_stat, "Keen instincts · Eager to explore the Kindle Isles."))


func _get_relic_display_name(relic_id: String) -> String:
	var k := relic_id.strip_edges().to_lower()
	if GameState.HELD_RELIC_CATALOG.has(k):
		return str((GameState.HELD_RELIC_CATALOG[k] as Dictionary).get("display_name", k.replace("_", " ").capitalize()))
	if RelicManager.RELICS.has(k):
		return str((RelicManager.RELICS[k] as Dictionary).get("name", k.replace("_", " ").capitalize()))
	return k.replace("_", " ").capitalize()


func _get_relic_description(relic_id: String) -> String:
	var k := relic_id.strip_edges().to_lower()
	if RelicManager.RELICS.has(k):
		return str((RelicManager.RELICS[k] as Dictionary).get("desc", "Equippable Paleo-Tech battle relic."))
	if GameState.HELD_RELIC_CATALOG.has(k):
		return str((GameState.HELD_RELIC_CATALOG[k] as Dictionary).get("desc", "Equippable Paleo-Tech battle relic."))
	return "Equippable Paleo-Tech battle relic."


func _get_relic_color(relic_id: String) -> Color:
	var k := relic_id.strip_edges().to_lower()
	if RelicManager.RELICS.has(k):
		return (RelicManager.RELICS[k] as Dictionary).get("color", MesozoicUIStyle.COL_AMBER_GOLD) as Color
	return MesozoicUIStyle.COL_AMBER_GOLD


# ==============================================================================
# SHARED CARVED-BASALT UI WIDGET BUILDERS (MATCHING PALEODEX EXACTLY)
# ==============================================================================

func _make_type_pill(type_str: String, compact: bool) -> PanelContainer:
	var t_col: Color = MoveDatabase.TYPE_COLORS.get(type_str, MoveDatabase.TYPE_COLORS.get(type_str.capitalize(), Color("#8C6239"))) as Color
	var pill := PanelContainer.new()
	pill.name = "TypePill_%s" % type_str.to_upper()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _make_beveled_pill_style(t_col.darkened(0.42), t_col.lightened(0.22), 1.0, 1.0, 3.0 if compact else 4.0))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 2 if compact else 3)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(hb)

	if not compact:
		var ico := TextureRect.new()
		ico.texture = DexArt.get_type_icon(type_str)
		ico.custom_minimum_size = Vector2(8.0, 8.0)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hb.add_child(ico)

	var lbl_wrap := MarginContainer.new()
	lbl_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl_wrap.add_theme_constant_override("margin_top", 1)
	lbl_wrap.add_theme_constant_override("margin_bottom", 0)
	hb.add_child(lbl_wrap)

	var lbl := Label.new()
	lbl.text = str(BattleHUD.COMPACT_TYPE_TAGS.get(type_str.to_lower(), type_str.left(3).to_upper())) if compact else type_str.to_upper()
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(lbl, FONT_SZ_BODY, Color("#FFF9EE"), true)
	lbl_wrap.add_child(lbl)
	return pill


func _make_era_pill(era_tag: String) -> PanelContainer:
	var clean := era_tag.strip_edges()
	var era_col: Color = MesozoicUIStyle.ERA_COLORS.get(clean, Color("#A86CE8") if clean == "Fusion" else MesozoicUIStyle.COL_AMBER_GOLD) as Color
	var pill := PanelContainer.new()
	pill.name = "SummaryEraPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := Color("#1A1714").lerp(era_col.darkened(0.68), 0.55)
	var bd := MesozoicUIStyle.COL_BRONZE_LIGHT.lerp(era_col, 0.35)
	pill.add_theme_stylebox_override("panel", _make_beveled_pill_style(bg, bd, 2.0, 1.0, 4.0))

	var lbl := Label.new()
	lbl.text = clean.to_upper()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_label(lbl, FONT_SZ_BODY, era_col.lightened(0.36), true)
	pill.add_child(lbl)
	return pill


func _make_keycap_hint(txt: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", _make_beveled_pill_style(Color("#13141A"), Color("#563F26"), 2.0, 1.0, 3.0))
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(l, FONT_SZ_BODY, Color("#BFA270"), true)
	p.add_child(l)
	return p


func _make_beveled_pill_style(bg: Color, border: Color, pad_top: float = 2.0, pad_bottom: float = 1.0, pad_h: float = 4.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_top
	sb.content_margin_bottom = pad_bottom
	return sb


func _make_subcard_style(bg: Color, border: Color, pad_h: int = 5, pad_v: int = 3) -> StyleBoxFlat:
	return MesozoicUIStyle.make_flat_style(bg, border, 1, 2, pad_h, pad_v)


func _make_compact_btn_style(bg: Color, border: Color, pad_h: int, pad_top: int, pad_bottom: int) -> StyleBoxFlat:
	var sb := MesozoicUIStyle.make_flat_style(bg, border, 1, 2, pad_h, pad_top)
	sb.content_margin_top = float(pad_top)
	sb.content_margin_bottom = float(pad_bottom)
	return sb


func _make_compact_button(txt: String, active: bool, pad_h: int = 4, pad_top: int = 2, pad_bottom: int = 1) -> Button:
	var b := Button.new()
	b.text = txt
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_compact_button(b, active, pad_h, pad_top, pad_bottom)
	return b


func _style_compact_button(btn: Button, active: bool, pad_h: int = 4, pad_top: int = 2, pad_bottom: int = 1) -> void:
	if not is_instance_valid(btn):
		return
	var f: Font = _title_font if (active and _title_font != null) else _font
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", FONT_SZ_BODY)
	var norm_bg := Color("#2D2114") if active else Color("#1D1E26")
	var norm_bd := MesozoicUIStyle.COL_AMBER_GOLD if active else MesozoicUIStyle.COL_BRONZE_BORDER
	var hov_bg := Color("#3B2B18") if active else MesozoicUIStyle.COL_BASALT_HOVER
	var hov_bd := MesozoicUIStyle.COL_AMBER_BRIGHT if active else MesozoicUIStyle.COL_AMBER_GOLD
	btn.add_theme_stylebox_override("normal", _make_compact_btn_style(norm_bg, norm_bd, pad_h, pad_top, pad_bottom))
	btn.add_theme_stylebox_override("hover", _make_compact_btn_style(hov_bg, hov_bd, pad_h, pad_top, pad_bottom))
	btn.add_theme_stylebox_override("focus", _make_compact_btn_style(hov_bg, MesozoicUIStyle.COL_AMBER_BRIGHT, pad_h, pad_top, pad_bottom))
	btn.add_theme_stylebox_override("pressed", _make_compact_btn_style(Color("#443018"), MesozoicUIStyle.COL_AMBER_BRIGHT, pad_h, pad_top, pad_bottom))
	btn.add_theme_stylebox_override("disabled", _make_compact_btn_style(Color("#14151A"), Color("#3A3127"), pad_h, pad_top, pad_bottom))
	btn.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT if active else MesozoicUIStyle.COL_CREAM_TEXT)
	btn.add_theme_color_override("font_hover_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	btn.add_theme_color_override("font_focus_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	btn.add_theme_color_override("font_disabled_color", Color("#6B6458"))


func _style_alt_arrow_button(btn: Button) -> void:
	if not is_instance_valid(btn):
		return
	var f: Font = _title_font if _title_font != null else _font
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", FONT_SZ_BODY)
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.add_theme_stylebox_override("normal", _make_compact_btn_style(Color("#1A1B23"), MesozoicUIStyle.COL_AMBER_GOLD, 4, 1, 1))
	btn.add_theme_stylebox_override("hover", _make_compact_btn_style(Color("#2D2114"), MesozoicUIStyle.COL_AMBER_BRIGHT, 4, 1, 1))
	btn.add_theme_stylebox_override("focus", _make_compact_btn_style(Color("#2D2114"), MesozoicUIStyle.COL_AMBER_BRIGHT, 4, 1, 1))
	btn.add_theme_stylebox_override("pressed", _make_compact_btn_style(Color("#443018"), MesozoicUIStyle.COL_AMBER_BRIGHT, 4, 1, 1))
	btn.add_theme_stylebox_override("disabled", _make_compact_btn_style(Color("#14151A"), Color("#3A3127"), 4, 1, 1))
	btn.add_theme_color_override("font_color", MesozoicUIStyle.COL_AMBER_BRIGHT)
	btn.add_theme_color_override("font_hover_color", Color("#FFF8D4"))
	btn.add_theme_color_override("font_focus_color", Color("#FFF8D4"))
	btn.add_theme_color_override("font_disabled_color", Color("#6B6458"))


func _make_danger_button(txt: String, pad_h: int = 5, pad_top: int = 2, pad_bottom: int = 1) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _title_font != null:
		btn.add_theme_font_override("font", _title_font)
	btn.add_theme_font_size_override("font_size", FONT_SZ_BODY)
	btn.add_theme_stylebox_override("normal", _make_compact_btn_style(Color("#32191C"), Color("#C94A3E"), pad_h, pad_top, pad_bottom))
	btn.add_theme_stylebox_override("hover", _make_compact_btn_style(Color("#462024"), Color("#F26C60"), pad_h, pad_top, pad_bottom))
	btn.add_theme_stylebox_override("focus", _make_compact_btn_style(Color("#462024"), MesozoicUIStyle.COL_AMBER_BRIGHT, pad_h, pad_top, pad_bottom))
	btn.add_theme_stylebox_override("pressed", _make_compact_btn_style(Color("#542428"), Color("#FF887A"), pad_h, pad_top, pad_bottom))
	btn.add_theme_color_override("font_color", Color("#F8E6E0"))
	btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	return btn


func _style_label(lbl: Label, sz: int, color: Color, bold: bool = false) -> void:
	var f: Font = _title_font if (bold and _title_font != null) else _font
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", color)


# ==============================================================================
# CRISP PIXEL-ART MICRO-ICONS (HEART, HELD RELIC SOCKET, 5 APEX MARKS)
# ==============================================================================

static func _tex_from_rows(rows: PackedStringArray, pal: Dictionary) -> ImageTexture:
	var h := rows.size()
	var w := rows[0].length() if h > 0 else 1
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		var r := rows[y]
		for x in range(mini(w, r.length())):
			var ch := r.substr(x, 1)
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	return ImageTexture.create_from_image(img)


static func _get_heart_icon(golden: bool) -> ImageTexture:
	var key := "heart_gold" if golden else "heart_pink"
	if _micro_icon_cache.has(key):
		return _micro_icon_cache[key] as ImageTexture
	var rows := PackedStringArray([
		".11.11.",
		"1231221",
		"13W2221",
		"1222221",
		".12221.",
		"..121..",
		"...1...",
	])
	var pal := {
		"1": Color("#8A5014") if golden else Color("#7A2044"),
		"2": Color("#F4B234") if golden else Color("#EE5A8C"),
		"3": Color("#FFE07A") if golden else Color("#FFA2C4"),
		"W": Color("#FFFCE0") if golden else Color("#FFE8F2"),
	}
	var tex := _tex_from_rows(rows, pal)
	_micro_icon_cache[key] = tex
	return tex


static func _get_relic_icon(equipped: bool, tint: Color) -> ImageTexture:
	var key := "relic_%s_%s" % [str(equipped), tint.to_html(false)]
	if _micro_icon_cache.has(key):
		return _micro_icon_cache[key] as ImageTexture
	if not equipped:
		var empty_rows := PackedStringArray([
			"..11111..",
			".1.....1.",
			"1.......1",
			"1..222..1",
			"1..2.2..1",
			"1..222..1",
			"1.......1",
			".1.....1.",
			"..11111..",
		])
		var etex := _tex_from_rows(empty_rows, { "1": Color("#554B3E"), "2": Color("#3A342C") })
		_micro_icon_cache[key] = etex
		return etex
	var rows := PackedStringArray([
		"...111...",
		"..12321..",
		".123W321.",
		"123WWW321",
		"123W33221",
		".1222221.",
		"..12221..",
		"...121...",
		"....1....",
	])
	var pal := {
		"1": tint.darkened(0.60),
		"2": tint.darkened(0.15),
		"3": tint.lightened(0.25),
		"W": Color("#FFFDF0"),
	}
	var tex := _tex_from_rows(rows, pal)
	_micro_icon_cache[key] = tex
	return tex


static func _get_mark_icon(mark_id: String, earned: bool) -> ImageTexture:
	var key := "mark_%s_%s" % [mark_id, str(earned)]
	if _micro_icon_cache.has(key):
		return _micro_icon_cache[key] as ImageTexture
	var rows: PackedStringArray
	var pal: Dictionary
	match mark_id:
		"loyalty":
			rows = PackedStringArray([
				".11...11.",
				"1231.1221",
				"13W212221",
				"122222221",
				".122W221.",
				"..12221..",
				"...121...",
				"....1....",
				".........",
			])
			pal = { "1": Color("#8A4E10"), "2": Color("#F4B234"), "3": Color("#FFE07A"), "W": Color("#FFFFFF") } if earned else { "1": Color("#383430"), "2": Color("#222024"), "3": Color("#2A272A"), "W": Color("#343032") }
		"trial":
			rows = PackedStringArray([
				".1111111.",
				"123333321",
				"123W3W321",
				"1233W3321",
				"122333221",
				".1223221.",
				"..12221..",
				"...121...",
				"....1....",
			])
			pal = { "1": Color("#5A3412"), "2": Color("#C47B2B"), "3": Color("#F4C464"), "W": Color("#FFF8D4") } if earned else { "1": Color("#383430"), "2": Color("#222024"), "3": Color("#2B282C"), "W": Color("#343032") }
		"fusion":
			rows = PackedStringArray([
				".12...31.",
				"..12.31..",
				"...1W1...",
				"..13.21..",
				".13...21.",
				"..13.21..",
				"...1W1...",
				"..12.31..",
				".12...31.",
			])
			pal = { "1": Color("#1A384A"), "2": Color("#46D0F4"), "3": Color("#F4A236"), "W": Color("#FFFFFF") } if earned else { "1": Color("#353238"), "2": Color("#242228"), "3": Color("#242228"), "W": Color("#322E34") }
		"primal":
			rows = PackedStringArray([
				"....1....",
				"...121...",
				"..12321..",
				"1123W3211",
				".12WWW21.",
				"..12321..",
				".121.121.",
				"11.....11",
				".........",
			])
			pal = { "1": Color("#8A2410"), "2": Color("#F05E22"), "3": Color("#FFB83A"), "W": Color("#FFF8C8") } if earned else { "1": Color("#383430"), "2": Color("#222024"), "3": Color("#2A272A"), "W": Color("#343032") }
		_:
			# Apex / Hall of Epochs crown
			rows = PackedStringArray([
				".........",
				"1...1...1",
				"12.1W1.21",
				"121232121",
				"1233W3321",
				"122333221",
				"112222211",
				".1111111.",
				".........",
			])
			pal = { "1": Color("#6E4410"), "2": Color("#DFA02E"), "3": Color("#FFE074"), "W": Color("#FFFFFF") } if earned else { "1": Color("#383430"), "2": Color("#222024"), "3": Color("#2A272A"), "W": Color("#343032") }
	var tex := _tex_from_rows(rows, pal)
	_micro_icon_cache[key] = tex
	return tex


# ==============================================================================
# CUSTOM PROCEDURAL CONTROLS (DIORAMA STAGE, METER BARS, HEX RADAR)
# ==============================================================================

class _SummarySpriteStage extends Control:
	## Elemental-tinted HD-2D diorama backdrop + sculpted carved-stone pedestal + drifting pixel motes.
	var primary_type: String = "fire"
	var era_tag: String = "Triassic"
	var highlighted: bool = false
	var _t: float = 0.0

	func set_theme_context(p_type: String, p_era: String, p_high: bool) -> void:
		primary_type = p_type.strip_edges().to_lower()
		era_tag = p_era.strip_edges()
		highlighted = p_high
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _get_palette() -> Dictionary:
		match primary_type:
			"fire":
				return { "s0": Color("#140B0C"), "s1": Color("#2A1310"), "s2": Color("#4A1E12"), "ridge": Color("#1C0F0E"), "hor": Color("#E0581E"), "glow": Color("#F48A28"), "mote": Color("#FFD876"), "kind": "volcano" }
			"water":
				return { "s0": Color("#0A1524"), "s1": Color("#112842"), "s2": Color("#1A4264"), "ridge": Color("#0D1D30"), "hor": Color("#38A0C8"), "glow": Color("#4CC4EC"), "mote": Color("#B8F2FF"), "kind": "reef" }
			"ice":
				return { "s0": Color("#0E1826"), "s1": Color("#1A304A"), "s2": Color("#284D70"), "ridge": Color("#132438"), "hor": Color("#7AD4F4"), "glow": Color("#9EE8FF"), "mote": Color("#FFFFFF"), "kind": "reef" }
			"grass", "bug":
				return { "s0": Color("#0B1710"), "s1": Color("#142C1C"), "s2": Color("#224628"), "ridge": Color("#0E2013"), "hor": Color("#64B84A"), "glow": Color("#86DE64"), "mote": Color("#E4FF9E"), "kind": "canopy" }
			"electric", "flying":
				return { "s0": Color("#101424"), "s1": Color("#1B2440"), "s2": Color("#2A3A60"), "ridge": Color("#13182A"), "hor": Color("#E8B42E"), "glow": Color("#78C4F8"), "mote": Color("#FFF294"), "kind": "spire" }
			"rock", "ground", "steel":
				return { "s0": Color("#15110E"), "s1": Color("#281F17"), "s2": Color("#3F2E1E"), "ridge": Color("#1D1611"), "hor": Color("#C88A3C"), "glow": Color("#E8A440"), "mote": Color("#FFE296"), "kind": "volcano" }
			"dragon", "dark", "ghost", "poison":
				return { "s0": Color("#140D1C"), "s1": Color("#261638"), "s2": Color("#3C1E50"), "ridge": Color("#180F24"), "hor": Color("#B056E0"), "glow": Color("#D478FF"), "mote": Color("#F6D4FF"), "kind": "spire" }
			_:
				return { "s0": Color("#14120F"), "s1": Color("#241E16"), "s2": Color("#382B1D"), "ridge": Color("#1A1510"), "hor": Color("#C89042"), "glow": Color("#F0B04C"), "mote": Color("#FFE6A0"), "kind": "volcano" }

	func _draw() -> void:
		var w := floorf(size.x)
		var h := floorf(size.y)
		if w < 24.0 or h < 24.0:
			return
		var cx := floorf(w * 0.5)
		var p := _get_palette()
		var s0: Color = p["s0"] as Color
		var s1: Color = p["s1"] as Color
		var s2: Color = p["s2"] as Color
		var ridge: Color = p["ridge"] as Color
		var hor: Color = p["hor"] as Color
		var glow: Color = p["glow"] as Color
		var mote: Color = p["mote"] as Color
		var kind: String = str(p["kind"])

		# 1. Stepped atmospheric backdrop
		draw_rect(Rect2(0.0, 0.0, w, h), s0)
		draw_rect(Rect2(0.0, floorf(h * 0.28), w, floorf(h * 0.34)), s1)
		draw_rect(Rect2(0.0, floorf(h * 0.56), w, h - floorf(h * 0.56)), s2)

		# 2. Biome silhouette ridges
		if kind == "volcano":
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, h - 14.0), Vector2(0.0, h * 0.60),
				Vector2(w * 0.16, h * 0.44), Vector2(w * 0.30, h * 0.55),
				Vector2(cx - 4.0, h * 0.40), Vector2(cx + 12.0, h * 0.52),
				Vector2(w * 0.84, h * 0.42), Vector2(w, h * 0.56), Vector2(w, h - 14.0),
			]), ridge)
			draw_line(Vector2(3.0, h - 18.0), Vector2(26.0, h - 20.0), Color(hor.r, hor.g, hor.b, 0.55), 1.0)
			draw_line(Vector2(w - 28.0, h - 19.0), Vector2(w - 3.0, h - 17.0), Color(hor.r, hor.g, hor.b, 0.55), 1.0)
		elif kind == "reef":
			draw_colored_polygon(PackedVector2Array([
				Vector2(10.0, 0.0), Vector2(26.0, 0.0), Vector2(40.0, h - 14.0), Vector2(24.0, h - 14.0),
			]), Color(glow.r, glow.g, glow.b, 0.08))
			draw_colored_polygon(PackedVector2Array([
				Vector2(w - 32.0, 0.0), Vector2(w - 18.0, 0.0), Vector2(w - 6.0, h - 14.0), Vector2(w - 20.0, h - 14.0),
			]), Color(glow.r, glow.g, glow.b, 0.07))
		elif kind == "canopy":
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - 12.0, 0.0), Vector2(cx + 12.0, 0.0), Vector2(cx + 28.0, h - 14.0), Vector2(cx - 28.0, h - 14.0),
			]), Color(glow.r, glow.g, glow.b, 0.09))
		else:
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, h - 14.0), Vector2(14.0, h * 0.44), Vector2(30.0, h * 0.60),
				Vector2(w - 28.0, h * 0.58), Vector2(w - 12.0, h * 0.40), Vector2(w, h - 14.0),
			]), ridge)

		# 3. Concentric radial habitat glow behind creature
		var pulse := 0.03 * sin(_t * 2.2)
		var gcy := floorf(h * 0.48)
		draw_circle(Vector2(cx, gcy), minf(w, h) * 0.44, Color(glow.r, glow.g, glow.b, 0.14 + pulse))
		draw_circle(Vector2(cx, gcy), minf(w, h) * 0.27, Color(glow.r, glow.g, glow.b, 0.22 + pulse))

		# 4. Gently drifting ambient pixel motes (embers / bubbles / spores)
		var mote_xs := [10.0, w - 12.0, 22.0, w - 22.0, 14.0, w - 16.0]
		for i in range(mote_xs.size()):
			var base_y := fmod(float(i) * 14.0 + (h - 22.0) - _t * (4.0 + float(i % 3) * 1.6), maxf(16.0, h - 22.0))
			if base_y < 0.0:
				base_y += maxf(16.0, h - 22.0)
			var mx := floorf(mote_xs[i] + sin(_t * 1.4 + float(i) * 1.3) * 2.0)
			var my := floorf(base_y + 4.0)
			draw_rect(Rect2(mx, my, 1.0, 1.0), Color(mote.r, mote.g, mote.b, 0.82))
			draw_rect(Rect2(mx, my + 1.0, 1.0, 1.0), Color(glow.r, glow.g, glow.b, 0.34))

		# 5. Cavern Floor + Sculpted Carved-Stone & Hammered-Bronze Pedestal
		var floor_y := h - 15.0
		draw_rect(Rect2(0.0, floor_y, w, h - floor_y), Color("#111015"))
		draw_line(Vector2(0.0, floor_y), Vector2(w, floor_y), Color(hor.r, hor.g, hor.b, 0.30), 1.0)

		var py := h - 14.0
		var pw := minf(68.0, w - 20.0)
		var hp_w := floorf(pw * 0.5)
		# Cast shadow
		draw_rect(Rect2(cx - hp_w - 3.0, py + 9.0, pw + 6.0, 2.0), Color(0.0, 0.0, 0.0, 0.65))
		# Stepped Basalt Base Plinth
		draw_rect(Rect2(cx - hp_w, py + 4.0, pw, 5.0), Color("#25201D"))
		draw_rect(Rect2(cx - hp_w, py + 4.0, pw, 1.0), Color("#4A3D32"))
		draw_rect(Rect2(cx + hp_w * 0.42, py + 5.0, hp_w * 0.58, 4.0), Color("#181514"))
		draw_rect(Rect2(cx - hp_w, py + 8.0, pw, 1.0), Color("#121012"))
		for gx in [-20.0, -10.0, 10.0, 20.0]:
			if absf(gx) < hp_w - 3.0:
				draw_line(Vector2(cx + gx, py + 4.0), Vector2(cx + gx, py + 9.0), Color("#151211"), 1.0)
		# Center hammered-bronze stud
		draw_rect(Rect2(cx - 3.0, py + 5.0, 6.0, 2.0), Color("#C98632"))
		draw_rect(Rect2(cx - 2.0, py + 5.0, 4.0, 1.0), Color("#FFE48E"))

		# Top Hammered-Bronze Platform
		var tw := pw - 8.0
		var htw := floorf(tw * 0.5)
		var rim_hi := Color("#FFE28A") if highlighted else Color("#D69E4E")
		draw_rect(Rect2(cx - htw, py, tw, 4.0), Color("#6E4E2E"))
		draw_rect(Rect2(cx - htw + 1.0, py, tw - 2.0, 1.0), rim_hi)
		draw_rect(Rect2(cx - htw + 2.0, py + 1.0, tw - 4.0, 2.0), Color("#2C241E"))
		# Grounded contact shadow beneath creature's feet
		draw_rect(Rect2(cx - htw + 8.0, py + 1.0, tw - 16.0, 2.0), Color(0.0, 0.0, 0.0, 0.52))

		# Subtle inset top/left shadow bevel
		draw_rect(Rect2(0.0, 0.0, w, 1.0), Color(0.0, 0.0, 0.0, 0.55))
		draw_rect(Rect2(0.0, 0.0, 1.0, h), Color(0.0, 0.0, 0.0, 0.45))


class _SummaryMeterBar extends Control:
	## Crisp nearest-neighbor segmented or smooth meter bar with 1px top highlight sheen.
	var ratio: float = 1.0
	var fill_color: Color = Color("#4CE07A")
	var segmented: bool = true
	var segments: int = 12

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 4.0 or h < 2.0:
			return
		var clamped := clampf(ratio, 0.0, 1.0)
		if segmented:
			var gap := 1.0
			var seg_w := (w - gap * float(segments - 1)) / float(segments)
			var filled_f := clamped * float(segments)
			var full_segs := int(floor(filled_f))
			var partial := filled_f - float(full_segs)
			for i in range(segments):
				var x := float(i) * (seg_w + gap)
				draw_rect(Rect2(x, 0.0, seg_w, h), Color("#1A1B22"), true)
				draw_rect(Rect2(x, 0.0, seg_w, h), Color("#3D3126"), false, 0.6)
				if i < full_segs:
					draw_rect(Rect2(x + 0.5, 0.5, maxf(1.0, seg_w - 1.0), h - 1.0), fill_color, true)
					draw_line(Vector2(x + 0.5, 1.0), Vector2(x + seg_w - 0.5, 1.0), fill_color.lightened(0.32), 1.0)
				elif i == full_segs and partial > 0.12:
					var pw := maxf(1.0, (seg_w - 1.0) * partial)
					draw_rect(Rect2(x + 0.5, 0.5, pw, h - 1.0), fill_color, true)
		else:
			draw_rect(Rect2(0.0, 0.0, w, h), Color("#1A1B22"), true)
			draw_rect(Rect2(0.0, 0.0, w, h), Color("#463829"), false, 1.0)
			var fw := floorf((w - 2.0) * clamped)
			if fw > 0.0:
				draw_rect(Rect2(1.0, 1.0, fw, h - 2.0), fill_color, true)
				draw_rect(Rect2(1.0, 1.0, fw, 1.0), fill_color.lightened(0.32), true)


class _HexStatRadar extends Control:
	const ORDER: Array[String] = ["hp", "atk", "def", "spd", "sp_def", "sp_atk"]
	const LABELS: Array[String] = ["HP", "ATK", "DEF", "SPE", "SPD", "SPA"]

	var _stats: Dictionary = {}
	var _evs: Dictionary = {}
	var label_font: Font = null

	func set_stats(stats: Dictionary, evs: Dictionary) -> void:
		_stats = stats.duplicate(true)
		_evs = evs.duplicate(true)
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var max_r: float = minf(size.x, size.y) * 0.34
		var font: Font = label_font if label_font != null else ThemeDB.fallback_font

		# Outer & mid carved-bronze hexagonal rings
		for ring in [1.0, 0.66, 0.33]:
			var pts := PackedVector2Array()
			for i in range(6):
				var ang := -PI * 0.5 + float(i) * (TAU / 6.0)
				pts.append(c + Vector2(cos(ang), sin(ang)) * (max_r * float(ring)))
			pts.append(pts[0])
			draw_polyline(pts, Color(Color("#6E4F2F"), 0.72), 1.0)

		var max_stat: float = 40.0
		for k in ORDER:
			max_stat = maxf(max_stat, float(_stats.get(k, 20)))

		var stat_poly := PackedVector2Array()
		var ev_poly := PackedVector2Array()
		for i in range(6):
			var ang := -PI * 0.5 + float(i) * (TAU / 6.0)
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(c, c + dir * max_r, Color(Color("#563E26"), 0.58), 1.0)

			var k := ORDER[i]
			var norm_s: float = clampf(float(_stats.get(k, 20)) / max_stat, 0.16, 1.0)
			stat_poly.append(c + dir * (max_r * norm_s))

			var norm_ev: float = clampf(float(_evs.get(k, 0)) / 252.0, 0.08, 1.0)
			ev_poly.append(c + dir * (max_r * norm_ev))

			var l_pos := c + dir * (max_r + 12.0) - Vector2(11.0, -3.0)
			var ev_maxed: bool = int(_evs.get(k, 0)) >= 252
			draw_string(font, l_pos, LABELS[i], HORIZONTAL_ALIGNMENT_CENTER, 22, 6, Color("#FFE28A") if ev_maxed else Color("#D8CAAE"))

		if stat_poly.size() == 6:
			draw_colored_polygon(stat_poly, Color(Color("#F4A236"), 0.32))
			var stat_outline := stat_poly.duplicate()
			stat_outline.append(stat_poly[0])
			draw_polyline(stat_outline, Color(Color("#FFB84D"), 0.95), 1.5)

		if ev_poly.size() == 6:
			draw_colored_polygon(ev_poly, Color(Color("#38C8E8"), 0.24))
			var ev_outline := ev_poly.duplicate()
			ev_outline.append(ev_poly[0])
			draw_polyline(ev_outline, Color(Color("#56D8F8"), 0.85), 1.0)
