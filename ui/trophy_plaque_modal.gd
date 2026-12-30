class_name TrophyPlaqueModal
extends CanvasLayer

## Kindle Museum Trophy Room — Carved-Bronze Plaque Inspection Modal
## (res://ui/TrophyPlaqueModal.tscn & res://ui/trophy_plaque_modal.gd)
##
## Triggered when inspecting any unlocked Triple Fusion 3-Head Boss wall plaque:
##  - Header: Boss Name, Prehistoric Epithet (triple_boss_intros.json), and 32x32 Accord Seal badge.
##  - Center Showcase: Ported Triple Fusion sprite (SpriteRegistry.get_battle_sprite) on a dark-basalt
##    pedestal framed with its 3-4 elemental type pills.
##  - Stats & Record Strip: FASTEST CLEAR (MM:SS.mm), TOTAL CLEARS, and CHAMPS SQUAD horizontal
##    row of 32x32 nearest-neighbor menu icons (SpriteRegistry.get_menu_icon) for best_party_species.
##  - Footer Actions: REMATCH NOW (launches direct BattleArena museum-simulation rematch) & CLOSE (ESC).
##
## Strictly enforces TEXTURE_FILTER_NEAREST and carved aged-bronze 9-slice StyleBoxTexture (0 StyleBoxFlat).

signal rematch_requested(boss_id: String, battle_context: Dictionary)
signal closed

const TYPE_COLORS: Dictionary = {
	"Fire": Color("#FF6A2B"),
	"Water": Color("#38B6FF"),
	"Grass": Color("#5ED65C"),
	"Electric": Color("#FFD93D"),
	"Ice": Color("#7CEEFF"),
	"Dragon": Color("#7F74FF"),
	"Steel": Color("#AEB8C8"),
	"Rock": Color("#C99E67"),
	"Ground": Color("#D98E45"),
	"Flying": Color("#8BD4FF"),
	"Psychic": Color("#FF66B2"),
	"Ghost": Color("#A975FF"),
	"Bug": Color("#9ED94A"),
	"Fairy": Color("#FF99D6"),
	"Dark": Color("#8C7AA8"),
	"Poison": Color("#C266FF"),
	"Fighting": Color("#E05A47"),
	"Normal": Color("#D6D0C4"),
	"Amber": Color("#F4A236"),
}

var boss_id: String = ""
var _panel: PanelContainer = null
var _rematch_btn: Button = null
var _close_btn: Button = null
var _is_open: bool = false
var _party_icon_rects: Array[TextureRect] = []
var _boss_sprite_rect: TextureRect = null
var _accord_seal_rect: TextureRect = null
var _fastest_clear_label: Label = null
var _total_clears_label: Label = null

static var _pedestal_tex_cache: Dictionary = {}


func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


static func build_museum_rematch_context(p_boss_id: String) -> Dictionary:
	## Builds a direct BattleArena 3-Head Boss rematch context launched from the Trophy Plaque Modal,
	## enabling clear-time practice and rematch Relic Shard / BP farming!
	var rk := GameState.resolve_triple_boss_record_key(p_boss_id) if GameState != null else p_boss_id.strip_edges().to_lower()
	var canonical := TriCoreRegistry.resolve_triple_fusion_id(rk)
	if canonical.is_empty():
		canonical = rk
	var meta := TriCoreRegistry.get_triple_boss_meta(canonical)
	var intro := TrophyPlaqueProp.get_boss_intro_entry(rk)
	var bal := TripleFusionBossController.get_boss_balance_entry(canonical)
	var boss_lv := int(bal.get("level", meta.get("level", 80)))
	var boss_name := str(intro.get("boss_name", meta.get("boss_name", rk.capitalize())))
	var head_species: Array = intro.get("head_species", meta.get("parents", ["kyurem"])) as Array
	var anchor_sp := str(head_species[1] if head_species.size() >= 2 else (head_species[0] if not head_species.is_empty() else "kyurem")).strip_edges().to_lower()
	var enc_mon := GameState.create_creature(anchor_sp, boss_lv, "modest") if GameState != null else {}
	enc_mon["display_name"] = boss_name
	return {
		"mode": "wild",
		"is_boss": true,
		"is_legendary": true,
		"is_triple_fusion_boss": true,
		"is_museum_rematch": true,
		"triple_boss_fusion_id": canonical,
		"record_boss_id": rk,
		"enemy_species_id": canonical,
		"zone_id": str(meta.get("shrine_id", "kindle_museum")),
		"habitat_id": "cycad_trail",
		"arena_theme": "obsidian_sanctuary",
		"lighting_preset": "ANCIENT_AMBER",
		"return_scene": "res://scenes/pois/KindleMuseum.tscn",
		"encounter": enc_mon,
		"simulated": false,
		"no_story_side_effects": false,
	}


