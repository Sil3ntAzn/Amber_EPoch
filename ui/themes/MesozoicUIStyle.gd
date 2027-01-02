class_name MesozoicUIStyle
extends RefCounted

## Global Carved-Basalt & Aged-Bronze UI Style Helper (res://ui/themes/MesozoicUIStyle.gd).
## Unifies Party, AmberBox, Paleodex, Bag, Mart, Research Board, Trophy Room, and Hall of Epochs
## with the Kindle Map aesthetic:
##   - Dark carved basalt panels (#1A1B20)
##   - Recessed obsidian-stone trays (#111216)
##   - Aged bronze borders (#8C6239) with carved 9-slice fossil/bronze corner reliefs
##   - Amber-gold active/selection highlights (#F4A236)
##   - Crisp cream text (#F2EAD3)
##   - Shared modal scrim + ref-counted Overworld HUD suppression (zero HUD overlap!)

const THEME_PATH: String = "res://ui/themes/MesozoicBasaltTheme.tres"

# Exact Kindle Map Carved-Basalt & Aged-Bronze Palette
const COL_BASALT_PANEL: Color    = Color("#1A1B20")
const COL_BASALT_DEEP: Color     = Color("#111216")
const COL_BASALT_RAISED: Color   = Color("#24262E")
const COL_BASALT_HOVER: Color    = Color("#33291D")
const COL_BRONZE_BORDER: Color   = Color("#8C6239")
const COL_BRONZE_LIGHT: Color    = Color("#B8894F")
const COL_BRONZE_DIM: Color      = Color("#5A4027")
const COL_AMBER_GOLD: Color      = Color("#F4A236")
const COL_AMBER_BRIGHT: Color    = Color("#FFE28A")
const COL_CREAM_TEXT: Color      = Color("#F2EAD3")
const COL_MUTED_SAND: Color      = Color("#B5A78C")
const COL_DANGER_CRIMSON: Color  = Color("#C94A3E")
const COL_EMERALD_OK: Color      = Color("#48C478")

# Warm Pinned Parchment-on-Basalt Palette (Research Board bounty cards)
const COL_PARCHMENT_BG: Color       = Color("#E8DCC0")
const COL_PARCHMENT_SHADOW: Color   = Color("#CBB88F")
const COL_PARCHMENT_BORDER: Color   = Color("#7A552F")
const COL_PARCHMENT_INK: Color      = Color("#231A12")
const COL_PARCHMENT_INK_SUB: Color  = Color("#4C3A28")

# Era Badge Colors (matching WorldMapPopup)
const ERA_COLORS: Dictionary = {
	"Triassic":   Color("#E87434"),
	"Jurassic":   Color("#42C46C"),
	"Cretaceous": Color("#48B8E0"),
	"Endgame":    Color("#F2C24C"),
	"Post-Game":  Color("#B274EC"),
}

static var _cached_theme: Theme = null
static var _cached_clean_body_font: Font = null
static var _cached_clean_title_font: Font = null
static var _nine_slice_cache: Dictionary = {}
static var _active_modals: Array[int] = []
static var _active_dialogue_nodes: Array[int] = []
static var _last_dialogue_closed_msec: int = 0
static var _cached_caret_tex: ImageTexture = null
static var _cached_gold_coin_tex: ImageTexture = null
static var _cached_spark4_tex: Dictionary = {}
static var _cached_mini_crest_tex: Dictionary = {}
static var _cached_pixel_arrow_tex: Dictionary = {}
static var _hud_was_open_before_modals: bool = false


static func load_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	if ResourceLoader.exists(THEME_PATH):
		_cached_theme = ResourceLoader.load(THEME_PATH) as Theme
	if _cached_theme == null:
		_cached_theme = HD2DMenuIcons.load_hd2d_theme()
	return _cached_theme


static func get_pixel_font(fallback: Font = null) -> Font:
	## Unified clean pixel-sharp display font (exact same FontFile as KindleCampfire headers)
	## with variation_embolden = 0.0 so uppercase spaces (U+0020) never emit stray 1px dots.
	if fallback != null:
		return fallback
	if _cached_clean_body_font != null:
		return _cached_clean_body_font
	var base := HD2DMenuIcons.get_display_font()
	if base != null:
		var fv := FontVariation.new()
		fv.base_font = base
		fv.variation_embolden = 0.0
		fv.variation_opentype = { "wght": 560, "wdth": 100 }
		fv.spacing_space = 1
		_cached_clean_body_font = fv
		return _cached_clean_body_font
	var th := load_theme()
	if th != null and th.default_font != null:
		return th.default_font
	return ThemeDB.fallback_font


static func get_title_font(fallback: Font = null) -> Font:
	## Bold-weight variant of the exact same KindleCampfire clean font resource (variation_embolden = 0.0).
	if fallback != null:
		return fallback
	if _cached_clean_title_font != null:
		return _cached_clean_title_font
	var base := HD2DMenuIcons.get_display_font()
	if base != null:
		var fv := FontVariation.new()
		fv.base_font = base
		fv.variation_embolden = 0.0
		fv.variation_opentype = { "wght": 700, "wdth": 100 }
		fv.spacing_glyph = 0
		fv.spacing_space = 1
		_cached_clean_title_font = fv
		return _cached_clean_title_font
	return get_pixel_font()


static func apply_theme(root: Control) -> void:
	if root == null:
		return
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var th := load_theme()
	if th != null:
		root.theme = th


static func _get_game_state() -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("GameState")
	return null


static func push_modal_overlay(owner_node: Node) -> void:
	## Reference-counted overworld HUD suppressor: while any modal screen is open,
	## hides ControlHintRibbon & FieldGearHUD cleanly via GameState.set_pause_menu_open(true),
	## and automatically restores the true pause-menu visibility when owner_node leaves the tree.
	if owner_node == null:
		return
	var oid := owner_node.get_instance_id()
	if _active_modals.has(oid):
		return
	var gs := _get_game_state()
	if _active_modals.is_empty():
		_hud_was_open_before_modals = _is_any_pause_menu_currently_open()
	_active_modals.append(oid)
	if gs != null and gs.has_method("set_pause_menu_open"):
		gs.call("set_pause_menu_open", true)
	var cb := Callable(MesozoicUIStyle, "_on_modal_tree_exiting").bind(oid)
	if not owner_node.tree_exiting.is_connected(cb):
		owner_node.tree_exiting.connect(cb)


static func pop_modal_overlay(owner_node: Node) -> void:
	if owner_node == null:
		return
	_on_modal_tree_exiting(owner_node.get_instance_id())


static func _is_any_pause_menu_currently_open() -> bool:
	var ml := Engine.get_main_loop()
	if not (ml is SceneTree):
		return false
	var root := (ml as SceneTree).root
	if root == null:
		return false
	return _scan_node_for_open_pause_menu(root)


