class_name DynamicLoreNPC
extends StaticBody2D

## Gen 5 Paleo-Tech Act-Reactive Town NPC & Lore Signpost (res://overworld/dynamic_lore_npc.gd).
## Automatically selects the highest-priority dialogue tier on OverworldPlayer interaction:
##  1. Matching entries in flag_override_dialogue (checking flag_priority_order first, then remaining keys,
##     including built-in GameState properties like is_prime_sovereign and has_shiny_charm)
##  2. Act-reactive dialogue_by_act keyed by current Story Act (1 = Triassic, 2 = Jurassic, 3 = Cretaceous, 4 = Post-Game)
## Displays a crisp Gen 5 storm-glass typewriter dialogue box respecting TrainerSettings.get_typewriter_cps().

signal dialogue_started(source_key: String, lines: PackedStringArray)
signal dialogue_finished

@export_group("NPC Identity & Visuals")
@export var npc_name: String = "Basin Researcher"
@export_enum("npc", "signpost", "holo_kiosk") var prop_style: String = "npc"
@export var character_role_hint: String = ""
@export var accent_color: Color = Color(0.22, 0.92, 1.0)
@export var coat_color: Color = Color(0.84, 0.88, 0.94)
@export var sprite_texture: Texture2D
@export var pixel_font: Font

@export_group("Act-Reactive & Flag-Override Dialogue")
@export var dialogue_by_act: Dictionary = {
	1: ["Welcome to the Triassic Basin! Professor Von Valencius is tracking conduit ripples near Sparkcrag."],
	2: ["Did you hear? The Amber Syndicate locked down the Jurassic Canopy Hub—watch your footing out there!"],
	3: ["Storm-glass alarms are blaring toward the K-Pg Crater. All Eight Apex Trials have led to this moment!"],
	4: ["The skies are clear again! Trainers from across the Basin are testing their teams at the Epoch Citadel."],
}
@export var flag_to_set_on_read: String = ""
@export var flag_override_dialogue: Dictionary = {
	"tricore_splicer_unlocked": ["Incredible—Professor Von Valencius stabilized the Tri-Core Protocol! Now you can splice 3-part Sovereigns at any Fuse Crucible."],
	"is_prime_sovereign": ["Prime Sovereign! Everyone in town saw your Hall of Epochs victory broadcast across the holo-grid!"],
	"project_kpg_stopped": ["You actually stopped Project K-Pg and shattered Vespera's Tri-Core Chimera! The amber conduits are humming peacefully again."],
	"act2_tricore_log_found": ["Wait—you decrypted those Syndicate logs? Vespera isn't just awakening the 3 Legendary Fossils... she's forcing a forbidden Tri-Core Splice!"],
}
@export var flag_priority_order: PackedStringArray = PackedStringArray([
	"tricore_splicer_unlocked",
	"is_prime_sovereign",
	"project_kpg_stopped",
	"act3_chimera_defeated",
	"act3_spire_breached",
	"act2_vespera_reveal_seen",
	"act2_tricore_log_found",
	"act1_ignition_fossil_resolved",
	"cleared_trial_01_taro",
])

var is_talking: bool = false
var _active_player: OverworldPlayer = null
var _active_lines: PackedStringArray = PackedStringArray()
var _line_index: int = 0
var _visible_chars: float = 0.0
var _line_complete: bool = false

var _sprite: Sprite2D = null
var _char_sprite: BW2CharacterSprite = null
var _dlg_layer: CanvasLayer = null
var _speaker_lbl: Label = null
var _text_lbl: Label = null
var _prompt_lbl: Label = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	_ensure_collider_and_visual()


func _exit_tree() -> void:
	_close_dialogue()


func _ensure_collider_and_visual() -> void:
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shape := RectangleShape2D.new()
		shape.size = Vector2(18.0, 14.0) if prop_style == "npc" else Vector2(22.0, 14.0)
		col.shape = shape
		add_child(col)

	if sprite_texture != null:
		_sprite = Sprite2D.new()
		_sprite.name = "PropSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.texture = sprite_texture
		var sc := clampf(26.0 / maxf(1.0, sprite_texture.get_size().y), 0.18, 1.0)
		_sprite.scale = Vector2(sc, sc)
		_sprite.position = Vector2(0.0, -6.0)
		add_child(_sprite)
	elif prop_style == "npc":
		_char_sprite = BW2CharacterSprite.new()
		_char_sprite.name = "NPCCharacterSprite"
		_char_sprite.target_height_px = 28.0
		add_child(_char_sprite)
		var hint := character_role_hint if not character_role_hint.is_empty() else npc_name
		_char_sprite.set_character_role(hint)
	queue_redraw()


