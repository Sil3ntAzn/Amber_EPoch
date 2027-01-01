class_name HallOfEpochsPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Hall of Epochs Champion Ceremony UI.
## 1. Sequentially reveals each member of the player's winning squad inside
##    rotating procedural holographic rings (sprite, nickname, level, shiny star,
##    and Primal/Tech Held Relic) with triumphant chimes.
## 2. Displays the crisp Post-Game Unlocks summary card:
##    - TITLE EARNED: EPOCH CHAMPION
##    - LEVEL CAP RAISED TO LV. 100
##    - EASTERN BRIDGE OPEN: THE PRIMORDIAL SHELF
##    - DEFEATED LEGENDARY FOSSILS RESPAWNED
##    - GRAND WARDEN ERNEST UNLOCKED IN BATTLEDOJO
## 3. Pressing ui_accept saves and returns the player to Basalt Haven.

signal squad_member_revealed(index: int, creature: Dictionary)
signal unlocks_banner_shown
signal ceremony_completed(target_scene: String)

const UNLOCK_LINES: Array[String] = [
	"TITLE EARNED: EPOCH CHAMPION",
	"LEVEL CAP RAISED TO LV. 100",
	"EASTERN BRIDGE OPEN: THE PRIMORDIAL SHELF",
	"DEFEATED LEGENDARY FOSSILS RESPAWNED",
	"GRAND WARDEN ERNEST UNLOCKED IN BATTLEDOJO",
]

@export_file("*.tscn") var return_scene_path: String = "res://scenes/overworld/basalt_haven.tscn"
@export var return_spawn_id: String = "BasaltHavenSpawn"
@export var perform_scene_change: bool = true
@export var auto_save_on_exit: bool = true
@export var reveal_interval: float = 0.34
@export var pixel_font: Font

var _record: Dictionary = {}
var _squad_snapshot: Array[Dictionary] = []
var _cards_row: GridContainer = null
var _squad_cards: Array[_HoloSquadCard] = []
var _unlocks_panel: PanelContainer = null
var _continue_btn: Button = null
var _ready_to_continue: bool = false
var _is_exiting: bool = false
var _revealed_count: int = 0


func _init(hall_record: Dictionary = {}, font: Font = null) -> void:
	_record = hall_record.duplicate(true)
	pixel_font = font
	layer = 94
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_prepare_squad_snapshot()
	_build_ui()
	call_deferred("_run_reveal_sequence")


func _prepare_squad_snapshot() -> void:
	_squad_snapshot.clear()
	var raw_snap: Variant = _record.get("party_snapshot", [])
	if raw_snap is Array and not (raw_snap as Array).is_empty():
		for entry in (raw_snap as Array):
			if entry is Dictionary:
				_squad_snapshot.append((entry as Dictionary).duplicate(true))
	else:
		for mon in GameState.party:
			_squad_snapshot.append(mon.duplicate(true))


func get_revealed_count() -> int:
	return _revealed_count


