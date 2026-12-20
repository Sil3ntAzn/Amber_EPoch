class_name TripleBossIntroCutIn
extends CanvasLayer

## Dramatic Carved-Bronze & Dark-Basalt 3-Head Boss Intro Cut-In
## (res://ui/TripleBossIntroCutIn.tscn / res://ui/triple_boss_intro_cut_in.gd)
##
## Gen 5 BW2-inspired full-width horizontal slash cut-in for all 10 Triple Fusion Bosses:
##   - Beat 1 (0.00s - 0.65s): Darken arena (#0E0D0C @ 0.75a), slide in 3 diagonal
##     carved-bronze portrait strips (Left / Center / Right heads) tinted with each head's
##     elemental accent color + staggered triple-cry harmonic layer.
##   - Beat 2 (0.65s - 1.10s): Snap 3 strips inward with 1-frame white-gold pixel flash
##     (#FFBE3B), heavy bass-drop SFX, 0.0s-attack boss BGM downbeat, revealing full
##     Triple Fusion boss sprite zoomed 1.25x inside a dark-basalt banner framed by
##     carved aged-bronze 9-slice rivets.
##   - Beat 3 (1.10s - 1.95s): Stamp bold pixel nameplate, prehistoric epithet, and
##     3-4 elemental type pills across the lower bronze ribbon, then exit cleanly as
##     BossHeadHUD drops in from the top.
##   - Cleanly skippable on `ui_accept` after 0.60s with zero orphaned tweens.
##   - Strictly enforces TEXTURE_FILTER_NEAREST and 0 StyleBoxFlat.

signal beat_changed(beat_index: int, boss_id: String)
signal cutin_skipped(boss_id: String)
signal cutin_finished(boss_id: String)

const INTROS_JSON_PATH: String = "res://data/triple_boss_intros.json"
const LOGICAL_W: float = 384.0
const LOGICAL_H: float = 240.0

const BEAT1_END_SEC: float = 0.65
const BEAT2_IMPACT_SEC: float = 0.76
const BEAT2_END_SEC: float = 1.10
const BEAT3_HOLD_END_SEC: float = 1.82
const TOTAL_DURATION_SEC: float = 1.96
const SKIP_UNLOCK_SEC: float = 0.60

static var _intro_cache: Dictionary = {}
static var _intro_alias_map: Dictionary = {}
static var _intro_loaded: bool = false

var _root: Control = null
var _scrim: ColorRect = null
var _rails_overlay: _BronzeSlashRailsOverlay = null
var _split_container: Node2D = null
var _split_strips: Array[_DiagonalBronzeStrip] = []
var _banner_holder: Control = null
var _banner_frame: PanelContainer = null
var _banner_backdrop: _TriColorSlashBackdrop = null
var _boss_sprite_wrap: Control = null
var _boss_sprite_glow: TextureRect = null
var _boss_sprite_rect: TextureRect = null
var _ribbon_wrap: Control = null
var _ribbon_panel: PanelContainer = null
var _name_lbl: Label = null
var _epithet_lbl: Label = null
var _type_pills_row: HBoxContainer = null
var _flash_overlay: _ConvergenceFlashOverlay = null
var _skip_pill: PanelContainer = null
var _skip_lbl: Label = null

var _font: Font = null
var _title_font: Font = null
var _active_tweens: Array[Tween] = []
var _is_playing: bool = false
var _is_finished: bool = false
var _skip_requested: bool = false
var _bgm_started: bool = false
var _start_usec: int = 0
var _elapsed_s: float = 0.0
var _current_boss_id: String = ""
var _current_beat: int = 0
var _current_spec: Dictionary = {}