static func _scan_node_for_open_pause_menu(n: Node) -> bool:
	if n == null:
		return false
	if n.has_method("is_menu_open") and n.get_script() != null:
		var spath := str((n.get_script() as Resource).resource_path)
		if spath.ends_with("overworld_pause_menu.gd") and bool(n.call("is_menu_open")):
			return true
	for ch in n.get_children():
		if _scan_node_for_open_pause_menu(ch):
			return true
	return false


static func _on_modal_tree_exiting(oid: int) -> void:
	var idx := _active_modals.find(oid)
	if idx >= 0:
		_active_modals.remove_at(idx)
	# Prune any freed references defensively
	for i in range(_active_modals.size() - 1, -1, -1):
		if instance_from_id(_active_modals[i]) == null:
			_active_modals.remove_at(i)
	if _active_modals.is_empty():
		var gs := _get_game_state()
		if gs != null and gs.has_method("set_pause_menu_open"):
			gs.call("set_pause_menu_open", _is_any_pause_menu_currently_open())


static func get_active_modal_count() -> int:
	return _active_modals.size()


static func register_active_dialogue(node: Node) -> void:
	## Registers an overworld/interior dialogue layer or panel so OverworldHUD's
	## bottom control strip automatically hides while dialogue is visible and restores on close.
	if node == null:
		return
	var nid := node.get_instance_id()
	if not _active_dialogue_nodes.has(nid):
		_active_dialogue_nodes.append(nid)
	var cb := Callable(MesozoicUIStyle, "_on_dialogue_node_exiting").bind(nid)
	if not node.tree_exiting.is_connected(cb):
		node.tree_exiting.connect(cb)


static func unregister_active_dialogue(node: Node) -> void:
	if node == null:
		return
	var nid := node.get_instance_id()
	if _active_dialogue_nodes.has(nid):
		mark_dialogue_just_closed()
	_on_dialogue_node_exiting(nid)


static func mark_dialogue_just_closed() -> void:
	_last_dialogue_closed_msec = Time.get_ticks_msec()


static func was_dialogue_just_closed(cooldown_ms: int = 180) -> bool:
	if _last_dialogue_closed_msec <= 0:
		return false
	var elapsed := Time.get_ticks_msec() - _last_dialogue_closed_msec
	return elapsed >= 0 and elapsed < cooldown_ms


static func _on_dialogue_node_exiting(nid: int) -> void:
	var idx := _active_dialogue_nodes.find(nid)
	if idx >= 0:
		_active_dialogue_nodes.remove_at(idx)


static func is_any_dialogue_open() -> bool:
	if AmberDialogueBox.is_any_dialogue_open():
		return true
	for i in range(_active_dialogue_nodes.size() - 1, -1, -1):
		var obj := instance_from_id(_active_dialogue_nodes[i])
		if obj == null or not is_instance_valid(obj):
			_active_dialogue_nodes.remove_at(i)
			continue
		if obj is CanvasLayer:
			if (obj as CanvasLayer).visible:
				return true
		elif obj is CanvasItem:
			if (obj as CanvasItem).is_visible_in_tree():
				return true
		else:
			return true
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	# Town walkers, companions and speech bubbles all ask during the same frame.
	# Index legacy HUD layers on entry, but always read visibility live. A panel
	# can open or close between two input events on the very same frame.
	if not tree.node_added.is_connected(_index_dialogue_layer):
		tree.node_added.connect(_index_dialogue_layer)
		for layer in tree.root.find_children("*", "CanvasLayer", true, false):
			_index_dialogue_layer(layer)
	for node in tree.get_nodes_in_group(&"epoch_legacy_dialogue"):
		var layer := node as CanvasLayer
		if layer == null or not layer.visible:
			continue
		match layer.name:
			&"Route1InterceptUI", &"LabHUDLayer":
				var panel_name := "LabDialogueBanner" if layer.name == &"LabHUDLayer" else "InterceptDialoguePanel"
				var panel := layer.find_child(panel_name, true, false) as Control
				if is_instance_valid(panel) and panel.is_visible_in_tree():
					return true
			_:
				return true
	return false


static func _index_dialogue_layer(node: Node) -> void:
	if node is CanvasLayer and (node.name.ends_with("DialogueLayer") or node.name in [&"FlavorPropToastLayer", &"Route1InterceptUI", &"LabHUDLayer"]):
		node.add_to_group(&"epoch_legacy_dialogue")


static func make_gold_coin_icon_16() -> ImageTexture:
	## Crisp 16x16 TEXTURE_FILTER_NEAREST prehistoric Amber-Gold Coin icon for the YOUR GOLD wallet pill.
	if _cached_gold_coin_tex != null:
		return _cached_gold_coin_tex
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray = PackedStringArray([
		"0000011111100000",
		"0001122332211000",
		"0012344443222100",
		"0123443332222210",
		"0124432222122210",
		"1234322111222211",
		"1244321444222211",
		"1243221432212211",
		"1233221423412211",
		"1232221433412211",
		"1222222111122211",
		"0122222222222110",
		"0122222222221110",
		"0012222222211100",
		"0001122221111000",
		"0000011111100000",
	])
	var pal := {
		"1": Color("#5C3A12"), # deep bronze outline
		"2": Color("#D88924"), # rich antique gold
		"3": Color("#F4B63E"), # bright amber-gold
		"4": Color("#FFF0A6"), # specular coin glint
	}
	for y in range(16):
		for x in range(16):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	_cached_gold_coin_tex = ImageTexture.create_from_image(img)
	return _cached_gold_coin_tex


