class_name RotomCatalog
extends Area2D

## Sparkcrag Rotom Catalog & Appliance Form Swapper (res://scripts/world/mechanics/RotomCatalog.gd).
## Swaps any party Rotom cleanly across Base, Heat, Wash, Frost, Fan, and Mow forms:
##  - Updates species_id, types, base_stats, live computed stats, and display_name (if un-nicknamed)
##  - Swaps form-exclusive signature moves cleanly (overheat / hydro_pump / blizzard / air_slash / leaf_storm)
##  - Enforces TEXTURE_FILTER_NEAREST, integer-snapped positioning, and carved-bronze 9-slice UI.

signal rotom_form_changed(party_index: int, new_species_id: String)

const ROTOM_FORMS: Dictionary = {
	"rotom": {
		"label": "Base Rotom (Electric / Ghost)",
		"types": ["electric", "ghost"],
		"move": "",
		"base_stats": {"hp": 50, "attack": 50, "defense": 77, "special-attack": 95, "special-defense": 77, "speed": 91}
	},
	"rotom_heat": {
		"label": "Heat Rotom (Electric / Fire — Overheat)",
		"types": ["electric", "fire"],
		"move": "overheat",
		"base_stats": {"hp": 50, "attack": 65, "defense": 107, "special-attack": 105, "special-defense": 107, "speed": 86}
	},
	"rotom_wash": {
		"label": "Wash Rotom (Electric / Water — Hydro Pump)",
		"types": ["electric", "water"],
		"move": "hydro_pump",
		"base_stats": {"hp": 50, "attack": 65, "defense": 107, "special-attack": 105, "special-defense": 107, "speed": 86}
	},
	"rotom_frost": {
		"label": "Frost Rotom (Electric / Ice — Blizzard)",
		"types": ["electric", "ice"],
		"move": "blizzard",
		"base_stats": {"hp": 50, "attack": 65, "defense": 107, "special-attack": 105, "special-defense": 107, "speed": 86}
	},
	"rotom_fan": {
		"label": "Fan Rotom (Electric / Flying — Air Slash)",
		"types": ["electric", "flying"],
		"move": "air_slash",
		"base_stats": {"hp": 50, "attack": 65, "defense": 107, "special-attack": 105, "special-defense": 107, "speed": 86}
	},
	"rotom_mow": {
		"label": "Mow Rotom (Electric / Grass — Leaf Storm)",
		"types": ["electric", "grass"],
		"move": "leaf_storm",
		"base_stats": {"hp": 50, "attack": 65, "defense": 107, "special-attack": 105, "special-defense": 107, "speed": 86}
	}
}

const ALL_FORM_MOVES: Array[String] = ["overheat", "hydro_pump", "blizzard", "air_slash", "leaf_storm"]

var _player_in_range: bool = false
var _popup: PopupPanel = null
var _active_party_idx: int = -1
var _pixel_font: Font = null
var _anim_t: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = position.round()
	_pixel_font = MesozoicUIStyle.get_pixel_font()
	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		col.name = "CollisionShape2D"
		var shp := RectangleShape2D.new()
		shp.size = Vector2(28, 22)
		col.shape = shp
		add_child(col)
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	_build_catalog_popup()
	queue_redraw()


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()