static func _ensure_registry_loaded() -> void:
	if _intro_loaded and not _intro_cache.is_empty():
		return
	_intro_cache.clear()
	_intro_alias_map.clear()
	_intro_loaded = true
	if not FileAccess.file_exists(INTROS_JSON_PATH):
		return
	var raw := FileAccess.get_file_as_string(INTROS_JSON_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var bosses_v: Variant = (parsed as Dictionary).get("bosses", {})
	if not (bosses_v is Dictionary):
		return
	for raw_key in (bosses_v as Dictionary).keys():
		var k := str(raw_key).strip_edges().to_lower()
		var entry_v: Variant = (bosses_v as Dictionary)[raw_key]
		if not (entry_v is Dictionary):
			continue
		var entry := (entry_v as Dictionary).duplicate(true)
		entry["boss_id"] = k
		_intro_cache[k] = entry
		_intro_alias_map[k] = k
		var canonical := str(entry.get("canonical_id", k)).strip_edges().to_lower()
		if not canonical.is_empty():
			_intro_alias_map[canonical] = k
		var aliases_v: Variant = entry.get("aliases", [])
		if aliases_v is Array:
			for al in (aliases_v as Array):
				var ak := str(al).strip_edges().to_lower()
				if not ak.is_empty():
					_intro_alias_map[ak] = k


static func get_all_boss_ids() -> Array[String]:
	_ensure_registry_loaded()
	var out: Array[String] = []
	for k in _intro_cache.keys():
		out.append(str(k))
	return out


static func resolve_boss_intro_key(raw_boss_id: String) -> String:
	_ensure_registry_loaded()
	var k := raw_boss_id.strip_edges().to_lower()
	if _intro_alias_map.has(k):
		return str(_intro_alias_map[k])
	var tc := TriCoreRegistry.resolve_triple_fusion_id(k)
	if not tc.is_empty() and _intro_alias_map.has(tc):
		return str(_intro_alias_map[tc])
	return ""


static func has_boss_intro(raw_boss_id: String) -> bool:
	return not resolve_boss_intro_key(raw_boss_id).is_empty()


static func get_boss_intro_spec(raw_boss_id: String) -> Dictionary:
	_ensure_registry_loaded()
	var key := resolve_boss_intro_key(raw_boss_id)
	if key.is_empty() or not _intro_cache.has(key):
		return {}
	return (_intro_cache[key] as Dictionary).duplicate(true)


func _ready() -> void:
	layer = 62
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = MesozoicUIStyle.get_pixel_font()
	_title_font = MesozoicUIStyle.get_title_font(_font)
	_build_ui()
	visible = false


func _exit_tree() -> void:
	kill_all_tweens()


func _get_live_elapsed_sec() -> float:
	if _start_usec <= 0:
		return _elapsed_s
	return float(Time.get_ticks_usec() - _start_usec) / 1000000.0


func _process(_delta: float) -> void:
	if not _is_playing:
		return
	_elapsed_s = _get_live_elapsed_sec()
	if is_instance_valid(_rails_overlay):
		_rails_overlay.anim_time = _elapsed_s
		_rails_overlay.queue_redraw()
	if is_instance_valid(_banner_backdrop) and _banner_backdrop.visible:
		_banner_backdrop.anim_time = _elapsed_s
		_banner_backdrop.queue_redraw()
	if is_instance_valid(_skip_pill) and not _skip_pill.visible and _elapsed_s >= SKIP_UNLOCK_SEC:
		_skip_pill.visible = true
		_skip_pill.modulate.a = 0.0
		var tw := _make_tween()
		tw.tween_property(_skip_pill, "modulate:a", 0.92, 0.12)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_playing or _is_finished:
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		request_skip()


func request_skip() -> bool:
	## Cleanly skips the cut-in once 0.60s has elapsed (blocks accidental skips during Beat 1 open).
	if not _is_playing or _is_finished:
		return false
	_elapsed_s = _get_live_elapsed_sec()
	if _elapsed_s < SKIP_UNLOCK_SEC:
		return false
	if _skip_requested:
		return true
	_skip_requested = true
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.0, -3.5)
	_ensure_boss_bgm_started()
	cutin_skipped.emit(_current_boss_id)
	return true


func is_playing() -> bool:
	return _is_playing


func get_active_tween_count() -> int:
	var alive := 0
	for tw in _active_tweens:
		if is_instance_valid(tw) and tw.is_running():
			alive += 1
	return alive


func kill_all_tweens() -> void:
	for tw in _active_tweens:
		if is_instance_valid(tw):
			tw.kill()
	_active_tweens.clear()


func _make_tween() -> Tween:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_active_tweens.append(tw)
	return tw


func _ensure_boss_bgm_started() -> void:
	if _bgm_started:
		return
	_bgm_started = true
	if AudioManager != null and AudioManager.has_method("play_triple_boss_bgm"):
		AudioManager.play_triple_boss_bgm(_current_boss_id, 0.0)