static func make_amber_down_caret_icon() -> ImageTexture:
	## Crisp 7x5 pixel-art downward amber continue triangle (▼) — zero missing Unicode glyph risk.
	if _cached_caret_tex != null:
		return _cached_caret_tex
	var img := Image.create(7, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray = PackedStringArray([
		"3333333",
		"1223221",
		"0122210",
		"0012100",
		"0001000",
	])
	var dk := Color("#7A4C18")
	var mid := COL_AMBER_GOLD
	var hi := COL_AMBER_BRIGHT
	for y in range(5):
		for x in range(7):
			var ch := rows[y][x]
			if ch == "1":
				img.set_pixel(x, y, dk)
			elif ch == "2":
				img.set_pixel(x, y, mid)
			elif ch == "3":
				img.set_pixel(x, y, hi)
	_cached_caret_tex = ImageTexture.create_from_image(img)
	return _cached_caret_tex


static func _draw_carved_basalt_double_frame(panel: Control, rivet_color: Color, compact_mode: bool) -> void:
	if not is_instance_valid(panel):
		return
	var w := panel.size.x
	var h := panel.size.y
	if w < 14.0 or h < 10.0:
		return
	# Top warm hammered-bronze bevel highlight & bottom dark stone undercut on outer rim
	panel.draw_line(Vector2(2.0, 1.5), Vector2(w - 2.0, 1.5), Color(1.0, 0.90, 0.64, 0.52), 1.0)
	panel.draw_line(Vector2(2.0, h - 1.5), Vector2(w - 2.0, h - 1.5), Color(0.24, 0.16, 0.08, 0.88), 1.0)
	# Crisp aged-bronze inner double border line inset inside the 2px outer border
	var inset := 3.5 if compact_mode else 4.5
	if w > inset * 2.0 + 4.0 and h > inset * 2.0 + 2.0:
		var inner_r := Rect2(Vector2(inset, inset), Vector2(w - inset * 2.0, h - inset * 2.0))
		panel.draw_rect(inner_r, Color(COL_BRONZE_BORDER.r, COL_BRONZE_BORDER.g, COL_BRONZE_BORDER.b, 0.80), false, 1.0)
		panel.draw_line(inner_r.position + Vector2(1.0, 0.5), Vector2(inner_r.end.x - 1.0, inner_r.position.y + 0.5), Color(1.0, 0.92, 0.68, 0.18), 1.0)
	# Four warm amber-gold corner rivets (#F4A236) seated in bronze sockets
	var ro := 3.5 if compact_mode else 5.0
	for rv: Vector2 in [
		Vector2(ro, ro),
		Vector2(w - ro, ro),
		Vector2(ro, h - ro),
		Vector2(w - ro, h - ro),
	]:
		if compact_mode:
			panel.draw_rect(Rect2(rv - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color("#4C3214"))
			panel.draw_rect(Rect2(rv - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), rivet_color)
			panel.draw_rect(Rect2(rv - Vector2(1.0, 1.0), Vector2(1.0, 1.0)), COL_AMBER_BRIGHT)
		else:
			panel.draw_circle(rv, 2.3, Color("#4C3214"))
			panel.draw_circle(rv, 1.45, rivet_color)
			panel.draw_rect(Rect2(rv - Vector2(0.7, 0.7), Vector2(1.0, 1.0)), COL_AMBER_BRIGHT)


static func apply_carved_basalt_dialogue_frame(
	panel: PanelContainer,
	pad_h: float = 10.0,
	pad_v: float = 8.0,
	rivet_accent: Color = COL_AMBER_GOLD
) -> Control:
	## Applies the beveled dark-basalt (#1A1B20) + aged-bronze double border (#8C6239)
	## + warm amber-gold corner rivets (#F4A236) frame matching Paleodex & Evolution Complete modals.
	if not is_instance_valid(panel):
		return null
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(COL_BASALT_PANEL.r, COL_BASALT_PANEL.g, COL_BASALT_PANEL.b, 0.97)
	sb.border_color = COL_BRONZE_BORDER
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0.0, 2.0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	panel.add_theme_stylebox_override("panel", sb)

	if not bool(panel.get_meta("_basalt_frame_bound", false)):
		panel.set_meta("_basalt_frame_bound", true)
		panel.draw.connect(MesozoicUIStyle._draw_carved_basalt_double_frame.bind(panel, rivet_accent, false))
	panel.queue_redraw()
	return panel


static func apply_carved_basalt_portrait_frame(
	p_frame: Control,
	pad_px: float = 4.0,
	rivet_accent: Color = COL_AMBER_GOLD
) -> Control:
	## Recessed obsidian-basalt portrait frame with aged-bronze double border & amber corner studs
	## rendered cleanly OVER the portrait edge via CarvedBasaltDoubleFrameTrim (matching Party & AmberBox!).
	if not is_instance_valid(p_frame):
		return null
	p_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(COL_BASALT_DEEP.r, COL_BASALT_DEEP.g, COL_BASALT_DEEP.b, 0.98)
	psb.border_color = COL_BRONZE_BORDER
	psb.anti_aliasing = false
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(2)
	psb.content_margin_left = pad_px
	psb.content_margin_right = pad_px
	psb.content_margin_top = pad_px
	psb.content_margin_bottom = pad_px
	p_frame.add_theme_stylebox_override("panel", psb)

	var existing_trim := p_frame.get_node_or_null("PortraitBasaltDoubleTrim") as Control
	if not is_instance_valid(existing_trim):
		var trim := CarvedBasaltDoubleFrameTrim.new()
		trim.name = "PortraitBasaltDoubleTrim"
		trim.rivet_color = rivet_accent
		trim.compact_mode = true
		trim.set_anchors_preset(Control.PRESET_FULL_RECT)
		trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trim.z_index = 4
		p_frame.add_child(trim)
	else:
		existing_trim.queue_redraw()
	p_frame.queue_redraw()
	return p_frame


static func apply_carved_basalt_pill(
	panel: PanelContainer,
	rivet_accent: Color = COL_AMBER_GOLD,
	pad_h: float = 9.0,
	pad_v: float = 4.5
) -> Control:
	## Beveled dark-basalt (#1A1B20) + aged-bronze 9-slice pill for overworld HUD badges (COMBO xN, Lure, Repel).
	if not is_instance_valid(panel):
		return null
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", load_paleo_tech_stylebox("recessed_slate_pill", pad_h, pad_v, pad_h, pad_v))
	if not bool(panel.get_meta("_basalt_frame_bound", false)):
		panel.set_meta("_basalt_frame_bound", true)
		panel.draw.connect(MesozoicUIStyle._draw_carved_basalt_double_frame.bind(panel, rivet_accent, true))
	panel.queue_redraw()
	return panel


static func attach_pulsing_continue_caret(
	panel: Control,
	font: Font = null,
	key_text: String = "[E]",
	font_size: int = 7,
	right_margin: float = 4.0,
	bottom_margin: float = 4.0
) -> Control:
	## Anchors a subtle bobbing/pulsing amber "[E] ▼" continue prompt cleanly in the bottom-right corner
	## of any dialogue box (PRESET_BOTTOM_RIGHT, 12px display-equivalent inset from outer edges).
	if not is_instance_valid(panel):
		return null
	var existing := panel.find_child("DialogueContinueCaret", true, false) as Control
	if is_instance_valid(existing):
		return existing
	var host := Control.new()
	host.name = "DialogueContinueCaretHost"
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.z_index = 6
	panel.add_child(host)

	var caret := PulsingDialogueCaret.new()
	caret.name = "DialogueContinueCaret"
	caret.setup_caret(get_pixel_font(font), key_text, font_size, clampf(right_margin, 2.0, 14.0), clampf(bottom_margin, 1.0, 14.0))
	host.add_child(caret)
	return caret


static func attach_modal_scrim(parent: Control, owner_node: Node, alpha: float = 0.76) -> ColorRect:
	## Adds a crisp full-rect basalt-obsidian modal scrim blocking overworld clicks
	## and suppresses overworld HUD bars cleanly for the lifetime of owner_node.
	push_modal_overlay(owner_node)
	var scrim := ColorRect.new()
	scrim.name = "MesozoicModalScrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.035, 0.038, 0.052, clampf(alpha, 0.0, 0.96))
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(scrim)
	return scrim


const PALEO_TECH_UI_DIR: String = "res://assets/ui/paleo_tech/"


static func load_paleo_tech_stylebox(
	asset_stem: String,
	pad_left: float = -1.0,
	pad_top: float = -1.0,
	pad_right: float = -1.0,
	pad_bottom: float = -1.0
) -> StyleBoxTexture:
	## Loads a reusable pixel-art 9-slice StyleBoxTexture from res://assets/ui/paleo_tech/<stem>.tres
	## (strict TEXTURE_FILTER_NEAREST PNGs with chamfered/notched corners, metallic bevels, and rivets).
	## Optional positive pad_* arguments clone and override content margins cleanly (cached per key).
	var key := "pt_%s_%.1f_%.1f_%.1f_%.1f" % [asset_stem, pad_left, pad_top, pad_right, pad_bottom]
	if _nine_slice_cache.has(key):
		return _nine_slice_cache[key] as StyleBoxTexture

	var tres_path := PALEO_TECH_UI_DIR + asset_stem + ".tres"
	var base_sb: StyleBoxTexture = null
	if ResourceLoader.exists(tres_path):
		base_sb = ResourceLoader.load(tres_path) as StyleBoxTexture
	if base_sb == null:
		var png_path := PALEO_TECH_UI_DIR + asset_stem + ".png"
		var tex := ResourceLoader.load(png_path) as Texture2D
		base_sb = StyleBoxTexture.new()
		base_sb.texture = tex
		base_sb.texture_margin_left = 10.0
		base_sb.texture_margin_top = 8.0
		base_sb.texture_margin_right = 10.0
		base_sb.texture_margin_bottom = 8.0
		base_sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		base_sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH

	var sb := base_sb.duplicate() as StyleBoxTexture
	if pad_left >= 0.0:
		sb.content_margin_left = pad_left
	if pad_top >= 0.0:
		sb.content_margin_top = pad_top
	if pad_right >= 0.0:
		sb.content_margin_right = pad_right
	if pad_bottom >= 0.0:
		sb.content_margin_bottom = pad_bottom
	_nine_slice_cache[key] = sb
	return sb


static func make_carved_bronze_outer_frame_9slice(
	pad_h: int = 9,
	pad_v: int = 8
) -> StyleBoxTexture:
	## Unified deeply beveled aged-bronze & dark-basalt 9-slice outer panel frame
	## backed directly by res://assets/ui/paleo_tech/frame_bronze_outer.png.
	return load_paleo_tech_stylebox("frame_bronze_outer", float(maxi(8, pad_h)), float(maxi(7, pad_v)), float(maxi(8, pad_h)), float(maxi(7, pad_v)))


static func make_riveted_bronze_portrait_bezel_9slice(
	pad_px: int = 4,
	highlight_gold: bool = false
) -> StyleBoxTexture:
	## Unified riveted aged-bronze square portrait bezel backed by res://assets/ui/paleo_tech/portrait_bezel_*.png.
	var p := float(maxi(2, pad_px))
	return load_paleo_tech_stylebox("portrait_bezel_amber" if highlight_gold else "portrait_bezel_bronze", p, p, p, p)


static func make_beveled_stone_plaque_9slice(
	variant: String = "normal",
	pad_h: int = 6,
	pad_top: int = 3,
	pad_bottom: int = 3
) -> StyleBoxTexture:
	## Shared res://assets/ui/paleo_tech/ 9-slice plaques for party cards, command buttons,
	## token packages, recessed status strips, header banners, and crimson leave buttons.
	var asset_name := "plaque_slate_row"
	match variant:
		"selected", "active", "lead", "pressed":
			asset_name = "plaque_amber_selected"
		"hover":
			asset_name = "plaque_slate_hover"
		"empty", "recessed":
			asset_name = "recessed_slate_pill"
		"crimson":
			asset_name = "btn_crimson_bronze"
		"crimson_focus", "crimson_pressed":
			asset_name = "btn_crimson_bronze_focus"
		"bronze_banner":
			asset_name = "header_bronze_bar"
		_:
			asset_name = "plaque_slate_row"
	return load_paleo_tech_stylebox(asset_name, float(pad_h), float(pad_top), float(pad_h), float(pad_bottom))


static func make_beveled_bronze_divider() -> VBoxContainer:
	## Crisp 2px beveled aged-bronze horizontal rule (1px warm gold highlight + 1px carved shadow groove).
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 0)
	var hi := ColorRect.new()
	hi.custom_minimum_size = Vector2(0.0, 1.0)
	hi.color = Color(0.84, 0.64, 0.34, 0.78)
	hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hi)
	var lo := ColorRect.new()
	lo.custom_minimum_size = Vector2(0.0, 1.0)
	lo.color = Color(0.08, 0.06, 0.04, 0.90)
	lo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lo)
	return vb