func is_ready_to_continue() -> bool:
	return _ready_to_continue


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HallOfEpochsBasaltRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(root)
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.92)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 6, true))
	margin.add_child(frame)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	frame.add_child(vbox)

	# Title Header
	var title := Label.new()
	var ext_tag := "  [EXTINCTION]" if bool(_record.get("is_extinction_mode", GameState.is_extinction_mode)) else ""
	title.text = "★  HALL OF EPOCHS — EPOCH CHAMPION %s%s  ★" % [GameState.trainer_name.to_upper(), ext_tag]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, 8, Color(1.0, 0.90, 0.36))
	vbox.add_child(title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.5)
	divider.color = MesozoicUIStyle.COL_BRONZE_BORDER
	vbox.add_child(divider)

	# Winning Squad Showcase Grid (up to 6 creatures inside rotating holographic rings)
	_cards_row = GridContainer.new()
	_cards_row.columns = 3
	_cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_row.add_theme_constant_override("h_separation", 5)
	_cards_row.add_theme_constant_override("v_separation", 4)
	vbox.add_child(_cards_row)

	_squad_cards.clear()
	for i in range(mini(6, _squad_snapshot.size())):
		var card := _HoloSquadCard.new()
		card.setup(_squad_snapshot[i], pixel_font)
		card.visible = false
		card.modulate.a = 0.0
		_cards_row.add_child(card)
		_squad_cards.append(card)

	# Post-Game Unlocks Summary Card
	_unlocks_panel = PanelContainer.new()
	_unlocks_panel.visible = false
	_unlocks_panel.modulate.a = 0.0
	_unlocks_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(5, 4, MesozoicUIStyle.COL_AMBER_GOLD))
	vbox.add_child(_unlocks_panel)

	var u_vbox := VBoxContainer.new()
	u_vbox.add_theme_constant_override("separation", 1)
	_unlocks_panel.add_child(u_vbox)

	var u_hdr := Label.new()
	u_hdr.text = "POST-GAME UNLOCKS REGISTERED:"
	u_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(u_hdr, 7, Color("#F4A236"))
	u_vbox.add_child(u_hdr)

	for line_txt in UNLOCK_LINES:
		var lbl := Label.new()
		lbl.text = "▸  " + line_txt
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_style_label(lbl, 6, Color(0.95, 0.97, 1.0))
		u_vbox.add_child(lbl)

	# Continue Button
	_continue_btn = Button.new()
	_continue_btn.text = "PRESS ENTER — RETURN TO BASALT HAVEN"
	_continue_btn.visible = false
	MesozoicUIStyle.style_bronze_button(_continue_btn, pixel_font, 7, true)
	_continue_btn.pressed.connect(confirm_return_to_basalt_haven)
	vbox.add_child(_continue_btn)


func _run_reveal_sequence() -> void:
	_revealed_count = 0
	for i in range(_squad_cards.size()):
		if not is_inside_tree():
			return
		var card: _HoloSquadCard = _squad_cards[i]
		card.visible = true
		card.modulate.a = 0.0
		BattleSFX.play_cue("level_up", self)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(card, "modulate:a", 1.0, maxf(0.06, reveal_interval * 0.55))
		_revealed_count += 1
		squad_member_revealed.emit(i, _squad_snapshot[i])
		if get_tree() != null:
			await get_tree().create_timer(maxf(0.05, reveal_interval), true).timeout

	if not is_inside_tree():
		return

	# Reveal Post-Game Unlocks Banner with grand chime
	BattleSFX.play_cue("evolve", self)
	_unlocks_panel.visible = true
	_unlocks_panel.modulate.a = 0.0
	var u_tw := create_tween()
	u_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	u_tw.tween_property(_unlocks_panel, "modulate:a", 1.0, 0.24)
	await u_tw.finished

	_continue_btn.visible = true
	_continue_btn.grab_focus()
	_ready_to_continue = true
	unlocks_banner_shown.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _is_exiting:
		return
	var accept_or_cancel := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")
	if not accept_or_cancel and event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		accept_or_cancel = jb.pressed and jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]
	if accept_or_cancel:
		get_viewport().set_input_as_handled()
		if _ready_to_continue:
			confirm_return_to_basalt_haven()
		elif event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_B):
			# Allow impatient/postgame controller player to dismiss cleanly
			confirm_return_to_basalt_haven()


func open_credits_roll() -> CreditsRollPopup:
	var credits := CreditsRollPopup.new()
	credits.pixel_font = pixel_font
	if get_tree() != null and get_tree().root != null:
		get_tree().root.add_child(credits)
	elif get_parent() != null:
		get_parent().add_child(credits)
	return credits


func confirm_return_to_basalt_haven() -> void:
	if _is_exiting:
		return
	_is_exiting = true
	BattleSFX.play_cue("confirm", self)

	GameState.mark_zone_visited("basalt_haven", true, false)
	GameState.pending_warp_spawn_id = return_spawn_id
	if auto_save_on_exit and (not perform_scene_change or return_scene_path.is_empty()):
		GameState.save_game()

	ceremony_completed.emit(return_scene_path)
	if perform_scene_change and not return_scene_path.is_empty():
		queue_free()
		GameState.return_champion_home(return_scene_path, return_spawn_id, auto_save_on_exit)
	else:
		queue_free()