func _build_ui() -> void:
	if is_instance_valid(_root):
		return

	_root = Control.new()
	_root.name = "TripleBossCutInRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)

	# 1. Darken arena scrim (#0E0D0C at 0.75 alpha)
	_scrim = ColorRect.new()
	_scrim.name = "ArenaDarkenScrim"
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.055, 0.051, 0.047, 0.75) # #0E0D0C @ 0.75 alpha
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_scrim)

	# 2. Top & Bottom Carved-Bronze Horizontal Slash Rails
	_rails_overlay = _BronzeSlashRailsOverlay.new()
	_rails_overlay.name = "BronzeSlashRails"
	_rails_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rails_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rails_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rails_overlay.font = _title_font
	_root.add_child(_rails_overlay)

	# 3. Beat 1: 3 Diagonal Carved-Bronze Portrait Strips (Left / Center / Right)
	_split_container = Node2D.new()
	_split_container.name = "TriHeadSplitContainer"
	_split_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_split_container)

	_split_strips.clear()
	var slot_centers: Array[Vector2] = [Vector2(70.0, 120.0), Vector2(192.0, 120.0), Vector2(314.0, 120.0)]
	var slot_tags: Array[String] = ["LEFT CORE", "APEX CORE", "RIGHT CORE"]
	for i in range(3):
		var strip := _DiagonalBronzeStrip.new()
		strip.name = "DiagonalBronzeStrip_%d" % i
		strip.base_center = slot_centers[i]
		strip.position = slot_centers[i]
		strip.slot_tag = slot_tags[i]
		strip.font = _font
		strip.title_font = _title_font
		strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_split_container.add_child(strip)
		_split_strips.append(strip)

	# 4. Beat 2 & 3: Full-Width Carved-Bronze & Dark-Basalt Center Banner
	_banner_holder = Control.new()
	_banner_holder.name = "ConvergenceBannerHolder"
	_banner_holder.position = Vector2(12.0, 22.0)
	_banner_holder.size = Vector2(360.0, 196.0)
	_banner_holder.pivot_offset = Vector2(180.0, 98.0)
	_banner_holder.visible = false
	_banner_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_holder.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_banner_holder)

	_banner_frame = PanelContainer.new()
	_banner_frame.name = "CarvedBronzeBannerFrame"
	_banner_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_banner_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 6.0, 6.0, 6.0, 6.0))
	_banner_holder.add_child(_banner_frame)

	var inner_stage := Control.new()
	inner_stage.name = "BannerInnerStage"
	inner_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner_stage.clip_contents = true
	inner_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_banner_frame.add_child(inner_stage)

	_banner_backdrop = _TriColorSlashBackdrop.new()
	_banner_backdrop.name = "TriColorSpeedlineBackdrop"
	_banner_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	inner_stage.add_child(_banner_backdrop)

	# Centered full Triple Fusion boss sprite zoomed 1.25x (framed cleanly above the Beat 3 bronze ribbon)
	_boss_sprite_wrap = Control.new()
	_boss_sprite_wrap.name = "BossSpriteStage"
	_boss_sprite_wrap.position = Vector2(114.0, -2.0)
	_boss_sprite_wrap.size = Vector2(120.0, 108.0)
	_boss_sprite_wrap.pivot_offset = Vector2(60.0, 54.0)
	_boss_sprite_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_sprite_wrap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	inner_stage.add_child(_boss_sprite_wrap)

	_boss_sprite_glow = TextureRect.new()
	_boss_sprite_glow.name = "BossSpriteSilhouetteGlow"
	_boss_sprite_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_sprite_glow.offset_left = 2.0
	_boss_sprite_glow.offset_top = 2.0
	_boss_sprite_glow.offset_right = 2.0
	_boss_sprite_glow.offset_bottom = 2.0
	_boss_sprite_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_sprite_glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boss_sprite_glow.modulate = Color(1.0, 0.78, 0.25, 0.50)
	_boss_sprite_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_sprite_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_boss_sprite_wrap.add_child(_boss_sprite_glow)

	_boss_sprite_rect = TextureRect.new()
	_boss_sprite_rect.name = "BossSpritePortrait"
	_boss_sprite_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boss_sprite_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_boss_sprite_wrap.add_child(_boss_sprite_rect)

	# Beat 3: Lower Carved-Bronze Title & Epithet Ribbon
	_ribbon_wrap = Control.new()
	_ribbon_wrap.name = "LowerBronzeRibbonWrap"
	_ribbon_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_ribbon_wrap.offset_left = 4.0
	_ribbon_wrap.offset_right = -4.0
	_ribbon_wrap.offset_top = -68.0
	_ribbon_wrap.offset_bottom = -3.0
	_ribbon_wrap.pivot_offset = Vector2(170.0, 32.0)
	_ribbon_wrap.visible = false
	_ribbon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon_wrap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	inner_stage.add_child(_ribbon_wrap)

	_ribbon_panel = PanelContainer.new()
	_ribbon_panel.name = "LowerBronzeRibbon"
	_ribbon_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ribbon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ribbon_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("header_bronze_bar", 8.0, 4.0, 8.0, 4.0))
	_ribbon_wrap.add_child(_ribbon_panel)

	var rib_vb := VBoxContainer.new()
	rib_vb.name = "RibbonVBox"
	rib_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	rib_vb.add_theme_constant_override("separation", 2)
	rib_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ribbon_panel.add_child(rib_vb)

	var title_row := HBoxContainer.new()
	title_row.name = "BossTitleRow"
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 6)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rib_vb.add_child(title_row)

	var spark_l := TextureRect.new()
	spark_l.name = "TitleSparkLeft"
	spark_l.texture = MesozoicUIStyle.make_amber_spark4_icon(11)
	spark_l.custom_minimum_size = Vector2(11.0, 11.0)
	spark_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark_l.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark_l.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark_l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spark_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(spark_l)

	_name_lbl = Label.new()
	_name_lbl.name = "BossNameplateLabel"
	_name_lbl.text = "ZEKYUSHIRAM"
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(_name_lbl, 11, Color("#FFF5CC"), true)
	title_row.add_child(_name_lbl)

	var spark_r := TextureRect.new()
	spark_r.name = "TitleSparkRight"
	spark_r.texture = MesozoicUIStyle.make_amber_spark4_icon(11)
	spark_r.custom_minimum_size = Vector2(11.0, 11.0)
	spark_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark_r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spark_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(spark_r)

	_epithet_lbl = Label.new()
	_epithet_lbl.name = "BossEpithetLabel"
	_epithet_lbl.text = "◆ THE ORIGINAL DRAGON ◆"
	_epithet_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_epithet_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_epithet_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(_epithet_lbl, 6, Color("#FFBE3B"), true)
	rib_vb.add_child(_epithet_lbl)

	_type_pills_row = HBoxContainer.new()
	_type_pills_row.name = "BossTypePillsRow"
	_type_pills_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_type_pills_row.add_theme_constant_override("separation", 4)
	_type_pills_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rib_vb.add_child(_type_pills_row)

	# 5. Beat 2 Convergence 1-Frame White-Gold Flash Overlay (#FFBE3B)
	_flash_overlay = _ConvergenceFlashOverlay.new()
	_flash_overlay.name = "ConvergenceGoldFlash"
	_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_overlay.visible = false
	_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_flash_overlay)

	# 6. Bottom-Right Skip Prompt Pill (unlocks at 0.60s)
	_skip_pill = PanelContainer.new()
	_skip_pill.name = "SkipPromptPill"
	_skip_pill.anchor_left = 1.0
	_skip_pill.anchor_top = 1.0
	_skip_pill.anchor_right = 1.0
	_skip_pill.anchor_bottom = 1.0
	_skip_pill.offset_left = -82.0
	_skip_pill.offset_top = -17.0
	_skip_pill.offset_right = -6.0
	_skip_pill.offset_bottom = -4.0
	_skip_pill.visible = false
	_skip_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_skip_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0))
	_root.add_child(_skip_pill)

	_skip_lbl = Label.new()
	_skip_lbl.name = "SkipPromptLabel"
	_skip_lbl.text = "[E / ENTER] SKIP"
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_lbl(_skip_lbl, 5, Color("#E4D8BE"), false)
	_skip_pill.add_child(_skip_lbl)