static func _build_basalt_pedestal_texture(accent_a: Color, accent_b: Color) -> ImageTexture:
	var key := "%s|%s" % [accent_a.to_html(false), accent_b.to_html(false)]
	if _pedestal_tex_cache.has(key):
		return _pedestal_tex_cache[key] as ImageTexture
	var w := 120
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color("#121319"))

	# Subtle dark basalt brickwork & subtle pixel radial aura behind the boss sprite
	var cx := float(w) * 0.5
	var cy := 28.0
	for y in range(h):
		for x in range(w):
			var base_c := Color("#13141C")
			if (y % 8 == 0) or ((x + (y / 8) * 10) % 20 == 0):
				base_c = Color("#0D0E14")
			var d := Vector2((float(x) - cx) * 0.78, float(y) - cy).length()
			if d < 26.0 and y < 52:
				var ring_k := 1.0 - (d / 26.0)
				# Stepped pixel dithering aura (zero smooth radial blur!)
				var step_k := floorf(ring_k * 3.0) / 3.0
				if step_k > 0.0 and ((x + y) % 2 == 0 or step_k > 0.5):
					var glow_c := accent_a.lerp(accent_b, clampf(float(x) / float(w), 0.0, 1.0))
					base_c = base_c.lerp(glow_c, step_k * 0.28)
			img.set_pixel(x, y, base_c)

	# Stepped carved-basalt & aged-bronze pedestal dais along bottom (y=46..61)
	var outline := Color("#09090D")
	var bronze_hi := Color("#D8A65C")
	var bronze_mid := Color("#8C6239")
	var stone_top := Color("#2F3240")
	var stone_side := Color("#1E202B")
	for y in range(47, 62):
		var inset := 22 if y < 51 else (14 if y < 56 else 8)
		for x in range(inset, w - inset):
			if x == inset or x == w - inset - 1 or y == 47 or y == 61:
				img.set_pixel(x, y, outline)
			elif y == 48 or y == 51 or y == 56:
				img.set_pixel(x, y, bronze_hi if (y == 48) else bronze_mid)
			elif y < 51:
				img.set_pixel(x, y, stone_top)
			else:
				img.set_pixel(x, y, stone_side if ((x + y) % 3 != 0) else stone_top.darkened(0.25))

	var tex := ImageTexture.create_from_image(img)
	_pedestal_tex_cache[key] = tex
	return tex


func open_for_boss(p_boss_id: String) -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	boss_id = GameState.resolve_triple_boss_record_key(p_boss_id) if GameState != null else p_boss_id.strip_edges().to_lower()
	if boss_id.is_empty():
		boss_id = p_boss_id.strip_edges().to_lower()
	_is_open = true
	_build_ui()
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.02, -3.0)


func get_modal_panel() -> PanelContainer:
	return _panel


func get_party_icon_rects() -> Array[TextureRect]:
	return _party_icon_rects


func get_fastest_clear_text() -> String:
	return _fastest_clear_label.text if is_instance_valid(_fastest_clear_label) else ""


func get_total_clears_text() -> String:
	return _total_clears_label.text if is_instance_valid(_total_clears_label) else ""