func _make_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


# ==============================================================================
# Rotating Holographic Ring Squad Card (Procedural _draw() + BW2 Sprite)
# ==============================================================================

class _HoloSquadCard extends PanelContainer:
	var _mon: Dictionary = {}
	var _font: Font = null
	var _ring_view: _HoloRingViewport = null

	func setup(creature: Dictionary, font: Font = null) -> void:
		_mon = creature.duplicate(true)
		_font = font
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _ready() -> void:
		var is_egg := bool(_mon.get("is_egg", false))
		var is_shiny := (not is_egg) and bool(_mon.get("is_shiny", false))
		var border_col := Color("#FFD268") if is_shiny else Color("#8C6239")
		add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 3, border_col))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 4)
		add_child(hbox)

		_ring_view = _HoloRingViewport.new()
		_ring_view.custom_minimum_size = Vector2(28.0, 28.0)
		_ring_view.species_id = str(_mon.get("species_id", "kindlony"))
		_ring_view.creature_data = _mon
		_ring_view.ring_color = border_col
		hbox.add_child(_ring_view)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		hbox.add_child(info)

		var name_lbl := Label.new()
		var disp := "FOSSIL EGG" if is_egg else str(_mon.get("display_name", str(_mon.get("species_id", "???")).capitalize())).to_upper()
		name_lbl.text = ("%s★" if is_shiny else "%s") % disp
		name_lbl.clip_text = true
		if _font != null:
			name_lbl.add_theme_font_override("font", _font)
		name_lbl.add_theme_font_size_override("font_size", 7)
		name_lbl.add_theme_color_override("font_color", Color("#E8C478") if is_egg else (Color(1.0, 0.92, 0.44) if is_shiny else Color(0.96, 0.98, 1.0)))
		info.add_child(name_lbl)

		var lv_lbl := Label.new()
		var relic := "" if is_egg else str(_mon.get("held_item", "")).strip_edges().to_lower()
		# The card has room for three rows beside the ring, but level plus
		# a long held item on one line overflows at the native 384px width.
		lv_lbl.text = "INCUBATING..." if is_egg else ("LV.%d" % int(_mon.get("level", 1)))
		lv_lbl.clip_text = true
		if _font != null:
			lv_lbl.add_theme_font_override("font", _font)
		lv_lbl.add_theme_font_size_override("font_size", 6)
		lv_lbl.add_theme_color_override("font_color", Color("#B8A882") if is_egg else Color("#E8D6B4"))
		info.add_child(lv_lbl)
		if not relic.is_empty():
			var held := Label.new()
			held.name = "HeldRelic"
			held.text = relic.replace("_", " ").to_upper()
			held.clip_text = true
			held.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			if _font != null:
				held.add_theme_font_override("font", _font)
			held.add_theme_font_size_override("font_size", 6)
			held.add_theme_color_override("font_color", Color("#B4DFE5"))
			info.add_child(held)


class _HoloRingViewport extends Control:
	var species_id: String = "kindlony"
	var creature_data: Dictionary = {}
	var ring_color: Color = Color("#C89B4B")
	var _sprite_rect: TextureRect = null
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite_rect = TextureRect.new()
		_sprite_rect.name = "HallSpriteRect"
		_sprite_rect.position = Vector2(4.0, 4.0)
		_sprite_rect.size = Vector2(20.0, 20.0)
		_sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite_rect)
		var mon_dict := creature_data if not creature_data.is_empty() else { "species_id": species_id, "is_fused": false }
		FusionSpriteBuilder.apply_creature_visual(_sprite_rect, mon_dict)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.44
		draw_circle(c, r, Color("#121318"))
		draw_arc(c, r, 0.0, TAU, 24, Color("#4A3520"), 1.0)
		draw_arc(c, r, _t * 2.2, _t * 2.2 + TAU * 0.68, 24, ring_color, 1.4)
		draw_arc(c, r - 3.0, -_t * 3.0, -_t * 3.0 + TAU * 0.52, 20, Color("#F4A236"), 1.0)