func _apply_lbl(lbl: Label, px_size: int, col: Color, use_title_font: bool) -> void:
	var f: Font = _title_font if use_title_font else _font
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", px_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color("#100E0C"))
	lbl.add_theme_constant_override("outline_size", 2 if px_size >= 8 else 1)
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _resolve_boss_texture(spec: Dictionary) -> Texture2D:
	var sp_path := str(spec.get("boss_sprite_path", "")).strip_edges()
	if not sp_path.is_empty() and ResourceLoader.exists(sp_path):
		var tex := ResourceLoader.load(sp_path) as Texture2D
		if tex != null:
			return tex
	var canonical := str(spec.get("canonical_id", spec.get("boss_id", ""))).strip_edges().to_lower()
	var meta := TriCoreRegistry.get_triple_boss_meta(canonical)
	var m_path := str(meta.get("sprite_path", "")).strip_edges()
	if not m_path.is_empty() and ResourceLoader.exists(m_path):
		var m_tex := ResourceLoader.load(m_path) as Texture2D
		if m_tex != null:
			return m_tex
	return BW2SpriteAtlas.get_species_texture(canonical)


func _configure_for_boss(boss_id: String) -> Dictionary:
	_build_ui()
	var spec := get_boss_intro_spec(boss_id)
	if spec.is_empty():
		var fallback_key := resolve_boss_intro_key("zekyushiram")
		spec = get_boss_intro_spec(fallback_key)
	_current_spec = spec
	_current_boss_id = str(spec.get("boss_id", boss_id)).strip_edges().to_lower()

	var palette: Array[Color] = []
	var raw_pal: Variant = spec.get("trim_palette", ["#3388FF", "#63E2FF", "#FF5A1F"])
	if raw_pal is Array:
		for hex in (raw_pal as Array):
			palette.append(Color(str(hex)))
	while palette.size() < 3:
		palette.append(Color("#F4A236"))

	var head_sp: Array[String] = []
	var raw_hsp: Variant = spec.get("head_species", [])
	if raw_hsp is Array:
		for hs in (raw_hsp as Array):
			head_sp.append(str(hs).strip_edges().to_lower())
	var head_lbls: Array[String] = []
	var raw_hlbl: Variant = spec.get("head_labels", [])
	if raw_hlbl is Array:
		for hl in (raw_hlbl as Array):
			head_lbls.append(str(hl).to_upper())

	if is_instance_valid(_rails_overlay):
		_rails_overlay.palette = palette
		_rails_overlay.header_text = "✦ TRI-CORE APEX CONVERGENCE ✦"
		_rails_overlay.queue_redraw()

	for i in range(mini(3, _split_strips.size())):
		var sp_id := head_sp[i] if i < head_sp.size() else "kindlony"
		var h_name := head_lbls[i] if i < head_lbls.size() else sp_id.to_upper()
		var tex := BW2SpriteAtlas.get_species_texture(sp_id)
		_split_strips[i].configure(h_name, palette[i], tex)

	if is_instance_valid(_banner_backdrop):
		_banner_backdrop.palette = palette
		_banner_backdrop.queue_redraw()

	var boss_tex := _resolve_boss_texture(spec)
	if is_instance_valid(_boss_sprite_rect):
		_boss_sprite_rect.texture = boss_tex
	if is_instance_valid(_boss_sprite_glow):
		_boss_sprite_glow.texture = boss_tex
		_boss_sprite_glow.modulate = Color(palette[1].r, palette[1].g, palette[1].b, 0.45)

	if is_instance_valid(_name_lbl):
		_name_lbl.text = str(spec.get("boss_name", "TRIPLE APEX")).to_upper()
	if is_instance_valid(_epithet_lbl):
		_epithet_lbl.text = "◆ %s ◆" % str(spec.get("epithet", "ANCIENT SOVEREIGN")).to_upper()

	# Rebuild 3-4 elemental type pills using 9-slice chamfered paleo-tech badges (0 StyleBoxFlat!)
	if is_instance_valid(_type_pills_row):
		for ch in _type_pills_row.get_children():
			ch.queue_free()
		var types_v: Variant = spec.get("types", ["Dragon", "Fire", "Ice"])
		if types_v is Array:
			for raw_t in (types_v as Array):
				var t_name := str(raw_t)
				var t_col: Color = MoveDatabase.TYPE_COLORS.get(t_name, Color("#F4A236")) as Color
				var pill := PanelContainer.new()
				pill.name = "TypePill_%s" % t_name
				pill.custom_minimum_size = Vector2(44.0, 12.0)
				pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				pill.add_theme_stylebox_override("panel", MesozoicUIStyle.make_chamfered_card_9slice(t_col.darkened(0.42), t_col.lightened(0.22), 3, 0, 1, false))
				var plbl := Label.new()
				plbl.text = t_name.to_upper()
				plbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				plbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				plbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_apply_lbl(plbl, 5, Color("#FFFDF2"), true)
				pill.add_child(plbl)
				_type_pills_row.add_child(pill)

	return spec