func _draw() -> void:
	# Nearest-neighbor Sparkcrag Rotom Appliance Crate & Glowing Plasma Catalog
	var pulse := 0.72 + 0.28 * sin(_anim_t * 5.0)
	draw_rect(Rect2(-14, -10, 28, 20), Color("#34241C"), true)
	draw_rect(Rect2(-14, -10, 28, 20), Color("#C49450"), false, 1.0)
	draw_rect(Rect2(-11, -7, 22, 14), Color("#4A3224"), true)
	# Glowing orange-blue Rotom catalog screen on crate lid
	draw_rect(Rect2(-8, -5, 16, 10), Color("#1A1F2C"), true)
	draw_rect(Rect2(-6, -3, 12, 6), Color(1.0, 0.48, 0.16, pulse), true)
	draw_rect(Rect2(-4, -1, 8, 2), Color(0.39, 0.89, 1.0, pulse), true)
	if _pixel_font != null:
		var lbl := "ROTOM CATALOG"
		var sz := _pixel_font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var bw := ceilf(sz.x) + 8.0
		var bx := -bw * 0.5
		var by := -23.0
		draw_rect(Rect2(bx, by, bw, 10.0), Color(0.08, 0.07, 0.09, 0.88), true)
		draw_rect(Rect2(bx, by, bw, 10.0), Color("#FFBE3B"), false, 1.0)
		draw_string(_pixel_font, Vector2(bx + 4.0, by + 7.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color("#FFE28A"))


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = true


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player") or body.name == "OverworldPlayer":
		_player_in_range = false


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or (_popup != null and _popup.visible):
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		_open_catalog()


func interact(_actor: Node = null) -> bool:
	return _open_catalog()


func _open_catalog() -> bool:
	_active_party_idx = _find_party_rotom_index()
	if _active_party_idx == -1:
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast("Rotom Catalog: Bring a Rotom in your party to swap appliance forms.")
		return false

	if is_instance_valid(_popup):
		_popup.popup_centered()
	return true


func _find_party_rotom_index() -> int:
	if GameState == null or not ("party" in GameState) or not (GameState.party is Array):
		return -1
	for i in range(GameState.party.size()):
		var mon: Variant = GameState.party[i]
		var sid: String = str((mon as Dictionary).get("species_id", "")).to_lower() if mon is Dictionary else ""
		if ROTOM_FORMS.has(sid):
			return i
	return -1


func _apply_rotom_form(target_form_id: String) -> bool:
	if is_instance_valid(_popup):
		_popup.hide()
	if GameState == null or not ("party" in GameState):
		return false
	if _active_party_idx < 0 or _active_party_idx >= GameState.party.size() or not ROTOM_FORMS.has(str((GameState.party[_active_party_idx] as Dictionary).get("species_id", "")).to_lower()):
		_active_party_idx = _find_party_rotom_index()
	if _active_party_idx < 0 or _active_party_idx >= GameState.party.size():
		return false
	if not ROTOM_FORMS.has(target_form_id):
		return false

	var mon: Dictionary = GameState.party[_active_party_idx]
	var form_data: Dictionary = ROTOM_FORMS[target_form_id]
	var raw_bs: Dictionary = form_data["base_stats"] as Dictionary

	mon["species_id"] = target_form_id
	mon["current_form_id"] = "" if target_form_id == "rotom" else target_form_id

	var display_types: Array[String] = []
	for t in (form_data["types"] as Array):
		display_types.append(str(t).capitalize())
	mon["types"] = display_types

	# Preserve both hyphenated PokeAPI stat keys and Amber Epoch short keys for _recalculate_member_stats
	var merged_bs: Dictionary = raw_bs.duplicate(true)
	merged_bs["atk"] = int(raw_bs.get("attack", 65))
	merged_bs["def"] = int(raw_bs.get("defense", 107))
	merged_bs["sp_atk"] = int(raw_bs.get("special-attack", 105))
	merged_bs["sp_def"] = int(raw_bs.get("special-defense", 107))
	merged_bs["spd"] = int(raw_bs.get("speed", 86))
	mon["base_stats"] = merged_bs

	if not bool(mon.get("is_nicknamed", false)):
		mon["display_name"] = target_form_id.replace("_", " ").capitalize()

	if GameState.has_method("_recalculate_member_stats"):
		var old_max: int = maxi(1, int(mon.get("max_hp", 1)))
		var old_hp: int = int(mon.get("hp", old_max))
		GameState.call("_recalculate_member_stats", mon)
		mon["hp"] = clampi(old_hp, 0, maxi(1, int(mon.get("max_hp", old_max))))

	# Swap form-exclusive signature move cleanly
	if mon.has("moves") and mon["moves"] is Array:
		var moves: Array = mon["moves"]
		var new_move: String = str(form_data["move"])
		var replaced := false
		for i in range(moves.size()):
			if str(moves[i]).to_lower() in ALL_FORM_MOVES:
				if new_move.is_empty():
					moves.remove_at(i)
				else:
					moves[i] = new_move
				replaced = true
				break
		if not replaced and not new_move.is_empty():
			if moves.size() < 4:
				moves.append(new_move)
			else:
				moves[3] = new_move

	GameState.party[_active_party_idx] = mon
	if GameState.has_signal("party_changed"):
		GameState.party_changed.emit()

	rotom_form_changed.emit(_active_party_idx, target_form_id)

	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm")
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast("Rotom shifted into %s!" % target_form_id.replace("_", " ").capitalize())
	return true


func _build_catalog_popup() -> void:
	var fnt := MesozoicUIStyle.get_pixel_font()
	var tfnt := MesozoicUIStyle.get_title_font()

	_popup = PopupPanel.new()
	_popup.name = "RotomCatalogPopup"
	_popup.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_popup.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	add_child(_popup)

	var vbox := VBoxContainer.new()
	vbox.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vbox.custom_minimum_size = Vector2(268, 0)
	vbox.add_theme_constant_override("separation", 4)
	_popup.add_child(vbox)

	var title := Label.new()
	title.text = "SPARKCRAG ROTOM CATALOG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", tfnt)
	title.add_theme_font_size_override("font_size", 7)
	title.add_theme_color_override("font_color", Color("#FFE28A"))
	vbox.add_child(title)

	for raw_form_id in ROTOM_FORMS.keys():
		var form_id := str(raw_form_id)
		var btn := Button.new()
		btn.text = str(ROTOM_FORMS[form_id]["label"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		MesozoicUIStyle.style_bronze_button(btn, fnt, 5, form_id != "rotom")
		btn.pressed.connect(_apply_rotom_form.bind(form_id))
		vbox.add_child(btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	MesozoicUIStyle.style_bronze_button(cancel_btn, fnt, 5, false, true)
	cancel_btn.pressed.connect(_popup.hide)
	vbox.add_child(cancel_btn)