static func make_amber_spark4_icon(sz: int = 11) -> ImageTexture:
	## Crisp glowing 4-point amber spark star icon for the ACTIVE PARTY header.
	if _cached_spark4_tex.has(sz):
		return _cached_spark4_tex[sz] as ImageTexture
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(sz - 1) * 0.5
	var max_r := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := absf(float(x) - c)
			var dy := absf(float(y) - c)
			# Crisp 4-point concave diamond star metric
			var star_d := (dx + dy) * 0.58 + minf(dx, dy) * 0.92
			if dx + dy <= 1.2:
				img.set_pixel(x, y, Color("#FFF9D8"))
			elif star_d <= max_r * 0.44:
				img.set_pixel(x, y, Color("#FFD45E"))
			elif star_d <= max_r * 0.64 and (dx <= 1.2 or dy <= 1.2 or (dx <= 2.2 and dy <= 2.2)):
				img.set_pixel(x, y, Color("#F4A236"))
			elif star_d <= max_r * 0.78 and (dx <= 1.5 or dy <= 1.5 or (dx <= 2.6 and dy <= 2.6)):
				img.set_pixel(x, y, Color("#6C3B10"))
	# Crisp 4 ray tips
	var ci := sz / 2
	img.set_pixel(ci, 0, Color("#F4A236"))
	img.set_pixel(ci, sz - 1, Color("#F4A236"))
	img.set_pixel(0, ci, Color("#F4A236"))
	img.set_pixel(sz - 1, ci, Color("#F4A236"))
	var tex := ImageTexture.create_from_image(img)
	_cached_spark4_tex[sz] = tex
	return tex