func _await_until_or_skip(target_elapsed_sec: float) -> bool:
	## Waits using monotonic wall-clock time until target_elapsed_sec (zero timer-quantization drift),
	## returning true immediately if skip is requested after 0.60s.
	var tree := get_tree()
	if tree == null:
		return _skip_requested
	while _get_live_elapsed_sec() < target_elapsed_sec:
		if _skip_requested or not is_inside_tree():
			return true
		await tree.process_frame
	return _skip_requested


func play_intro(boss_id: String) -> void:
	## Executes the complete ~1.96s 3-Beat Carved-Bronze Boss Intro Cut-In asynchronously.
	## Automatically triggers staggered triple-cry on Beat 1, bass-drop + 0.0s-attack dedicated
	## boss BGM on Beat 2, and title/epithet stamp on Beat 3. Cleanly skippable after 0.60s.
	kill_all_tweens()
	var spec := _configure_for_boss(boss_id)
	_is_playing = true
	_is_finished = false
	_skip_requested = false
	_bgm_started = false
	_start_usec = Time.get_ticks_usec()
	_elapsed_s = 0.0
	_current_beat = 1
	visible = true

	# Reset visual nodes cleanly
	_root.modulate.a = 1.0
	_scrim.modulate.a = 0.0
	_rails_overlay.modulate.a = 0.0
	_split_container.visible = true
	_split_container.modulate.a = 1.0
	_banner_holder.visible = false
	_banner_holder.scale = Vector2(1.0, 0.08)
	_banner_holder.modulate.a = 1.0
	_ribbon_wrap.visible = false
	_ribbon_wrap.scale = Vector2(1.16, 1.16)
	_ribbon_wrap.modulate.a = 0.0
	_flash_overlay.visible = false
	_flash_overlay.flash_alpha = 0.0
	_skip_pill.visible = false

	# === BEAT 1: TRI-HEAD SPLIT (0.00s - 0.65s) ===
	beat_changed.emit(1, _current_boss_id)
	var tw_scrim := _make_tween()
	tw_scrim.set_parallel(true)
	tw_scrim.tween_property(_scrim, "modulate:a", 1.0, 0.10).set_trans(Tween.TRANS_SINE)
	tw_scrim.tween_property(_rails_overlay, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE)

	var enter_offsets: Array[Vector2] = [Vector2(-124.0, -36.0), Vector2(0.0, -138.0), Vector2(124.0, 36.0)]
	for i in range(_split_strips.size()):
		var st := _split_strips[i]
		st.scale = Vector2.ONE
		st.modulate.a = 0.0
		st.position = st.base_center + enter_offsets[i]
		var tw_s := _make_tween()
		tw_s.tween_interval(float(i) * 0.055)
		tw_s.set_parallel(true)
		tw_s.tween_property(st, "position", st.base_center, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw_s.tween_property(st, "modulate:a", 1.0, 0.12)

	# Staggered triple-cry harmonic chorus during Beat 1
	if AudioManager != null:
		var heads_arr: Array = spec.get("head_species", []) as Array
		if not heads_arr.is_empty():
			AudioManager.play_triple_fusion_cry(heads_arr, 1.0)
		AudioManager.play_sfx("ui_tab_switch", 0.0, -4.0)

	if await _await_until_or_skip(BEAT1_END_SEC):
		await _finish_exit(true)
		return

	# === BEAT 2: CONVERGENCE FLASH (0.65s - 1.10s) ===
	_current_beat = 2
	beat_changed.emit(2, _current_boss_id)

	# Snap all 3 strips inward toward center (0.11s)
	var center_pt := Vector2(LOGICAL_W * 0.5, LOGICAL_H * 0.5)
	var tw_snap := _make_tween()
	tw_snap.set_parallel(true)
	for st in _split_strips:
		tw_snap.tween_property(st, "position", center_pt, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw_snap.tween_property(st, "scale", Vector2(0.35, 1.08), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	if await _await_until_or_skip(BEAT2_IMPACT_SEC):
		await _finish_exit(true)
		return

	# 1-frame white-gold pixel flash (#FFBE3B) + heavy bass-drop SFX + 0.0s-attack Boss BGM!
	_split_container.visible = false
	_flash_overlay.visible = true
	_flash_overlay.flash_alpha = 1.0
	_flash_overlay.queue_redraw()

	if AudioManager != null:
		if AudioManager.has_method("play_triple_boss_bass_drop"):
			AudioManager.play_triple_boss_bass_drop()
		else:
			AudioManager.play_sfx("hit_crit", 0.0, 0.0)
	_ensure_boss_bgm_started()

	# Reveal Full Triple Fusion Boss Banner zoomed 1.25x inside carved-bronze frame
	_banner_holder.visible = true
	_banner_holder.scale = Vector2(1.0, 0.12)
	_boss_sprite_wrap.scale = Vector2(1.56, 1.56)

	var tw_b2 := _make_tween()
	tw_b2.set_parallel(true)
	tw_b2.tween_property(_banner_holder, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw_b2.tween_property(_boss_sprite_wrap, "scale", Vector2(1.25, 1.25), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_b2.tween_method(func(a: float) -> void:
		if is_instance_valid(_flash_overlay):
			_flash_overlay.flash_alpha = a
			_flash_overlay.visible = a > 0.01
			_flash_overlay.queue_redraw()
	, 1.0, 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	if await _await_until_or_skip(BEAT2_END_SEC):
		await _finish_exit(true)
		return

	# === BEAT 3: TITLE & EPITHET STAMP (1.10s - 1.95s) ===
	_current_beat = 3
	beat_changed.emit(3, _current_boss_id)

	_ribbon_wrap.visible = true
	_ribbon_wrap.scale = Vector2(1.18, 1.18)
	_ribbon_wrap.modulate.a = 0.0
	if AudioManager != null:
		AudioManager.play_sfx("sfx_iron_clang", 0.0, -3.5)

	var tw_b3 := _make_tween()
	tw_b3.set_parallel(true)
	tw_b3.tween_property(_ribbon_wrap, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_b3.tween_property(_ribbon_wrap, "modulate:a", 1.0, 0.09)

	if await _await_until_or_skip(BEAT3_HOLD_END_SEC):
		await _finish_exit(true)
		return

	await _finish_exit(false)


func _finish_exit(was_skipped: bool) -> void:
	if _is_finished:
		return
	_is_finished = true
	_ensure_boss_bgm_started()
	kill_all_tweens()

	var exit_dur := 0.10 if was_skipped else maxf(0.12, TOTAL_DURATION_SEC - BEAT3_HOLD_END_SEC)
	if is_inside_tree() and get_tree() != null:
		var tw_out := _make_tween()
		tw_out.set_parallel(true)
		if is_instance_valid(_banner_holder) and _banner_holder.visible:
			tw_out.tween_property(_banner_holder, "scale", Vector2(1.0, 0.04), exit_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if is_instance_valid(_split_container) and _split_container.visible:
			tw_out.tween_property(_split_container, "modulate:a", 0.0, exit_dur)
		tw_out.tween_property(_root, "modulate:a", 0.0, exit_dur).set_trans(Tween.TRANS_SINE)
		await get_tree().create_timer(exit_dur + 0.02, true, false, true).timeout

	kill_all_tweens()
	_is_playing = false
	visible = false
	cutin_finished.emit(_current_boss_id)


# ==============================================================================
# CUSTOM NEAREST-NEIGHBOR PIXEL ART SUB-COMPONENTS (0 StyleBoxFlat)
# ==============================================================================

class _BronzeSlashRailsOverlay extends Control:
	var palette: Array[Color] = [Color("#3388FF"), Color("#63E2FF"), Color("#FF5A1F")]
	var header_text: String = "✦ TRI-CORE APEX CONVERGENCE ✦"
	var font: Font = null
	var anim_time: float = 0.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 4.0 or h <= 4.0:
			return
		var col_obs := Color("#100E0C")
		var col_bas := Color("#1A1B20")
		var col_brz := Color("#8C6239")
		var col_hi := Color("#D8A657")
		var col_amb := Color("#FFBE3B")

		# Top & bottom carved bronze slash bars
		for is_top in [true, false]:
			var y0 := 0.0 if is_top else (h - 20.0)
			draw_rect(Rect2(0.0, y0, w, 20.0), col_bas)
			var edge_y := 17.0 if is_top else (h - 20.0)
			draw_rect(Rect2(0.0, edge_y, w, 3.0), col_brz)
			draw_rect(Rect2(0.0, edge_y + (0.0 if is_top else 2.0), w, 1.0), col_hi)
			draw_rect(Rect2(0.0, edge_y + (2.0 if is_top else 0.0), w, 1.0), col_obs)
			# 3 elemental accent segments across the rail seam
			var seg_w := floorf(w / 3.0)
			for si in range(3):
				var c := palette[si] if si < palette.size() else col_amb
				var sx := float(si) * seg_w
				draw_rect(Rect2(sx + 6.0, edge_y + 1.0, seg_w - 12.0, 1.0), c)
			# Rivet studs along the bronze rail
			var rx := 10.0
			while rx < w - 6.0:
				var ry := 4.0 if is_top else (h - 7.0)
				draw_rect(Rect2(rx, ry, 2.0, 2.0), col_obs)
				draw_rect(Rect2(rx, ry, 1.0, 1.0), col_amb if (int(rx) % 60 < 20) else col_hi)
				rx += 24.0

		if font != null and not header_text.is_empty():
			var tw_px := font.get_string_size(header_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 6).x
			var tx := floorf((w - tw_px) * 0.5)
			draw_string(font, Vector2(tx + 1.0, 13.0), header_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, col_obs)
			draw_string(font, Vector2(tx, 12.0), header_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, col_amb)


class _DiagonalBronzeStrip extends Node2D:
	const STRIP_W: float = 112.0
	const STRIP_H: float = 166.0
	const SHEAR_PX: float = 12.0

	var base_center: Vector2 = Vector2.ZERO
	var accent_color: Color = Color("#FFBE3B")
	var head_name: String = "HEAD"
	var slot_tag: String = "CORE"
	var font: Font = null
	var title_font: Font = null

	var _clip_poly: Polygon2D = null
	var _bg_wash: _DiagonalStripInterior = null
	var _portrait_glow: Sprite2D = null
	var _portrait_sp: Sprite2D = null
	var _nameplate_overlay: _DiagonalStripLabel = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_build_children()

	func _make_para_pts(inset: float) -> PackedVector2Array:
		var hw := STRIP_W * 0.5 - inset
		var hh := STRIP_H * 0.5 - inset
		var sh := SHEAR_PX
		return PackedVector2Array([
			Vector2(-hw + sh, -hh),
			Vector2(hw + sh, -hh),
			Vector2(hw - sh, hh),
			Vector2(-hw - sh, hh),
		])

	func _build_children() -> void:
		if is_instance_valid(_clip_poly):
			return
		_clip_poly = Polygon2D.new()
		_clip_poly.name = "DiagonalClipMask"
		_clip_poly.antialiased = false
		_clip_poly.color = Color("#15161B")
		_clip_poly.polygon = _make_para_pts(4.0)
		_clip_poly.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		_clip_poly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_clip_poly)

		_bg_wash = _DiagonalStripInterior.new()
		_bg_wash.name = "ElementalSlashInterior"
		_bg_wash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_clip_poly.add_child(_bg_wash)

		_portrait_glow = Sprite2D.new()
		_portrait_glow.name = "HeadPortraitGlow"
		_portrait_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_portrait_glow.position = Vector2(2.0, -8.0)
		_clip_poly.add_child(_portrait_glow)

		_portrait_sp = Sprite2D.new()
		_portrait_sp.name = "HeadPortraitSprite"
		_portrait_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_portrait_sp.position = Vector2(0.0, -10.0)
		_clip_poly.add_child(_portrait_sp)

		_nameplate_overlay = _DiagonalStripLabel.new()
		_nameplate_overlay.name = "StripNameplate"
		_nameplate_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_clip_poly.add_child(_nameplate_overlay)

	func configure(p_name: String, p_accent: Color, p_tex: Texture2D) -> void:
		_build_children()
		head_name = p_name.to_upper()
		accent_color = p_accent
		_bg_wash.accent_color = p_accent
		_bg_wash.queue_redraw()

		_portrait_sp.texture = p_tex
		_portrait_glow.texture = p_tex
		_portrait_glow.modulate = Color(p_accent.r, p_accent.g, p_accent.b, 0.58)
		if p_tex != null:
			var tsz := p_tex.get_size()
			var max_dim := maxf(16.0, maxf(tsz.x, tsz.y))
			var target_px := 96.0
			var sc := clampf(target_px / max_dim, 0.85, 2.2)
			# Snap scale cleanly to 0.25 increments for crisp nearest-neighbor pixel silhouette
			sc = maxf(0.75, roundf(sc * 4.0) * 0.25)
			_portrait_sp.scale = Vector2(sc, sc)
			_portrait_glow.scale = Vector2(sc, sc)

		_nameplate_overlay.head_name = head_name
		_nameplate_overlay.slot_tag = slot_tag
		_nameplate_overlay.accent_color = p_accent
		_nameplate_overlay.font = font
		_nameplate_overlay.title_font = title_font
		_nameplate_overlay.queue_redraw()
		queue_redraw()

	func _draw() -> void:
		# Carved Aged-Bronze Diagonal Outer Bevel Frame (0 StyleBoxFlat, antialiased=false)
		var p_outer := _make_para_pts(0.0)
		var p_bronze := _make_para_pts(1.0)
		var p_accent := _make_para_pts(3.0)
		draw_colored_polygon(p_outer, Color("#0E0C0A"))
		draw_colored_polygon(p_bronze, Color("#8C6239"))
		draw_colored_polygon(p_accent, accent_color.lerp(Color("#D8A657"), 0.40))

		# Specular top/left highlight bevel + bottom/right dark bronze shadow
		draw_line(p_bronze[0], p_bronze[1], Color("#E4B668"), 1.0, false)
		draw_line(p_bronze[0], p_bronze[3], Color("#C48E48"), 1.0, false)
		draw_line(p_bronze[1], p_bronze[2], Color("#4A311A"), 1.0, false)
		draw_line(p_bronze[3], p_bronze[2], Color("#3D2714"), 1.0, false)

		# 4 Corner Carved Brass Rivets + glowing amber stud highlights
		var rivet_pts: Array[Vector2] = [
			p_bronze[0] + Vector2(3.0, 4.0),
			p_bronze[1] + Vector2(-5.0, 4.0),
			p_bronze[2] + Vector2(-5.0, -6.0),
			p_bronze[3] + Vector2(3.0, -6.0),
		]
		for rp in rivet_pts:
			var rpx := floorf(rp.x)
			var rpy := floorf(rp.y)
			draw_rect(Rect2(rpx, rpy, 3.0, 3.0), Color("#14100C"))
			draw_rect(Rect2(rpx, rpy, 2.0, 2.0), Color("#D8A657"))
			draw_rect(Rect2(rpx, rpy, 1.0, 1.0), Color("#FFF3B8"))


class _DiagonalStripInterior extends Node2D:
	var accent_color: Color = Color("#FFBE3B")

	func _draw() -> void:
		# Dark basalt base + subtle elemental gradient bands & crisp diagonal energy slash
		draw_rect(Rect2(-80.0, -90.0, 160.0, 180.0), Color("#14151B"))
		var wash := Color(accent_color.r, accent_color.g, accent_color.b, 0.24)
		var bright := Color(accent_color.r, accent_color.g, accent_color.b, 0.42)
		draw_rect(Rect2(-80.0, -56.0, 160.0, 96.0), wash)
		# Crisp horizontal pixel scanlines + diagonal elemental streak
		var y := -76.0
		while y < 56.0:
			draw_rect(Rect2(-80.0, y, 160.0, 2.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.12))
			y += 8.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-48.0, 44.0),
			Vector2(28.0, -82.0),
			Vector2(54.0, -82.0),
			Vector2(-22.0, 44.0),
		]), bright)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-32.0, 44.0),
			Vector2(42.0, -82.0),
			Vector2(48.0, -82.0),
			Vector2(-26.0, 44.0),
		]), Color(1.0, 0.96, 0.84, 0.30))