func _build_ui() -> void:
	for ch in get_children():
		ch.queue_free()
	_party_icon_rects.clear()

	var fnt := MesozoicUIStyle.get_pixel_font()
	var intro := TrophyPlaqueProp.get_boss_intro_entry(boss_id)
	var meta := TriCoreRegistry.get_triple_boss_meta(boss_id)
	var bal := TripleFusionBossController.get_boss_balance_entry(boss_id)
	var rec := GameState.get_triple_boss_record(boss_id) if GameState != null else {}

	var boss_name := str(intro.get("boss_name", meta.get("boss_name", boss_id.capitalize()))).to_upper()
	var epithet := str(intro.get("epithet", "TRIPLE FUSION APEX GUARDIAN")).to_upper()
	var shrine_name := str(meta.get("shrine_name", "KINDLE ISLES SHRINE")).to_upper()
	var boss_lv := int(bal.get("level", meta.get("level", 80)))
	var seal_num := GameState.TRIPLE_BOSS_RECORD_ORDER.find(boss_id) + 1 if GameState != null else 1
	var types_v: Variant = intro.get("types", ["Dragon", "Fire", "Ice"])
	var boss_types: Array[String] = []
	if types_v is Array:
		for tv in (types_v as Array):
			boss_types.append(str(tv))
	var pal := TrophyPlaqueProp.get_boss_palette(boss_id)
	var rematch_blk: Dictionary = bal.get("rematch_rewards", {}) as Dictionary if bal.get("rematch_rewards") is Dictionary else {}
	var rematch_shards := int(rematch_blk.get("relic_shards", 8))
	var rematch_bp := int(rematch_blk.get("bp", 20))

	var best_time := float(rec.get("best_clear_time_sec", -1.0))
	var total_clears := maxi(0, int(rec.get("total_clears", 0)))
	var party_list: Array = rec.get("best_party_species", []) as Array if rec.get("best_party_species") is Array else []

	var root := Control.new()
	root.name = "TrophyPlaqueModalRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var scrim := ColorRect.new()
	scrim.name = "PlaqueModalScrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.03, 0.03, 0.05, 0.74)
	root.add_child(scrim)

	var center := CenterContainer.new()
	center.name = "PlaqueModalCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "TrophyPlaquePanel"
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.custom_minimum_size = Vector2(354.0, 218.0)
	_panel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 11.0, 8.0, 11.0, 8.0)
	)
	center.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.name = "PlaqueModalVBox"
	vb.add_theme_constant_override("separation", 4)
	_panel.add_child(vb)

	# ==========================================================================
	# 1. HEADER: 32x32 Accord Seal Emblem + Boss Name + Prehistoric Epithet + Seal Pill
	# ==========================================================================
	var hdr := HBoxContainer.new()
	hdr.name = "PlaqueHeaderRow"
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var seal_bezel := PanelContainer.new()
	seal_bezel.name = "AccordSealBezel"
	seal_bezel.custom_minimum_size = Vector2(38.0, 38.0)
	seal_bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	seal_bezel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 3.0, 3.0, 3.0, 3.0)
	)
	hdr.add_child(seal_bezel)

	_accord_seal_rect = TextureRect.new()
	_accord_seal_rect.name = "AccordSealEmblem"
	_accord_seal_rect.texture = TrophyPlaqueProp.build_accord_seal_texture(boss_id, true)
	_accord_seal_rect.custom_minimum_size = Vector2(32.0, 32.0)
	_accord_seal_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_accord_seal_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_accord_seal_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	seal_bezel.add_child(_accord_seal_rect)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_vb.add_theme_constant_override("separation", 2)
	hdr.add_child(title_vb)

	var name_lbl := Label.new()
	name_lbl.name = "BossNameLabel"
	name_lbl.text = boss_name
	name_lbl.add_theme_font_override("font", fnt)
	name_lbl.add_theme_font_size_override("font_size", 8)
	name_lbl.add_theme_color_override("font_color", Color("#FFE27A"))
	name_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	name_lbl.add_theme_constant_override("shadow_offset_x", 1)
	name_lbl.add_theme_constant_override("shadow_offset_y", 1)
	title_vb.add_child(name_lbl)

	var epi_lbl := Label.new()
	epi_lbl.name = "BossEpithetLabel"
	epi_lbl.text = epithet
	epi_lbl.add_theme_font_override("font", fnt)
	epi_lbl.add_theme_font_size_override("font_size", 5)
	epi_lbl.add_theme_color_override("font_color", Color("#E6C68C"))
	title_vb.add_child(epi_lbl)

	var tier_pill := PanelContainer.new()
	tier_pill.name = "AccordSealTierPill"
	tier_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tier_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tier_pill.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 3.0, 6.0, 3.0)
	)
	hdr.add_child(tier_pill)

	var tier_lbl := Label.new()
	tier_lbl.text = "LV.%d · SEAL #%02d" % [boss_lv, maxi(1, seal_num)]
	tier_lbl.add_theme_font_override("font", fnt)
	tier_lbl.add_theme_font_size_override("font_size", 5)
	tier_lbl.add_theme_color_override("font_color", Color("#9AE6FF"))
	tier_pill.add_child(tier_lbl)

	# ==========================================================================
	# 2. CENTER SHOWCASE: Boss Pedestal + Type Pills (Left) | Record Strip (Right)
	# ==========================================================================
	var mid_hb := HBoxContainer.new()
	mid_hb.name = "PlaqueShowcaseRow"
	mid_hb.add_theme_constant_override("separation", 6)
	vb.add_child(mid_hb)

	# Left Showcase Card (Ported Triple Fusion Sprite on Basalt Pedestal + 3-4 Type Pills)
	var showcase_card := PanelContainer.new()
	showcase_card.name = "BossShowcaseCard"
	showcase_card.custom_minimum_size = Vector2(146.0, 88.0)
	showcase_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	showcase_card.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 4.0, 6.0, 4.0)
	)
	mid_hb.add_child(showcase_card)

	var sc_vb := VBoxContainer.new()
	sc_vb.add_theme_constant_override("separation", 3)
	sc_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	showcase_card.add_child(sc_vb)

	var dais_wrap := Control.new()
	dais_wrap.name = "BossPedestalStage"
	dais_wrap.custom_minimum_size = Vector2(132.0, 64.0)
	dais_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dais_wrap.clip_contents = true
	dais_wrap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sc_vb.add_child(dais_wrap)

	var dais_bg := TextureRect.new()
	dais_bg.name = "BasaltPedestalTexture"
	dais_bg.texture = _build_basalt_pedestal_texture(pal[0], pal[2])
	dais_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dais_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dais_bg.stretch_mode = TextureRect.STRETCH_SCALE
	dais_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dais_wrap.add_child(dais_bg)

	_boss_sprite_rect = TextureRect.new()
	_boss_sprite_rect.name = "TripleBossSprite"
	var b_tex := SpriteRegistry.get_battle_sprite(boss_id)
	if b_tex == null:
		var sp_path := str(intro.get("boss_sprite_path", meta.get("sprite_path", "")))
		if not sp_path.is_empty() and ResourceLoader.exists(sp_path):
			b_tex = ResourceLoader.load(sp_path) as Texture2D
	_boss_sprite_rect.texture = b_tex
	_boss_sprite_rect.anchor_left = 0.0
	_boss_sprite_rect.anchor_right = 1.0
	_boss_sprite_rect.anchor_top = 0.0
	_boss_sprite_rect.anchor_bottom = 1.0
	_boss_sprite_rect.offset_left = 14.0
	_boss_sprite_rect.offset_right = -14.0
	_boss_sprite_rect.offset_top = 1.0
	_boss_sprite_rect.offset_bottom = -8.0
	_boss_sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boss_sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dais_wrap.add_child(_boss_sprite_rect)

	# 3-4 Elemental Type Pills below the pedestal
	var types_hb := HBoxContainer.new()
	types_hb.name = "BossElementTypePills"
	types_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	types_hb.add_theme_constant_override("separation", 3)
	sc_vb.add_child(types_hb)

	for t_name in boss_types:
		var t_pill := PanelContainer.new()
		t_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t_pill.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0)
		)
		types_hb.add_child(t_pill)

		var tl := Label.new()
		tl.text = t_name.to_upper()
		tl.add_theme_font_override("font", fnt)
		tl.add_theme_font_size_override("font_size", 4)
		tl.add_theme_color_override("font_color", TYPE_COLORS.get(t_name, Color("#F6F0E4")) as Color)
		t_pill.add_child(tl)

	# Right Column: Fastest Clear, Total Clears & Shrine / Rematch Spoils
	var stats_vb := VBoxContainer.new()
	stats_vb.name = "BossStatsRecordColumn"
	stats_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_vb.add_theme_constant_override("separation", 4)
	mid_hb.add_child(stats_vb)

	# FASTEST CLEAR Card (highlighted carved-amber plaque)
	var best_card := PanelContainer.new()
	best_card.name = "FastestClearCard"
	best_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	best_card.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 9.0, 6.0, 9.0, 6.0)
	)
	stats_vb.add_child(best_card)

	var bc_vb := VBoxContainer.new()
	bc_vb.add_theme_constant_override("separation", 2)
	best_card.add_child(bc_vb)

	var bc_kicker := Label.new()
	bc_kicker.text = "FASTEST CLEAR"
	bc_kicker.add_theme_font_override("font", fnt)
	bc_kicker.add_theme_font_size_override("font_size", 5)
	bc_kicker.add_theme_color_override("font_color", Color("#FFE89A"))
	bc_vb.add_child(bc_kicker)

	_fastest_clear_label = Label.new()
	_fastest_clear_label.name = "FastestClearValue"
	_fastest_clear_label.text = GameState.format_clear_time_mmss(best_time)
	_fastest_clear_label.add_theme_font_override("font", fnt)
	_fastest_clear_label.add_theme_font_size_override("font_size", 8)
	_fastest_clear_label.add_theme_color_override("font_color", Color("#FFFCE0"))
	_fastest_clear_label.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	_fastest_clear_label.add_theme_constant_override("shadow_offset_x", 1)
	_fastest_clear_label.add_theme_constant_override("shadow_offset_y", 1)
	bc_vb.add_child(_fastest_clear_label)

	# TOTAL CLEARS + SHRINE & REMATCH SPOILS Card
	var clears_card := PanelContainer.new()
	clears_card.name = "TotalClearsCard"
	clears_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clears_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clears_card.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 4.0, 8.0, 4.0)
	)
	stats_vb.add_child(clears_card)

	var cl_vb := VBoxContainer.new()
	cl_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cl_vb.add_theme_constant_override("separation", 3)
	clears_card.add_child(cl_vb)

	var cl_top := HBoxContainer.new()
	cl_top.add_theme_constant_override("separation", 5)
	cl_vb.add_child(cl_top)

	var cl_k := Label.new()
	cl_k.text = "TOTAL CLEARS"
	cl_k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl_k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cl_k.add_theme_font_override("font", fnt)
	cl_k.add_theme_font_size_override("font_size", 5)
	cl_k.add_theme_color_override("font_color", Color("#E6C68C"))
	cl_top.add_child(cl_k)

	_total_clears_label = Label.new()
	_total_clears_label.name = "TotalClearsValue"
	_total_clears_label.text = str(total_clears)
	_total_clears_label.add_theme_font_override("font", fnt)
	_total_clears_label.add_theme_font_size_override("font_size", 7)
	_total_clears_label.add_theme_color_override("font_color", Color("#9AE6FF"))
	cl_top.add_child(_total_clears_label)

	var sh_lbl := Label.new()
	sh_lbl.name = "ShrineOriginLabel"
	sh_lbl.text = "SHRINE: %s" % shrine_name
	sh_lbl.clip_text = true
	sh_lbl.add_theme_font_override("font", fnt)
	sh_lbl.add_theme_font_size_override("font_size", 4)
	sh_lbl.add_theme_color_override("font_color", Color("#D2C6B0"))
	cl_vb.add_child(sh_lbl)

	var rm_lbl := Label.new()
	rm_lbl.name = "RematchSpoilsLabel"
	rm_lbl.text = "REMATCH SPOILS: +%d SHARDS · +%d BP" % [rematch_shards, rematch_bp]
	rm_lbl.add_theme_font_override("font", fnt)
	rm_lbl.add_theme_font_size_override("font_size", 4)
	rm_lbl.add_theme_color_override("font_color", Color("#FFD872"))
	cl_vb.add_child(rm_lbl)

	# ==========================================================================
	# 3. CHAMPS SQUAD STRIP: Horizontal Row of 32x32 Nearest-Neighbor Menu Icons
	# ==========================================================================
	var squad_card := PanelContainer.new()
	squad_card.name = "ChampsSquadPanel"
	squad_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	squad_card.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 4.0, 8.0, 4.0)
	)
	vb.add_child(squad_card)

	var sq_hb := HBoxContainer.new()
	sq_hb.add_theme_constant_override("separation", 6)
	squad_card.add_child(sq_hb)

	var sq_lbl_vb := VBoxContainer.new()
	sq_lbl_vb.custom_minimum_size = Vector2(76.0, 0.0)
	sq_lbl_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sq_lbl_vb.add_theme_constant_override("separation", 2)
	sq_hb.add_child(sq_lbl_vb)

	var sq_hdr := Label.new()
	sq_hdr.name = "ChampsSquadHeader"
	sq_hdr.text = "CHAMPS SQUAD"
	sq_hdr.add_theme_font_override("font", fnt)
	sq_hdr.add_theme_font_size_override("font_size", 5)
	sq_hdr.add_theme_color_override("font_color", Color("#FFD872"))
	sq_lbl_vb.add_child(sq_hdr)

	var sq_sub := Label.new()
	sq_sub.text = "FASTEST CLEAR\nHALL RECORD"
	sq_sub.add_theme_font_override("font", fnt)
	sq_sub.add_theme_font_size_override("font_size", 4)
	sq_sub.add_theme_color_override("font_color", Color("#B9AE9A"))
	sq_lbl_vb.add_child(sq_sub)

	var icons_hb := HBoxContainer.new()
	icons_hb.name = "ChampsSquadIconsRow"
	icons_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icons_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	icons_hb.add_theme_constant_override("separation", 4)
	sq_hb.add_child(icons_hb)

	for slot_i in range(6):
		var slot_bezel := PanelContainer.new()
		slot_bezel.name = "ChampsSlot_%d" % slot_i
		slot_bezel.custom_minimum_size = Vector2(36.0, 36.0)
		slot_bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var has_mon := slot_i < party_list.size() and not str(party_list[slot_i]).strip_edges().is_empty()
		slot_bezel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_bronze", 2.0, 2.0, 2.0, 2.0)
		)
		if not has_mon:
			slot_bezel.modulate = Color(0.55, 0.55, 0.62, 0.58)
		icons_hb.add_child(slot_bezel)

		if has_mon:
			var sp_key := str(party_list[slot_i]).strip_edges().to_lower()
			var ico := TextureRect.new()
			ico.name = "SquadIcon_%d_%s" % [slot_i, sp_key.replace(".", "_")]
			var sq_tex := SpriteRegistry.get_menu_icon(sp_key)
			if sq_tex == null:
				sq_tex = FusionSpriteBuilder._resolve_base_texture(sp_key)
				if sq_tex == null:
					sq_tex = BW2SpriteAtlas.get_species_texture(sp_key)
				if sq_tex != null:
					sq_tex = FusionSpriteBuilder.normalize_full_body_icon_texture(sq_tex)
			ico.texture = sq_tex
			ico.custom_minimum_size = Vector2(32.0, 32.0)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			slot_bezel.add_child(ico)
			_party_icon_rects.append(ico)

	# ==========================================================================
	# 4. FOOTER ACTIONS: REMATCH NOW & CLOSE (ESC)
	# ==========================================================================
	var foot := HBoxContainer.new()
	foot.name = "PlaqueFooterRow"
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 10)
	vb.add_child(foot)

	_rematch_btn = Button.new()
	_rematch_btn.name = "RematchNowButton"
	_rematch_btn.text = "REMATCH NOW"
	_rematch_btn.custom_minimum_size = Vector2(132.0, 18.0)
	_rematch_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rematch_btn.add_theme_font_override("font", fnt)
	_rematch_btn.add_theme_font_size_override("font_size", 6)
	_rematch_btn.add_theme_color_override("font_color", Color("#FFF6E0"))
	_rematch_btn.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	_rematch_btn.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	_rematch_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 8.0, 3.0, 8.0, 3.0))
	_rematch_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_rematch_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_rematch_btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	_rematch_btn.pressed.connect(_on_rematch_pressed)
	foot.add_child(_rematch_btn)

	_close_btn = Button.new()
	_close_btn.name = "ClosePlaqueButton"
	_close_btn.text = "CLOSE (ESC)"
	_close_btn.custom_minimum_size = Vector2(104.0, 18.0)
	_close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_close_btn.add_theme_font_override("font", fnt)
	_close_btn.add_theme_font_size_override("font_size", 6)
	_close_btn.add_theme_color_override("font_color", Color("#F6F0E4"))
	_close_btn.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	_close_btn.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	_close_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 3.0, 8.0, 3.0))
	_close_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 8.0, 3.0, 8.0, 3.0))
	_close_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 3.0, 8.0, 3.0))
	_close_btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 3.0, 8.0, 3.0))
	_close_btn.pressed.connect(close_modal)
	foot.add_child(_close_btn)

	_rematch_btn.call_deferred("grab_focus")


func trigger_rematch(perform_scene_change: bool = true) -> Dictionary:
	var ctx := build_museum_rematch_context(boss_id)
	if GameState != null:
		GameState.pending_battle_context = ctx.duplicate(true)
	if AudioManager != null:
		AudioManager.play_sfx("ui_confirm", 0.04, -2.0)
	_is_open = false
	rematch_requested.emit(boss_id, ctx)
	if perform_scene_change and is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/arena_battle.tscn")
	queue_free()
	return ctx


func _on_rematch_pressed() -> void:
	trigger_rematch(true)


func close_modal() -> void:
	if not _is_open:
		return
	_is_open = false
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.5)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		close_modal()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_ESCAPE:
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			close_modal()
		elif kc == KEY_LEFT or kc == KEY_A:
			if is_instance_valid(_rematch_btn):
				_rematch_btn.grab_focus()
			get_viewport().set_input_as_handled()
		elif kc == KEY_RIGHT or kc == KEY_D:
			if is_instance_valid(_close_btn):
				_close_btn.grab_focus()
			get_viewport().set_input_as_handled()