static func make_pixel_arrow_icon(sz: int = 7) -> ImageTexture:
	## Chunky gleaming pixel-art gold selection arrow (▸) with dark outline.
	if _cached_pixel_arrow_tex.has(sz):
		return _cached_pixel_arrow_tex[sz] as ImageTexture
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: PackedStringArray = PackedStringArray([
		"0110000",
		"0131000",
		"0132100",
		"0132210",
		"0122100",
		"0121000",
		"0110000",
	])
	var pal := {
		"1": Color("#382008"),
		"2": Color("#F4A236"),
		"3": Color("#FFF5B8"),
	}
	for y in range(7):
		for x in range(7):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	var tex := ImageTexture.create_from_image(img)
	_cached_pixel_arrow_tex[sz] = tex
	return tex


static func make_mini_crest_icon(index: int, earned: bool) -> ImageTexture:
	## 7x7 carved mini Apex Crest / Trial Badge emblem for Pause Menu Trainer Summary.
	## Earned crests glow warm amber-gold; unearned slots render as recessed dark-bronze sockets.
	var key := "%d_%s" % [index % 8, "on" if earned else "off"]
	if _cached_mini_crest_tex.has(key):
		return _cached_mini_crest_tex[key] as ImageTexture

	var patterns: Array[PackedStringArray] = [
		# 0: Basalt Fang Crest
		PackedStringArray(["0011100", "0132210", "1322221", "1223221", "0122210", "0012100", "0001000"]),
		# 1: Volt Lightning Crest
		PackedStringArray(["0001110", "0013210", "0132100", "1322210", "0012100", "0121000", "0110000"]),
		# 2: Caldera Flame Crest
		PackedStringArray(["0001000", "0013100", "0132210", "1233221", "1222221", "0122210", "0011100"]),
		# 3: Mire Leaf Crest
		PackedStringArray(["0011110", "0132221", "1323221", "1232210", "0122100", "0111000", "1100000"]),
		# 4: Reef Shell Crest
		PackedStringArray(["0011100", "0133210", "1322221", "1223221", "1222221", "0122210", "0011100"]),
		# 5: Glacier Shard Crest
		PackedStringArray(["0001000", "0013100", "0132210", "1323221", "0122210", "0012100", "0001000"]),
		# 6: Sky Wing Crest
		PackedStringArray(["1100011", "1310121", "0131221", "0013210", "0012210", "0001100", "0001000"]),
		# 7: Epoch Crown Crest
		PackedStringArray(["1011101", "1313121", "1323221", "1222221", "0122210", "0133210", "0011100"]),
	]
	var rows: PackedStringArray = patterns[index % 8]
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pal_on := {
		"1": Color("#5C340E"), # deep bronze carved outline
		"2": Color("#F4A236"), # warm amber-gold crest body
		"3": Color("#FFF4B8"), # bright gold specular glint
	}
	var pal_off := {
		"1": Color("#3C2B1B"), # recessed dark bronze rim
		"2": Color("#1B1714"), # dark carved stone hollow
		"3": Color("#28211A"), # faint recessed catch-light
	}
	var pal: Dictionary = pal_on if earned else pal_off
	for y in range(7):
		for x in range(7):
			var ch := rows[y][x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch] as Color)
	var tex := ImageTexture.create_from_image(img)
	_cached_mini_crest_tex[key] = tex
	return tex


static func make_basalt_frame_9slice(
	pad_h: int = 7,
	pad_v: int = 6,
	_accent_amber: bool = false
) -> StyleBoxTexture:
	## Unified carved aged-bronze & dark-basalt 9-slice outer panel backed by res://assets/ui/paleo_tech/frame_bronze_outer.png.
	return load_paleo_tech_stylebox("frame_bronze_outer", float(maxi(7, pad_h)), float(maxi(6, pad_v)), float(maxi(7, pad_h)), float(maxi(6, pad_v)))


static func make_recessed_tray_9slice(
	pad_h: int = 5,
	pad_v: int = 4,
	_border_col: Color = COL_BRONZE_DIM
) -> StyleBoxTexture:
	## Unified recessed dark-basalt notched 9-slice tray backed by res://assets/ui/paleo_tech/plaque_slate_row.png.
	return load_paleo_tech_stylebox("plaque_slate_row", float(maxi(4, pad_h)), float(maxi(3, pad_v)), float(maxi(4, pad_h)), float(maxi(3, pad_v)))


static func style_scroll_container(scroll: ScrollContainer) -> void:
	## Applies a crisp, beveled aged-bronze & dark-basalt pixel-art 9-slice scrollbar (zero StyleBoxFlat).
	if not is_instance_valid(scroll):
		return
	var vbar := scroll.get_v_scroll_bar()
	if vbar == null:
		return
	vbar.custom_minimum_size.x = 8.0
	vbar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var track_sb := load_paleo_tech_stylebox("recessed_slate_pill", 1.0, 1.0, 1.0, 1.0)
	var grab_n := load_paleo_tech_stylebox("plaque_slate_hover", 1.0, 2.0, 1.0, 2.0)
	var grab_h := load_paleo_tech_stylebox("plaque_amber_selected", 1.0, 2.0, 1.0, 2.0)
	vbar.add_theme_stylebox_override("scroll", track_sb)
	vbar.add_theme_stylebox_override("scroll_focus", track_sb)
	vbar.add_theme_stylebox_override("grabber", grab_n)
	vbar.add_theme_stylebox_override("grabber_highlight", grab_h)
	vbar.add_theme_stylebox_override("grabber_pressed", grab_h)