class _DiagonalStripLabel extends Node2D:
	var head_name: String = "HEAD"
	var slot_tag: String = "CORE"
	var accent_color: Color = Color("#FFBE3B")
	var font: Font = null
	var title_font: Font = null

	func _draw() -> void:
		# Recessed lower dark-basalt nameplate ribbon inside each diagonal strip
		draw_rect(Rect2(-80.0, 48.0, 160.0, 36.0), Color(0.08, 0.08, 0.10, 0.94))
		draw_rect(Rect2(-80.0, 48.0, 160.0, 2.0), accent_color)
		draw_rect(Rect2(-80.0, 50.0, 160.0, 1.0), Color("#8C6239"))

		var f_main := title_font if title_font != null else font
		if f_main != null:
			var w_name := f_main.get_string_size(head_name, HORIZONTAL_ALIGNMENT_CENTER, -1, 7).x
			var nx := floorf(-w_name * 0.5 - 3.0)
			draw_string(f_main, Vector2(nx + 1.0, 64.0), head_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#0E0C0A"))
			draw_string(f_main, Vector2(nx, 63.0), head_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color("#FFF4CC"))
		if font != null:
			var w_tag := font.get_string_size(slot_tag, HORIZONTAL_ALIGNMENT_CENTER, -1, 5).x
			var tx := floorf(-w_tag * 0.5 - 4.0)
			draw_string(font, Vector2(tx, 74.0), slot_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, accent_color.lerp(Color.WHITE, 0.25))


class _TriColorSlashBackdrop extends Control:
	var palette: Array[Color] = [Color("#3388FF"), Color("#63E2FF"), Color("#FF5A1F")]
	var anim_time: float = 0.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 4.0 or h <= 4.0:
			return
		# Carved dark basalt ground
		draw_rect(Rect2(0.0, 0.0, w, h), Color("#15161C"))

		# Three angled tri-color elemental accent ribbons spanning horizontally behind the boss
		var band_h := 32.0
		var start_y := 14.0
		for i in range(3):
			var col := palette[i] if i < palette.size() else Color("#F4A236")
			var by := start_y + float(i) * (band_h + 2.0)
			draw_rect(Rect2(0.0, by, w, band_h), Color(col.r, col.g, col.b, 0.22))
			draw_rect(Rect2(0.0, by, w, 1.0), Color(col.r, col.g, col.b, 0.52))
			# Scrolling crisp pixel speedlines
			var scroll := fposmod(anim_time * (180.0 + float(i) * 42.0), 80.0)
			var sx := -80.0 + scroll
			while sx < w + 40.0:
				draw_rect(Rect2(floorf(sx), by + 6.0 + float(i * 3), 26.0, 2.0), Color(col.r, col.g, col.b, 0.58))
				draw_rect(Rect2(floorf(sx + 34.0), by + 16.0, 14.0, 1.0), Color(1.0, 0.96, 0.84, 0.35))
				sx += 80.0

		# Left & Right tri-color elemental vertical totem pillars framing the boss stage
		for side in [0, 1]:
			var px := 6.0 if side == 0 else (w - 14.0)
			draw_rect(Rect2(px, 8.0, 8.0, 102.0), Color("#100E0C"))
			draw_rect(Rect2(px + 1.0, 9.0, 6.0, 100.0), Color("#8C6239"))
			for ci in range(3):
				var cc := palette[ci] if ci < palette.size() else Color("#FFBE3B")
				draw_rect(Rect2(px + 2.0, 12.0 + float(ci) * 32.0, 4.0, 28.0), cc)

		# Centered carved golden-bronze octagonal halo seal behind the zoomed boss sprite
		var cx := floorf(w * 0.5)
		var cy := 54.0
		for rad_spec in [[48.0, Color("#8C6239", 0.72)], [42.0, Color("#1A1B20", 0.92)], [36.0, Color("#FFBE3B", 0.45)]]:
			var rad: float = float(rad_spec[0])
			var rcol: Color = rad_spec[1] as Color
			var pts := PackedVector2Array()
			for vi in range(8):
				var a := (float(vi) / 8.0) * TAU + PI * 0.125
				pts.append(Vector2(floorf(cx + cos(a) * rad), floorf(cy + sin(a) * rad)))
			draw_colored_polygon(pts, rcol)


class _ConvergenceFlashOverlay extends Control:
	var flash_alpha: float = 0.0

	func _draw() -> void:
		if flash_alpha <= 0.01:
			return
		# Crisp white-gold pixel convergence flash (#FFBE3B outer + #FFFCE6 horizontal core)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.745, 0.231, clampf(flash_alpha * 0.92, 0.0, 1.0)))
		var core_h := floorf(size.y * (0.28 + 0.36 * flash_alpha))
		var core_y := floorf((size.y - core_h) * 0.5)
		draw_rect(Rect2(0.0, core_y, size.x, core_h), Color(1.0, 0.988, 0.902, clampf(flash_alpha, 0.0, 1.0)))
