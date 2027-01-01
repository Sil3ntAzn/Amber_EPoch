class_name FishingAnglerNPC
extends StaticBody2D

## Friendly Paleo-Angler NPC standing beside fishing piers & coastal docks.
## Safeguards for unmissable Old Paleo-Rod progression:
##  - Displays a bobbing '?' rod-gift cue until StoryFlags.HAS_OLD_ROD == true
##    (or until this dock's rod upgrade is claimed!).
##  - Primary Angler (Basalt Haven Pier): grants Old Paleo-Rod on first talk.
##  - Backup Dock Anglers (Central Station Ferry Dock / Splice Port Harbor):
##    guarantees the player receives Old Paleo-Rod if somehow missed earlier,
##    AND rewards Good Paleo-Rod (>= 2 Emblems) / Super Paleo-Rod (Post-Game)!

signal rod_gifted(rod_id: String)

@export var npc_id: String = "basalt_old_angler"
@export var dialogue_id: String = "basalt_old_angler"
@export var angler_name: String = "Old Angler Bram"
@export_enum("primary_basalt_pier", "backup_amberlink_dock", "backup_splice_harbor") var angler_role: String = "primary_basalt_pier"
@export var facing_dir: Vector2 = Vector2.DOWN
@export var pixel_font: Font

var char_sprite: BW2CharacterSprite = null
var _cue_2d: _AnglerCue2D = null
var _dlg_layer: CanvasLayer = null
var _dlg_label: Label = null
var _dlg_speaker: Label = null
var _dlg_lines: PackedStringArray = PackedStringArray()
var _dlg_idx: int = 0
var _dlg_active: bool = false
var _active_player: OverworldPlayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 4
	collision_mask = 0
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("fishing_anglers"):
		add_to_group("fishing_anglers")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(14.0, 12.0)
		col.shape = sh
		add_child(col)

	char_sprite = BW2CharacterSprite.new()
	char_sprite.name = "AnglerCharacterSprite"
	char_sprite.target_height_px = 28.0
	add_child(char_sprite)
	if not char_sprite.set_character_role("reef_diver", "angler:" + angler_role):
		char_sprite.set_character_role("scout_a")
	char_sprite.set_facing_dir(facing_dir)

	_cue_2d = _AnglerCue2D.new()
	_cue_2d.position = Vector2(0.0, -34.0)
	add_child(_cue_2d)
	_refresh_cue_visibility()


func should_show_gift_cue() -> bool:
	if GameState == null:
		return false
	if GameState.party.is_empty() and not bool(GameState.get_flag(GameState.StoryFlags.HAS_STARTER, false)):
		return false
	if not bool(GameState.get_flag(GameState.StoryFlags.HAS_OLD_ROD, false)):
		return true
	if angler_role == "backup_amberlink_dock" and not bool(GameState.get_flag(GameState.StoryFlags.HAS_GOOD_ROD, false)) and GameState.cleared_apex_trials.size() >= 2:
		return true
	if angler_role == "backup_splice_harbor" and not bool(GameState.get_flag(GameState.StoryFlags.HAS_SUPER_ROD, false)) and (GameState.is_prime_sovereign or GameState.cleared_apex_trials.size() >= 6):
		return true
	return false


func get_effective_dialogue_id() -> String:
	var did := dialogue_id.strip_edges().to_lower()
	return did if not did.is_empty() else npc_id.strip_edges().to_lower()


func _refresh_cue_visibility() -> void:
	if is_instance_valid(_cue_2d):
		_cue_2d.visible = should_show_gift_cue()