func _is_flag_active(flag_key: String) -> bool:
	var key := flag_key.strip_edges()
	if key.is_empty():
		return false
	if key == "is_prime_sovereign":
		return GameState.is_prime_sovereign
	if key == "has_shiny_charm":
		return GameState.has_shiny_charm()
	return bool(GameState.get_flag(key, false))


func _normalize_lines(raw_val: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if raw_val is PackedStringArray:
		for s in (raw_val as PackedStringArray):
			if not str(s).strip_edges().is_empty():
				out.append(str(s))
	elif raw_val is Array:
		for item in (raw_val as Array):
			var s := str(item).strip_edges()
			if not s.is_empty():
				out.append(s)
	elif raw_val is String:
		var s := (raw_val as String).strip_edges()
		if not s.is_empty():
			out.append(s)
	return out


func resolve_active_dialogue() -> Dictionary:
	# 1. Flag override priority check
	for prio_key in flag_priority_order:
		var fk := str(prio_key).strip_edges()
		if flag_override_dialogue.has(fk) and _is_flag_active(fk):
			var lines := _normalize_lines(flag_override_dialogue[fk])
			if not lines.is_empty():
				return { "source": "flag:" + fk, "lines": lines, "act": GameState.get_current_story_act() }

	for raw_fk in flag_override_dialogue.keys():
		var fk := str(raw_fk).strip_edges()
		if _is_flag_active(fk):
			var lines := _normalize_lines(flag_override_dialogue[raw_fk])
			if not lines.is_empty():
				return { "source": "flag:" + fk, "lines": lines, "act": GameState.get_current_story_act() }

	# 2. Act-reactive fallback (current act downward to 1)
	var cur_act: int = clampi(GameState.get_current_story_act(), 1, 4)
	for try_act in range(cur_act, 0, -1):
		var raw_entry: Variant = null
		if dialogue_by_act.has(try_act):
			raw_entry = dialogue_by_act[try_act]
		elif dialogue_by_act.has(str(try_act)):
			raw_entry = dialogue_by_act[str(try_act)]
		if raw_entry != null:
			var lines := _normalize_lines(raw_entry)
			if not lines.is_empty():
				return { "source": "act:%d" % try_act, "lines": lines, "act": try_act }

	return {
		"source": "default",
		"lines": PackedStringArray(["The amber conduits hum softly across the Triassic Basin."]),
		"act": cur_act,
	}


func interact(player_node: OverworldPlayer = null) -> Dictionary:
	if is_talking:
		advance_or_close()
		return {}

	var resolved := resolve_active_dialogue()
	if not flag_to_set_on_read.strip_edges().is_empty():
		GameState.set_flag(flag_to_set_on_read.strip_edges(), true, false)
	_active_lines = resolved["lines"] as PackedStringArray
	if _active_lines.is_empty():
		return resolved

	is_talking = true
	_active_player = player_node
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	_line_index = 0
	_open_dialogue_box()
	_show_current_line()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
	dialogue_started.emit(str(resolved["source"]), _active_lines)
	return resolved


func advance_or_close() -> void:
	if not is_talking:
		return
	if not _line_complete:
		_finish_current_line_instantly()
		return
	_line_index += 1
	if _line_index >= _active_lines.size():
		_close_dialogue()
		return
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -3.0)
	_show_current_line()


func _open_dialogue_box() -> void:
	if is_instance_valid(_dlg_layer):
		return
	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "DynamicLoreDialogueLayer"
	_dlg_layer.layer = 68
	_dlg_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_dlg_layer)

	# Elevated Gen 5 Pokémon Speaker Nameplate tab protruding cleanly over the frame
	var name_tab := PanelContainer.new()
	name_tab.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	name_tab.position = Vector2(18.0, 158.0)
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.09, 0.13, 0.22, 0.98)
	nsb.border_color = Color(1.0, 0.78, 0.22)
	nsb.anti_aliasing = false
	nsb.set_border_width_all(2)
	nsb.set_content_margin_all(3)
	name_tab.add_theme_stylebox_override("panel", nsb)
	_dlg_layer.add_child(name_tab)

	_speaker_lbl = Label.new()
	_speaker_lbl.text = " %s " % npc_name.to_upper()
	_style_label(_speaker_lbl, 8, Color(1.0, 0.86, 0.34))
	name_tab.add_child(_speaker_lbl)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.position = Vector2(12.0, 173.0)
	panel.size = Vector2(360.0, 57.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.97)
	sb.border_color = accent_color
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", sb)
	_dlg_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	_text_lbl = Label.new()
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_label(_text_lbl, 7, Color(0.97, 0.98, 1.0))
	vbox.add_child(_text_lbl)

	_prompt_lbl = Label.new()
	_prompt_lbl.text = "▼ [ENTER / E]"
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(_prompt_lbl, 6, Color(1.0, 0.80, 0.24))
	vbox.add_child(_prompt_lbl)