static func make_chamfered_basalt_9slice(
	pad_h: int = 8,
	pad_v: int = 6,
	accent_amber: bool = false
) -> StyleBoxTexture:
	## Chamfered-corner pixel-art 9-slice StyleBoxTexture (zero sharp 90-degree dev-box corners):
	## transparent 2px corner chamfers, outer obsidian outline, aged-bronze/amber bevel trim,
	## subtle inner highlight/shadow, basalt diagonal stone weave, and 4 hammered amber corner rivets.
	var key := "chamfer_frame_%d_%d_%s" % [pad_h, pad_v, "amb" if accent_amber else "brz"]
	if _nine_slice_cache.has(key):
		return _nine_slice_cache[key] as StyleBoxTexture

	var sz := 24
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fill := Color("#1A1B20")
	var rim_mid := COL_AMBER_GOLD if accent_amber else COL_BRONZE_BORDER
	var rim_hi := COL_AMBER_BRIGHT if accent_amber else COL_BRONZE_LIGHT
	var rim_lo := Color("#7D4E1A") if accent_amber else Color("#563A1F")
	var ink := Color("#0A0B0F")
	var groove := Color("#231910")

	for y in range(sz):
		for x in range(sz):
			var dx := mini(x, sz - 1 - x)
			var dy := mini(y, sz - 1 - y)
			var md := dx + dy
			if md < 2:
				continue # 2px chamfered corner cut
			var d := mini(dx, dy)
			var is_tl := (x < sz / 2 or y < sz / 2) and not (x >= sz - 3 or y >= sz - 3)
			var c := fill
			# Subtle diagonal carved-basalt pixel weave inside
			if ((x + y) % 4) == 0:
				c = fill.lightened(0.03)
			elif ((x - y + sz) % 6) == 0:
				c = fill.darkened(0.06)

			if md == 2 or d == 0:
				c = ink
			elif md == 3 or d == 1:
				if y == 1 or x == 1 or (md == 3 and x < 6 and y < 6):
					c = rim_hi
				elif y == sz - 2 or x == sz - 2:
					c = rim_lo
				else:
					c = rim_mid
			elif md == 4 or d == 2:
				c = groove
			elif d == 3:
				c = fill.lightened(0.11) if (y == 3 or x == 3) else fill.darkened(0.22)
			elif is_tl and false:
				pass
			img.set_pixel(x, y, c)

	# Four hammered amber-gold corner rivets tucked cleanly inside chamfered corners
	for co: Vector2i in [Vector2i(3, 3), Vector2i(sz - 5, 3), Vector2i(3, sz - 5), Vector2i(sz - 5, sz - 5)]:
		img.set_pixel(co.x, co.y, COL_AMBER_BRIGHT)
		img.set_pixel(co.x + 1, co.y, COL_AMBER_GOLD)
		img.set_pixel(co.x, co.y + 1, COL_AMBER_GOLD)
		img.set_pixel(co.x + 1, co.y + 1, Color("#5A3614"))

	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 7.0
	sb.texture_margin_right = 7.0
	sb.texture_margin_top = 7.0
	sb.texture_margin_bottom = 7.0
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_nine_slice_cache[key] = sb
	return sb


## Cut crystal corners, tinted glass and a single brass lip. Preserve the
## source content margins so pointer targets and label fitting stay in sync.
static func battle_glass(bg: Color, trim: Color, px: int, top: int, bottom: int, pressed := false) -> StyleBoxTexture:
	var key := "glass_%s_%s_%d_%d_%d_%s" % [bg.to_html(),trim.to_html(),px,top,bottom,pressed]
	if _nine_slice_cache.has(key):
		return _nine_slice_cache[key]
	var sheet := Image.create(20,20,false,Image.FORMAT_RGBA8)
	var slate := bg.lerp(Color("0b1e2c"),.24)
	for y in 20:
		for x in 20:
			var dx := mini(x,19-x)
			var dy := mini(y,19-y)
			var d := mini(mini(dx,dy),dx+dy-4)
			if d < 0:continue
			var lift := 1.-float(y)/19.
			var c := slate.lerp(trim,.098*lift).darkened(.14 if pressed else .035)
			c.a = .95
			if d==0:
				c=trim.darkened(.08 if y<10 else .4)
			elif d==1:
				c=slate.lerp(trim,.29 if y<10 and not pressed else .04)
			elif dx+dy<8 and y<10:
				c=slate.lerp(trim,.49)
			sheet.set_pixel(x,y,c)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(sheet)
	sb.set_texture_margin_all(5)
	sb.content_margin_left=px
	sb.content_margin_right=px
	sb.content_margin_top=top
	sb.content_margin_bottom=bottom
	_nine_slice_cache[key]=sb
	return sb


static func make_chamfered_card_9slice(
	bg_col: Color,
	border_col: Color,
	pad_h: int = 5,
	pad_top: int = 3,
	pad_bottom: int = 3,
	recessed: bool = false
) -> StyleBoxTexture:
	## Crisp 16x16 pixel-art chamfered 9-slice StyleBoxTexture for party cards, portrait badges,
	## recessed stone sockets, and beveled buttons.
	var key := "chcard_%s_%s_%d_%d_%d_%s" % [
		bg_col.to_html(true), border_col.to_html(true), pad_h, pad_top, pad_bottom, "rec" if recessed else "std"
	]
	if _nine_slice_cache.has(key):
		return _nine_slice_cache[key] as StyleBoxTexture

	var sz := 16
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bd_hi := border_col.darkened(0.20) if recessed else border_col.lightened(0.22)
	var bd_lo := border_col.lightened(0.08) if recessed else border_col.darkened(0.28)
	var in_hi := bg_col.darkened(0.28) if recessed else bg_col.lightened(0.14)
	var in_lo := bg_col.lightened(0.08) if recessed else bg_col.darkened(0.24)

	for y in range(sz):
		for x in range(sz):
			var dx := mini(x, sz - 1 - x)
			var dy := mini(y, sz - 1 - y)
			var md := dx + dy
			if md == 0:
				continue # 1px chamfered corner cut
			var d := mini(dx, dy)
			var c := bg_col
			if ((x + y) % 4) == 0:
				c = bg_col.lightened(0.025)
			if md == 1 or d == 0:
				if y == 0 or x == 0:
					c = bd_hi
				elif y == sz - 1 or x == sz - 1:
					c = bd_lo
				else:
					c = border_col
			elif d == 1:
				if y == 1 or x == 1:
					c = in_hi
				elif y == sz - 2 or x == sz - 2:
					c = in_lo
			img.set_pixel(x, y, c)

	var tex := ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 4.0
	sb.texture_margin_right = 4.0
	sb.texture_margin_top = 4.0
	sb.texture_margin_bottom = 4.0
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_top)
	sb.content_margin_bottom = float(pad_bottom)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_nine_slice_cache[key] = sb
	return sb


static func make_parchment_card_9slice(
	pad_h: int = 7,
	pad_v: int = 5,
	highlight_ready: bool = false
) -> StyleBoxTexture:
	## Pinned warm parchment bounty card on carved basalt (Research Board).
	var key := "parch_%d_%d_%s" % [pad_h, pad_v, "ready" if highlight_ready else "std"]
	if _nine_slice_cache.has(key):
		return _nine_slice_cache[key] as StyleBoxTexture

	var bg := Color("#F4E7C8") if highlight_ready else COL_PARCHMENT_BG
	var border := COL_AMBER_GOLD if highlight_ready else COL_PARCHMENT_BORDER
	var hi := Color("#FFF7E4") if highlight_ready else Color("#F6EDD6")
	var sh := COL_PARCHMENT_SHADOW
	var tex := _build_parchment_9slice_texture(20, bg, border, hi, sh)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 6.0
	sb.texture_margin_right = 6.0
	sb.texture_margin_top = 6.0
	sb.texture_margin_bottom = 6.0
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	_nine_slice_cache[key] = sb
	return sb