func interact(player: OverworldPlayer = null) -> Dictionary:
	_active_player = player
	if is_instance_valid(player) and is_instance_valid(char_sprite):
		var d := player.global_position - global_position
		if d.length_squared() > 1.0:
			facing_dir = d.normalized()
			char_sprite.set_facing_dir(facing_dir)

	var gifted_rod: String = ""
	var lines: PackedStringArray

	if GameState != null and GameState.party.is_empty() and not bool(GameState.get_flag(GameState.StoryFlags.HAS_STARTER, false)):
		lines = PackedStringArray([
			"Whoa there, kid! The reef swimmers under this pier pack a real bite—don't cast a line without a partner dinosaur to back you up!",
			"Go find Professor von Valencius up on Route 1 and get your first companion, then come right back here for my spare Old Paleo-Rod!",
		])
	elif GameState != null and not bool(GameState.get_flag(GameState.StoryFlags.HAS_OLD_ROD, false)):
		GameState.grant_fishing_rod("old_paleo_rod", false)
		gifted_rod = "old_paleo_rod"
		if AudioManager != null:
			AudioManager.play_jingle("item_get")
		if angler_role == "primary_basalt_pier":
			lines = PackedStringArray([
				"Hah! Good eye for the cove, kid! Finnyx and shelled ammonites love the warm currents under this pier.",
				"Here—take my spare OLD PALEO-ROD! Walk out to the end of the pier and press [F] facing the water to cast.",
				"When you see the '!' flash and hear the splash, hit [E] or [SPACE] quick before it slips away!",
			])
		else:
			lines = PackedStringArray([
				"Whoa—you made it all the way to the harbor without a fishing rod?! Can't let a scout miss the best catches!",
				"Take this OLD PALEO-ROD on the house! Face any shoreline or dock edge and press [F] to cast.",
			])
	elif angler_role == "backup_amberlink_dock" and GameState != null and not bool(GameState.get_flag(GameState.StoryFlags.HAS_GOOD_ROD, false)):
		if GameState.cleared_apex_trials.size() >= 2:
			GameState.grant_fishing_rod("good_paleo_rod", false)
			gifted_rod = "good_paleo_rod"
			if AudioManager != null:
				AudioManager.play_jingle("item_get")
			lines = PackedStringArray([
				"Two Apex Emblems already?! Your Old Paleo-Rod deserves an upgrade!",
				"Received the GOOD PALEO-ROD! Now you can reel in deep-water Mosurge, Relicanth, and rare held relics!",
			])
		else:
			lines = PackedStringArray([
				"Your Old Paleo-Rod works great off Basalt Haven's pier and Route 1's marsh pond!",
				"Come back here once you've earned 2 Apex Emblems and I'll tune you up with a Good Paleo-Rod.",
			])
	elif angler_role == "backup_splice_harbor" and GameState != null and not bool(GameState.get_flag(GameState.StoryFlags.HAS_SUPER_ROD, false)):
		if GameState.is_prime_sovereign or GameState.cleared_apex_trials.size() >= 6:
			GameState.grant_fishing_rod("super_paleo_rod", false)
			gifted_rod = "super_paleo_rod"
			if AudioManager != null:
				AudioManager.play_jingle("item_get")
			lines = PackedStringArray([
				"A Epoch Champion standing on Splice Port's breakwater! You've earned the finest reel in the Archipelago.",
				"Received the SUPER PALEO-ROD! Apex Spinosurge, Lapras, Milotic, and rare Amber Relics await beneath the waves!",
			])
		else:
			lines = PackedStringArray([
				"The deep trenches past Splice Port teem with colossal prehistoric predators—keep sharpening your emblems!",
			])
	else:
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -4.0)
		lines = PackedStringArray([
			"Stand out on the pier tip or any shoreline and press [F] to cast your %s!" % _best_rod_label(),
			"Watch closely for the bobber dip and bold '!'—you've got just under a second to set the hook!",
		])

	_refresh_cue_visibility()
	if not gifted_rod.is_empty():
		rod_gifted.emit(gifted_rod)
	_open_dialogue(lines)
	return { "ok": true, "gifted_rod": gifted_rod, "lines": lines }


func _best_rod_label() -> String:
	if GameState == null:
		return "Paleo-Rod"
	var rid := GameState.get_best_fishing_rod_id()
	var meta: Dictionary = GameState.FISHING_RODS.get(rid, {}) as Dictionary
	return str(meta.get("display_name", "Old Paleo-Rod"))


var _dlg_typing: bool = false
var _dlg_vis_chars: float = 0.0
var _dlg_lockout: float = 0.0


func _begin_angler_line(txt: String) -> void:
	if not is_instance_valid(_dlg_label):
		return
	_dlg_label.text = txt
	var instant := TrainerSettings != null and TrainerSettings.is_instant_text_active()
	var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	if instant or cps <= 0.0 or cps >= 500.0 or txt.is_empty():
		_dlg_typing = false
		_dlg_label.visible_characters = -1
		_dlg_lockout = 0.12
	else:
		_dlg_typing = true
		_dlg_vis_chars = 0.0
		_dlg_label.visible_characters = 0
		_dlg_lockout = 0.14


func _process(delta: float) -> void:
	if not _dlg_active:
		return
	if _dlg_lockout > 0.0:
		_dlg_lockout = maxf(0.0, _dlg_lockout - delta)
	if _dlg_typing and is_instance_valid(_dlg_label):
		var ff := TrainerSettings.get_dialogue_fast_forward_mult() if TrainerSettings != null else 1.0
		var cps := (TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0) * ff
		_dlg_vis_chars += cps * delta
		if int(_dlg_vis_chars) >= _dlg_label.text.length():
			_dlg_typing = false
			_dlg_label.visible_characters = -1
			_dlg_lockout = 0.12
		else:
			_dlg_label.visible_characters = int(_dlg_vis_chars)