func _show_current_line() -> void:
	if not is_instance_valid(_text_lbl) or _line_index < 0 or _line_index >= _active_lines.size():
		return
	var line_txt: String = _active_lines[_line_index]
	_text_lbl.text = line_txt
	var instant: bool = TrainerSettings != null and TrainerSettings.is_instant_text_active()
	var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 48.0
	if instant or cps <= 0.0 or cps >= 500.0:
		_visible_chars = float(line_txt.length())
		_text_lbl.visible_characters = -1
		_line_complete = true
	else:
		_visible_chars = 0.0
		_text_lbl.visible_characters = 0
		_line_complete = false


func _finish_current_line_instantly() -> void:
	if is_instance_valid(_text_lbl):
		_text_lbl.visible_characters = -1
	_line_complete = true


func _close_dialogue() -> void:
	if not is_talking and not is_instance_valid(_dlg_layer):
		return
	is_talking = false
	if is_instance_valid(_dlg_layer):
		_dlg_layer.queue_free()
		_dlg_layer = null
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
		_active_player = null
	dialogue_finished.emit()


func _process(delta: float) -> void:
	if not is_talking or _line_complete or not is_instance_valid(_text_lbl):
		return
	var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 48.0
	_visible_chars += cps * delta
	var total_len: int = _text_lbl.text.length()
	if int(_visible_chars) >= total_len:
		_finish_current_line_instantly()
	else:
		_text_lbl.visible_characters = int(_visible_chars)


func _unhandled_input(event: InputEvent) -> void:
	if not is_talking:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_dialogue()
	elif event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")):
		get_viewport().set_input_as_handled()
		advance_or_close()


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _draw() -> void:
	if (is_instance_valid(_sprite) and _sprite.visible) or (is_instance_valid(_char_sprite) and _char_sprite.has_valid_sheet()):
		return
	draw_circle(Vector2(0.0, 5.0), 6.5, Color(0.0, 0.0, 0.0, 0.34))
	match prop_style:
		"signpost":
			# Crisp Gen 5 beveled cedar & amber-trimmed directory signpost
			var sh_pts := PackedVector2Array()
			for i in range(14):
				var a := float(i) * TAU / 14.0
				sh_pts.append(Vector2(cos(a) * 9.0, 5.0 + sin(a) * 3.0))
			draw_colored_polygon(sh_pts, Color(0.02, 0.04, 0.07, 0.38))
			# Timber post + darker left edge
			draw_rect(Rect2(-2.0, -5.0, 4.0, 10.0), Color(0.42, 0.28, 0.16))
			draw_rect(Rect2(-2.0, -5.0, 1.0, 10.0), Color(0.24, 0.16, 0.09))
			# Beveled oak frame around dark slate plaque
			draw_rect(Rect2(-11.0, -17.0, 22.0, 13.0), Color(0.22, 0.15, 0.09))
			draw_rect(Rect2(-10.0, -16.0, 20.0, 11.0), Color(0.56, 0.39, 0.22))
			draw_rect(Rect2(-9.0, -15.0, 18.0, 9.0), Color(0.11, 0.14, 0.20))
			# Subtle amber header line & legible town text strokes
			draw_rect(Rect2(-8.0, -14.0, 16.0, 1.0), Color(1.0, 0.74, 0.24))
			draw_line(Vector2(-7.0, -11.0), Vector2(6.0, -11.0), Color(0.92, 0.95, 0.98), 1.0)
			draw_line(Vector2(-7.0, -8.5), Vector2(3.0, -8.5), Color(0.68, 0.84, 0.94), 1.0)
		"holo_kiosk":
			draw_rect(Rect2(-10.0, -8.0, 20.0, 13.0), Color(0.20, 0.24, 0.32))
			draw_rect(Rect2(-8.0, -20.0, 16.0, 12.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.35))
			draw_rect(Rect2(-8.0, -20.0, 16.0, 12.0), accent_color, false, 1.5)
		_:
			draw_rect(Rect2(-6.0, -9.0, 12.0, 13.0), coat_color)
			draw_rect(Rect2(-5.0, -3.0, 10.0, 2.0), accent_color)
			draw_rect(Rect2(-4.5, -16.0, 9.0, 7.5), Color(0.94, 0.78, 0.64))
			draw_rect(Rect2(-5.0, -18.0, 10.0, 3.0), coat_color.darkened(0.35))