static func make_flat_style(
	bg: Color,
	border: Color,
	bw: int = 1,
	rad: int = 2,
	pad_h: int = 5,
	pad_v: int = 3
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	return sb


static func style_bronze_button(
	btn: Button,
	font: Font = null,
	font_size: int = 7,
	active: bool = false,
	danger: bool = false
) -> void:
	if btn == null:
		return
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var f := get_pixel_font(font)
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", font_size)
	if danger:
		btn.add_theme_stylebox_override("normal", load_paleo_tech_stylebox("btn_crimson_bronze", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("hover", load_paleo_tech_stylebox("btn_crimson_bronze_focus", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("focus", load_paleo_tech_stylebox("btn_crimson_bronze_focus", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("pressed", load_paleo_tech_stylebox("btn_crimson_bronze", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("disabled", load_paleo_tech_stylebox("recessed_slate_pill", 10.0, 3.0, 10.0, 3.0))
	elif active:
		btn.add_theme_stylebox_override("normal", load_paleo_tech_stylebox("plaque_amber_selected", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("hover", load_paleo_tech_stylebox("plaque_amber_selected", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("focus", load_paleo_tech_stylebox("plaque_amber_selected", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("pressed", load_paleo_tech_stylebox("plaque_amber_selected", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("disabled", load_paleo_tech_stylebox("recessed_slate_pill", 10.0, 3.0, 10.0, 3.0))
	else:
		btn.add_theme_stylebox_override("normal", load_paleo_tech_stylebox("plaque_slate_row", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("hover", load_paleo_tech_stylebox("plaque_slate_hover", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("focus", load_paleo_tech_stylebox("plaque_amber_selected", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("pressed", load_paleo_tech_stylebox("plaque_amber_selected", 10.0, 3.0, 10.0, 3.0))
		btn.add_theme_stylebox_override("disabled", load_paleo_tech_stylebox("recessed_slate_pill", 10.0, 3.0, 10.0, 3.0))
	btn.add_theme_color_override("font_color", COL_AMBER_BRIGHT if active else COL_CREAM_TEXT)
	btn.add_theme_color_override("font_hover_color", COL_AMBER_BRIGHT)
	btn.add_theme_color_override("font_focus_color", COL_AMBER_BRIGHT)
	btn.add_theme_color_override("font_disabled_color", Color("#736B5E"))


static func style_label(lbl: Label, font_size: int = 7, col: Color = COL_CREAM_TEXT, font: Font = null) -> void:
	if lbl == null:
		return
	var f := get_pixel_font(font)
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)


static func make_era_badge(era_tag: String, font: Font = null) -> PanelContainer:
	var clean := era_tag.strip_edges()
	if clean.is_empty():
		clean = "Triassic"
	var col: Color = ERA_COLORS.get(clean, COL_AMBER_GOLD) as Color
	var pill := PanelContainer.new()
	pill.name = "EraBadgePill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", make_flat_style(col.darkened(0.68), col, 1, 2, 4, 1))
	var lbl := Label.new()
	lbl.text = clean.to_upper()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_label(lbl, 5, col.lightened(0.32), font)
	pill.add_child(lbl)
	return pill


static func make_fusion_variant_badge(member: Dictionary, font: Font = null, compact: bool = false) -> PanelContainer:
	## Builds a crisp carved-amber / crimson / cyan pill showing Fusion & Dual-Variant (BADASS / REF) status.
	## Returns null if creature is not fused.
	if not bool(member.get("is_fused", false)):
		return null
	var raw_var := str(member.get("fusion_sprite_variant", "")).strip_edges().to_lower()
	var is_ref := raw_var == "reference" or raw_var == "ref"
	var is_imported := raw_var == "imported" or raw_var == "custom"
	var col := Color("#54C4F0") if is_ref else (Color("#C282FF") if is_imported else COL_AMBER_GOLD)
	var text_str := ""
	if compact:
		text_str = "REF" if is_ref else ("IMP" if is_imported else "BDS")
	else:
		text_str = "FUSED • REF" if is_ref else ("FUSED • IF" if is_imported else "FUSED • BADASS")
	var pill := PanelContainer.new()
	pill.name = "FusionVariantBadge"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", make_flat_style(col.darkened(0.72), col, 1, 2, 3 if compact else 4, 0 if compact else 1))
	var lbl := Label.new()
	lbl.text = text_str
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_label(lbl, 4 if compact else 5, col.lightened(0.36), font)
	pill.add_child(lbl)
	return pill


static func _build_9slice_texture(
	sz: int,
	fill_col: Color,
	border_col: Color,
	bevel_hi: Color,
	bevel_lo: Color,
	corner_gems: bool,
	stone_grain: bool
) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var c := fill_col
			if stone_grain and ((x * 7 + y * 13) % 19 == 0):
				c = fill_col.lightened(0.05)
			elif stone_grain and ((x * 11 + y * 5) % 23 == 0):
				c = fill_col.darkened(0.08)
			# Outer dark stone bevel
			if x == 0 or y == 0 or x == sz - 1 or y == sz - 1:
				c = bevel_lo
			# Aged bronze primary border (1px)
			elif x == 1 or y == 1 or x == sz - 2 or y == sz - 2:
				c = bevel_hi if (y == 1 or x == 1) else border_col
			# Inner shadow groove (2px)
			elif x == 2 or y == 2 or x == sz - 3 or y == sz - 3:
				c = border_col.darkened(0.45) if (y == 2 or x == 2) else bevel_lo
			# Inner subtle hairline bevel (3px)
			elif x == 3 or y == 3 or x == sz - 4 or y == sz - 4:
				c = fill_col.lightened(0.10) if (y == 3 or x == 3) else fill_col.darkened(0.18)
			img.set_pixel(x, y, c)

	if corner_gems:
		# Four recessed bronze corner reliefs with glowing amber studs
		var corners: Array[Vector2i] = [
			Vector2i(2, 2),
			Vector2i(sz - 5, 2),
			Vector2i(2, sz - 5),
			Vector2i(sz - 5, sz - 5),
		]
		for co: Vector2i in corners:
			for dy in range(3):
				for dx in range(3):
					var px: int = co.x + dx
					var py: int = co.y + dy
					if dx == 1 and dy == 1:
						img.set_pixel(px, py, COL_AMBER_GOLD)
					elif (dx == 0 and dy == 0):
						img.set_pixel(px, py, COL_AMBER_BRIGHT)
					else:
						img.set_pixel(px, py, border_col)
	return ImageTexture.create_from_image(img)


static func _build_parchment_9slice_texture(
	sz: int,
	bg_col: Color,
	border_col: Color,
	hi_col: Color,
	sh_col: Color
) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var c := bg_col
			if (x * 5 + y * 9) % 17 == 0:
				c = bg_col.darkened(0.03)
			if x == 0 or y == 0 or x == sz - 1 or y == sz - 1:
				c = border_col
			elif x == 1 or y == 1:
				c = hi_col
			elif x == sz - 2 or y == sz - 2:
				c = sh_col
			img.set_pixel(x, y, c)
	# Four tiny aged-bronze tack pinheads in the corners of the parchment sheet!
	var pins: Array[Vector2i] = [Vector2i(3, 3), Vector2i(sz - 4, 3), Vector2i(3, sz - 4), Vector2i(sz - 4, sz - 4)]
	for pin: Vector2i in pins:
		img.set_pixel(pin.x, pin.y, COL_AMBER_BRIGHT)
		img.set_pixel(pin.x + 1, pin.y, COL_BRONZE_BORDER)
		img.set_pixel(pin.x, pin.y + 1, COL_BRONZE_BORDER)
		img.set_pixel(pin.x + 1, pin.y + 1, Color("#3A2512"))
	return ImageTexture.create_from_image(img)


class BasaltCornerOverlay extends Control:
	## Optional non-blocking decorative carved-bronze corner brackets & top fossil stud strip.
	var accent_color: Color = COL_AMBER_GOLD

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 24.0 or h < 24.0:
			return
		var b := COL_BRONZE_LIGHT
		var g := accent_color
		# Crisp L-shaped aged bronze corner reliefs
		for corner in [
			[Vector2(2, 2), Vector2(10, 2), Vector2(2, 10)],
			[Vector2(w - 2, 2), Vector2(w - 10, 2), Vector2(w - 2, 10)],
			[Vector2(2, h - 2), Vector2(10, h - 2), Vector2(2, h - 10)],
			[Vector2(w - 2, h - 2), Vector2(w - 10, h - 2), Vector2(w - 2, h - 10)],
		]:
			draw_line(corner[0], corner[1], b, 1.0)
			draw_line(corner[0], corner[2], b, 1.0)
		# Four warm amber corner gems
		for pt in [Vector2(4, 4), Vector2(w - 4, 4), Vector2(4, h - 4), Vector2(w - 4, h - 4)]:
			draw_rect(Rect2(pt - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), g)
			draw_rect(Rect2(pt - Vector2(1.0, 1.0), Vector2(1.0, 1.0)), COL_AMBER_BRIGHT)


class CarvedBasaltDoubleFrameTrim extends Control:
	## Crisp carved-basalt double bronze border + top bevel sheen + 4 warm amber-gold corner rivets.
	var rivet_color: Color = COL_AMBER_GOLD
	var compact_mode: bool = false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 14.0 or h < 12.0:
			return
		# Top warm hammered-bronze bevel highlight & bottom dark stone undercut on outer rim
		draw_line(Vector2(2.0, 1.0), Vector2(w - 2.0, 1.0), Color(1.0, 0.90, 0.64, 0.45), 1.0)
		draw_line(Vector2(2.0, h - 1.0), Vector2(w - 2.0, h - 1.0), Color(0.24, 0.16, 0.08, 0.85), 1.0)
		# Inner carved aged-bronze double border line
		var inset := 3.0 if compact_mode else 4.0
		if w > inset * 2.0 + 4.0 and h > inset * 2.0 + 4.0:
			var inner_r := Rect2(Vector2(inset, inset), Vector2(w - inset * 2.0, h - inset * 2.0))
			draw_rect(inner_r, Color(COL_BRONZE_BORDER.r, COL_BRONZE_BORDER.g, COL_BRONZE_BORDER.b, 0.72), false, 1.0)
			draw_line(inner_r.position + Vector2(1.0, 0.5), Vector2(inner_r.end.x - 1.0, inner_r.position.y + 0.5), Color(1.0, 0.92, 0.68, 0.16), 1.0)
		# Four warm amber-gold corner rivets (#F4A236) seated in bronze sockets
		var ro := 3.0 if compact_mode else 6.0
		var r_outer := 1.4 if compact_mode else 2.2
		var r_inner := 0.9 if compact_mode else 1.4
		for rv: Vector2 in [
			Vector2(ro, ro),
			Vector2(w - ro, ro),
			Vector2(ro, h - ro),
			Vector2(w - ro, h - ro),
		]:
			if compact_mode:
				draw_rect(Rect2(rv - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), Color("#4C3214"))
				draw_rect(Rect2(rv - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), rivet_color)
				draw_rect(Rect2(rv - Vector2(0.8, 0.8), Vector2(0.8, 0.8)), COL_AMBER_BRIGHT)
			else:
				draw_circle(rv, r_outer, Color("#4C3214"))
				draw_circle(rv, r_inner, rivet_color)
				draw_rect(Rect2(rv - Vector2(0.7, 0.7), Vector2(1.0, 1.0)), COL_AMBER_BRIGHT)


class PulsingDialogueCaret extends HBoxContainer:
	## Subtle pulsing amber "[E] ▼" continue caret anchored in the bottom-right corner of DialogueBox.
	var _t: float = 0.0
	var _base_bottom: float = -6.0
	var _caret_icon: TextureRect = null

	func setup_caret(font: Font, key_text: String, font_size: int, right_margin: float, bottom_margin: float) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		alignment = BoxContainer.ALIGNMENT_END
		add_theme_constant_override("separation", 3)
		set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
		grow_vertical = Control.GROW_DIRECTION_BEGIN
		offset_left = -(right_margin + 36.0)
		offset_right = -right_margin
		offset_top = -(bottom_margin + 11.0)
		offset_bottom = -bottom_margin
		_base_bottom = -bottom_margin
		visible = false

		var lbl := Label.new()
		lbl.name = "ContinueKeyLabel"
		lbl.text = key_text
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if font != null:
			lbl.add_theme_font_override("font", font)
		lbl.add_theme_font_size_override("font_size", font_size)
		lbl.add_theme_color_override("font_color", COL_AMBER_BRIGHT)
		lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.03, 0.05, 0.96))
		lbl.add_theme_constant_override("shadow_offset_x", 1)
		lbl.add_theme_constant_override("shadow_offset_y", 1)
		add_child(lbl)

		_caret_icon = TextureRect.new()
		_caret_icon.name = "ContinueTriangleIcon"
		_caret_icon.texture = MesozoicUIStyle.make_amber_down_caret_icon()
		_caret_icon.custom_minimum_size = Vector2(7.0, 7.0)
		_caret_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_caret_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_caret_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_caret_icon)

	func _process(delta: float) -> void:
		if not visible:
			return
		_t += delta
		var wave := 0.5 + 0.5 * sin(_t * 5.2)
		modulate.a = lerpf(0.70, 1.0, wave)
		var bob := sin(_t * 5.2) * 1.4
		offset_bottom = _base_bottom + bob
		offset_top = _base_bottom - 11.0 + bob