func _open_dialogue(lines: PackedStringArray) -> void:
	if lines.is_empty() or not is_inside_tree():
		return
	_dlg_lines = lines
	_dlg_idx = 0
	_dlg_active = true
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	if not is_instance_valid(_dlg_layer):
		_dlg_layer = CanvasLayer.new()
		_dlg_layer.name = "FishingAnglerDialogueLayer"
		_dlg_layer.layer = 74
		add_child(_dlg_layer)

		var tab := PanelContainer.new()
		tab.position = Vector2(18.0, 155.0)
		tab.add_theme_stylebox_override("panel", _make_box_style(Color(0.08, 0.14, 0.22, 0.98), Color(0.24, 0.90, 1.0), 2, 3))
		_dlg_layer.add_child(tab)
		_dlg_speaker = Label.new()
		_style_lbl(_dlg_speaker, 7, Color(1.0, 0.86, 0.32))
		tab.add_child(_dlg_speaker)

		var panel := PanelContainer.new()
		panel.position = Vector2(12.0, 170.0)
		panel.size = Vector2(360.0, 58.0)
		panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.08, 0.14, 0.97), Color(1.0, 0.78, 0.24), 2, 6))
		_dlg_layer.add_child(panel)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		panel.add_child(vb)
		_dlg_label = Label.new()
		_dlg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_dlg_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
		_dlg_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style_lbl(_dlg_label, 7, Color(0.97, 0.97, 0.92))
		vb.add_child(_dlg_label)
		var hint := Label.new()
		hint.text = "▼ [E / ENTER]"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_lbl(hint, 6, Color(0.32, 0.94, 1.0))
		vb.add_child(hint)

	_dlg_speaker.text = " %s " % angler_name.to_upper()
	_dlg_layer.visible = true
	if MesozoicUIStyle != null:
		MesozoicUIStyle.register_active_dialogue(_dlg_layer)
	_begin_angler_line(_dlg_lines[0])


func dismiss_dialogue_for_qa() -> void:
	_dlg_active = false
	_dlg_typing = false
	if is_instance_valid(_dlg_layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(_dlg_layer)
		_dlg_layer.visible = false
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)


func _input(event: InputEvent) -> void:
	if not _dlg_active:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var adv := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not adv and event is InputEventKey:
		var k := event as InputEventKey
		adv = k.pressed and not k.echo and (k.keycode == KEY_E or k.keycode == KEY_SPACE or k.keycode == KEY_Z or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER)
	if not adv and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		adv = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if adv:
		get_viewport().set_input_as_handled()
		if _dlg_lockout > 0.0:
			return
		if _dlg_typing:
			_dlg_typing = false
			if is_instance_valid(_dlg_label):
				_dlg_label.visible_characters = -1
			_dlg_lockout = 0.12
			return
		_dlg_idx += 1
		if _dlg_idx >= _dlg_lines.size():
			dismiss_dialogue_for_qa()
		else:
			if AudioManager != null:
				AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
			_begin_angler_line(_dlg_lines[_dlg_idx])


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


func _make_box_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


class _AnglerCue2D extends Node2D:
	var _t: float = 0.0

	func _process(delta: float) -> void:
		if not visible:
			return
		_t += delta
		position.y = -34.0 + sin(_t * 4.6) * 2.5
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(-7.0, -7.0, 14.0, 13.0), Color(0.05, 0.07, 0.12, 0.96), true)
		draw_rect(Rect2(-6.0, -6.0, 12.0, 11.0), Color(0.98, 0.96, 0.88, 0.98), true)
		draw_rect(Rect2(-7.0, -7.0, 14.0, 13.0), Color(1.0, 0.78, 0.24), false, 1.2)
		# Crisp '?' mark
		draw_line(Vector2(-2.0, -3.5), Vector2(2.0, -3.5), Color(0.10, 0.14, 0.24), 1.5)
		draw_line(Vector2(2.0, -3.5), Vector2(2.0, -1.0), Color(0.10, 0.14, 0.24), 1.5)
		draw_line(Vector2(2.0, -1.0), Vector2(0.0, 0.0), Color(0.10, 0.14, 0.24), 1.5)
		draw_rect(Rect2(-0.8, 2.2, 1.6, 1.6), Color(0.10, 0.14, 0.24), true)
