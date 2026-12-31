class_name RelicAntiquarianUI
extends CanvasLayer

## Kindle Museum — Carved-Bronze Relic Antiquarian Vault UI
## (res://ui/RelicAntiquarianUI.tscn & res://ui/relic_antiquarian_ui.gd)
##
## Trades Relic Shards (GameState.relic_shards) for Legendary Orbs, Origin Relics,
## Arceus Plates, and Apex Relics across 3 tabs:
##   0: ORBS & ORIGINS  (red_orb, blue_orb, jade_orb, adamant_crystal, lustrous_globe, griseous_core)
##   1: ARCEUS PLATES   (all 17 Multitype Plates)
##   2: APEX RELICS     (mewtwonite_x, mewtwonite_y, ultranecrozium_relic)
##
## STRICT GLOBAL STANDARDS:
##  - TEXTURE_FILTER_NEAREST on all UI panels, relic icons, Basil's portrait, padlocks, & shard counters.
##  - Carved aged-bronze & dark-basalt 9-slice StyleBoxTexture (res://assets/ui/paleo_tech/) — ZERO StyleBoxFlat.

signal closed
signal relic_purchased(relic_id: String, shard_cost: int)

const TABS: Array[String] = ["ORBS & ORIGINS", "ARCEUS PLATES", "APEX RELICS"]
const TAB_FILTERS: Array[String] = ["orbs_origin", "arceus_plates", "apex_relics"]

const ORIN_PORTRAIT_NEUTRAL: String = "res://assets/characters/bw2/portraits/archetypes/campfire_lorekeeper_neutral.png"
const ORIN_PORTRAIT_HAPPY: String = "res://assets/characters/bw2/portraits/archetypes/campfire_lorekeeper_happy.png"
const ORIN_PORTRAIT_SURPRISED: String = "res://assets/characters/bw2/portraits/archetypes/campfire_lorekeeper_surprised.png"

const ROW_SUBTITLES: Dictionary = {
	"red_orb":              "Primal Groudon · Desolate Land",
	"blue_orb":             "Primal Kyogre · Primordial Sea",
	"jade_orb":             "Rayquaza · Ozone Core",
	"adamant_crystal":      "Dialga-Origin · +20% Dragon/Steel",
	"lustrous_globe":       "Palkia-Origin · +20% Water/Dragon",
	"griseous_core":        "Giratina-Origin · +20% Ghost/Dragon",
	"mewtwonite_x":         "Mega Mewtwo X · PRML Surge",
	"mewtwonite_y":         "Mega Mewtwo Y · PRML Surge",
	"ultranecrozium_z":     "Ultra Necrozma · Ultra Burst",
	"ultranecrozium_relic": "Ultra Necrozma · Ultra Burst",
	"suppressor_armor":     "Armored Mewtwo · Crit Immune",
	"shadow_core":          "Corrupted Rift · Shadow Toggle",
	"flame_plate":          "Arceus · +20% Fire Multitype",
	"splash_plate":         "Arceus · +20% Water Multitype",
	"zap_plate":            "Arceus · +20% Electric Multitype",
	"meadow_plate":         "Arceus · +20% Grass Multitype",
	"icicle_plate":         "Arceus · +20% Ice Multitype",
	"fist_plate":           "Arceus · +20% Fighting Multitype",
	"toxic_plate":          "Arceus · +20% Poison Multitype",
	"earth_plate":          "Arceus · +20% Ground Multitype",
	"sky_plate":            "Arceus · +20% Flying Multitype",
	"mind_plate":           "Arceus · +20% Psychic Multitype",
	"insect_plate":         "Arceus · +20% Bug Multitype",
	"stone_plate":          "Arceus · +20% Rock Multitype",
	"spooky_plate":         "Arceus · +20% Ghost Multitype",
	"draco_plate":          "Arceus · +20% Dragon Multitype",
	"dread_plate":          "Arceus · +20% Dark Multitype",
	"iron_plate":           "Arceus · +20% Steel Multitype",
	"pixie_plate":          "Arceus · +20% Fairy Multitype",
}

const RELIC_GLOW_COLORS: Dictionary = {
	"red_orb":              Color("#FF4824"),
	"blue_orb":             Color("#32A6FF"),
	"jade_orb":             Color("#3CE890"),
	"adamant_crystal":      Color("#58D4FF"),
	"lustrous_globe":       Color("#F478DF"),
	"griseous_core":        Color("#D84298"),
	"mewtwonite_x":         Color("#58B4FF"),
	"mewtwonite_y":         Color("#F268D4"),
	"ultranecrozium_z":     Color("#FFF068"),
	"ultranecrozium_relic": Color("#FFE054"),
	"suppressor_armor":     Color("#62E8FF"),
	"shadow_core":          Color("#B848FF"),
}

@export var pixel_font: Font
@export var hide_locked_entries: bool = false

var active_tab: int = 0
var _tab_btns: Array[Button] = []
var _row_panels: Array[PanelContainer] = []
var _visible_entries: Array[Dictionary] = []
var _sel_idx: int = 0
var _displayed_shards: int = 0
var _shard_tween: Tween = null
var _pedestal_tween: Tween = null

var _list_scroll: ScrollContainer = null
var _list_box: VBoxContainer = null
var _shards_lbl: Label = null
var _dex_lbl: Label = null

# Right-hand Glowing Amber Pedestal Preview widgets
var _pedestal_stage: Control = null
var _pedestal_glow: TextureRect = null
var _pedestal_reflect_stripe: ColorRect = null
var _pedestal_flash: ColorRect = null
var _pedestal_icon_wrap: Control = null
var _pedestal_icon: TextureRect = null
var _pedestal_lock_icon: TextureRect = null
var _preview_name_lbl: Label = null
var _preview_meta_lbl: Label = null
var _preview_desc_lbl: Label = null
var _trade_btn: Button = null
var _pedestal_bob_time: float = 0.0
var _pedestal_unlocked_active: bool = true
var _pedestal_base_glow_col: Color = Color("#F4A236")
var _radial_glow_tex: ImageTexture = null

# Bottom Archivist Basil Dialogue Strip
var _orin_portrait: TextureRect = null
var _status_lbl: Label = null

var _padlock_tex: ImageTexture = null
var _shard_ico_tex: ImageTexture = null
var _star_tex: ImageTexture = null


func _ready() -> void:
	layer = 86
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.push_modal_overlay(self)
	_displayed_shards = GameState.get_relic_shards() if GameState != null else 0
	_padlock_tex = _build_padlock_texture()
	_shard_ico_tex = _build_shard_icon_texture()
	_star_tex = _build_star_spark_texture()
	_radial_glow_tex = _build_radial_glow_texture()
	_build_ui()
	_refresh_all()
	_set_orin_dialogue(
		"Welcome to the East Wing Vault. Present Relic Shards to unseal any artifact registered in your Paleodex.",
		ORIN_PORTRAIT_NEUTRAL,
		Color("#EFE4CC")
	)


func _process(delta: float) -> void:
	_pedestal_bob_time += delta
	if is_instance_valid(_pedestal_icon):
		if _pedestal_unlocked_active:
			# Crisp integer-snapped 2px vertical hover bob on the showcase pedestal
			var bob_px: float = roundf(sin(_pedestal_bob_time * 2.5) * 2.0)
			_pedestal_icon.position.y = bob_px
		else:
			_pedestal_icon.position.y = 0.0
	if is_instance_valid(_pedestal_glow) and _pedestal_unlocked_active:
		var pulse: float = 0.88 + sin(_pedestal_bob_time * 2.5) * 0.12
		_pedestal_glow.modulate = Color(
			_pedestal_base_glow_col.r,
			_pedestal_base_glow_col.g,
			_pedestal_base_glow_col.b,
			clampf(0.58 * pulse, 0.25, 0.72)
		)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_shop()
		return
	if event.is_action_pressed("ui_accept"):
		if _sel_idx >= 0 and _sel_idx < _visible_entries.size():
			get_viewport().set_input_as_handled()
			_attempt_trade_selected()
			return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_Q, KEY_LEFT, KEY_A:
					get_viewport().set_input_as_handled()
					set_tab((active_tab - 1 + TABS.size()) % TABS.size())
				KEY_TAB, KEY_RIGHT, KEY_D:
					get_viewport().set_input_as_handled()
					set_tab((active_tab + 1) % TABS.size())
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					_step_selection(-1)
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					_step_selection(1)
				KEY_E:
					if _sel_idx >= 0 and _sel_idx < _visible_entries.size():
						get_viewport().set_input_as_handled()
						_attempt_trade_selected()


func set_tab(idx: int) -> void:
	active_tab = clampi(idx, 0, TABS.size() - 1)
	_sel_idx = 0
	if AudioManager != null:
		AudioManager.play_sfx("ui_tab_switch", 0.02, -4.0)
	_refresh_all()
	match active_tab:
		0:
			_set_orin_dialogue("Legendary Orbs & Origin Relics — each awakens only once its sovereign enters your Paleodex.", ORIN_PORTRAIT_NEUTRAL, Color("#EFE4CC"))
		1:
			_set_orin_dialogue("All seventeen Multitype Plates, carved from primordial strata to attune Arceus.", ORIN_PORTRAIT_NEUTRAL, Color("#EFE4CC"))
		2:
			_set_orin_dialogue("Apex Relics forged for Mewtwo and Necrozma's ultimate Primal Resonance surges.", ORIN_PORTRAIT_NEUTRAL, Color("#EFE4CC"))


func select_entry_by_id(relic_id: String) -> bool:
	var key := relic_id.strip_edges().to_lower()
	for i in range(_visible_entries.size()):
		if str(_visible_entries[i].get("relic_id", "")) == key:
			_select_index(i, false)
			return true
	return false


func close_shop() -> void:
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func get_visible_antiquarian_entries() -> Array[Dictionary]:
	var filt := TAB_FILTERS[clampi(active_tab, 0, TAB_FILTERS.size() - 1)]
	return RelicDistributionDB.get_antiquarian_relic_entries(filt, not hide_locked_entries)


func _attempt_trade_selected() -> void:
	if _sel_idx < 0 or _sel_idx >= _visible_entries.size():
		return
	var entry: Dictionary = _visible_entries[_sel_idx]
	purchase_relic(str(entry.get("relic_id", "")), true)


func buy_beast_orb(qty: int = 1, auto_save: bool = true) -> Dictionary:
	var before := GameState.get_relic_shards() if GameState != null else 0
	var res := GameState.buy_beast_orb(qty, auto_save)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("sfx_iron_clang", 0.02, -3.5)
			AudioManager.play_sfx("item_pickup", 0.02, -2.5)
		_animate_shard_wallet(before, GameState.get_relic_shards())
		_flash_pedestal_gold()
		_refresh_all()
		_set_orin_dialogue(
			"Purchased %dx BEAST ORB for %d Relic Shards! (5.0x catch rate on Ultra Beasts, 0.2x on others)." % [qty, int(res.get("cost", qty * 2))],
			ORIN_PORTRAIT_HAPPY,
			Color("#7CF0A8")
		)
	else:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
		_set_orin_dialogue(
			"Need %d Relic Shards for a Beast Orb (have %d)." % [qty * 2, GameState.get_relic_shards()],
			ORIN_PORTRAIT_SURPRISED,
			Color("#F2887A")
		)
	return res


func buy_booster_energy(qty: int = 1, auto_save: bool = true) -> Dictionary:
	var before := GameState.get_relic_shards() if GameState != null else 0
	var res := GameState.buy_booster_energy(qty, auto_save)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("sfx_iron_clang", 0.02, -3.5)
			AudioManager.play_sfx("item_pickup", 0.02, -2.5)
		_animate_shard_wallet(before, GameState.get_relic_shards())
		_flash_pedestal_gold()
		_refresh_all()
		_set_orin_dialogue(
			"Purchased %dx BOOSTER ENERGY for %d Relic Shards! Activates Protosynthesis on entry until switched out." % [qty, int(res.get("cost", qty * 4))],
			ORIN_PORTRAIT_HAPPY,
			Color("#FFE278")
		)
	else:
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
		_set_orin_dialogue(
			"Need %d Relic Shards for Booster Energy (have %d)." % [qty * 4, GameState.get_relic_shards()],
			ORIN_PORTRAIT_SURPRISED,
			Color("#F2887A")
		)
	return res


func purchase_relic(relic_id: String, auto_save: bool = true) -> Dictionary:
	var entry := RelicDistributionDB.get_entry(relic_id)
	var cost := int(entry.get("price_relic_shards", 0))
	var shards_before := GameState.get_relic_shards() if GameState != null else 0
	var res := GameState.buy_antiquarian_relic(relic_id, cost, auto_save)
	if bool(res.get("ok", false)):
		var shards_after := GameState.get_relic_shards()
		# Bronze-anvil chime SFX + harmonic shimmer!
		if AudioManager != null:
			AudioManager.play_sfx("sfx_iron_clang", 0.02, -3.0)
			AudioManager.play_sfx("shiny_chime", 0.04, -2.5)
		var dname := str(res.get("display_name", relic_id.replace("_", " ").capitalize())).to_upper()
		_animate_shard_wallet(shards_before, shards_after)
		_refresh_all(relic_id)
		_flash_pedestal_gold()
		_set_orin_dialogue(
			"Splendid trade! The %s is unsealed for %d Relic Shards and safely stowed in your Bag." % [dname, cost],
			ORIN_PORTRAIT_HAPPY,
			Color("#7CF0A8")
		)
		relic_purchased.emit(relic_id, cost)
	else:
		var reason := str(res.get("reason", "error"))
		if AudioManager != null:
			AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
		match reason:
			"species_unregistered":
				var sp := str(res.get("required_species_id", "LEGENDARY")).replace("_", " ").to_upper()
				_set_orin_dialogue(
					"Still sealed! REGISTER %s IN PALEODEX TO UNLOCK this ancient relic." % sp,
					ORIN_PORTRAIT_SURPRISED,
					Color("#F2887A")
				)
			"corrupted_rift_locked":
				_set_orin_dialogue(
					"Sealed! Clear ECHOES OF THE ACCORD to open the Corrupted Rift and unlock the Shadow Core.",
					ORIN_PORTRAIT_SURPRISED,
					Color("#F2887A")
				)
			"ultra_necrozma_locked":
				_set_orin_dialogue(
					"Sealed! Defeat ULTRA NECROZMA atop Megalo Tower Summit to unseal this blinding prism relic.",
					ORIN_PORTRAIT_SURPRISED,
					Color("#F2887A")
				)
			"already_owned":
				_set_orin_dialogue(
					"You already hold this one-of-a-kind artifact in your Bag or equipped on a partner!",
					ORIN_PORTRAIT_NEUTRAL,
					Color("#FFE278")
				)
			"insufficient_shards":
				_set_orin_dialogue(
					"Short on Relic Shards — you need %d (have %d). Challenge Wild Alphas or Triple Bosses!" % [cost, GameState.get_relic_shards()],
					ORIN_PORTRAIT_SURPRISED,
					Color("#F2887A")
				)
			_:
				_set_orin_dialogue("Unable to complete trade (%s)." % reason, ORIN_PORTRAIT_SURPRISED, Color("#F2887A"))
	return res


func _animate_shard_wallet(from_val: int, to_val: int) -> void:
	if is_instance_valid(_shard_tween):
		_shard_tween.kill()
		_shard_tween = null
	_displayed_shards = from_val
	if not is_instance_valid(_shards_lbl):
		_displayed_shards = to_val
		return
	if from_val == to_val or not is_inside_tree():
		_displayed_shards = to_val
		_shards_lbl.text = "%d SHARDS" % to_val
		return
	_shard_tween = create_tween()
	_shard_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_shard_tween.tween_method(
		func(v: float) -> void:
			_displayed_shards = int(roundf(v))
			if is_instance_valid(_shards_lbl):
				_shards_lbl.text = "%d SHARDS" % _displayed_shards
	, float(from_val), float(to_val), 0.36)
	_shard_tween.tween_callback(func() -> void:
		_displayed_shards = to_val
		if is_instance_valid(_shards_lbl):
			_shards_lbl.text = "%d SHARDS" % to_val
	)


func _flash_pedestal_gold() -> void:
	if not is_instance_valid(_pedestal_stage):
		return
	if is_instance_valid(_pedestal_tween):
		_pedestal_tween.kill()
		_pedestal_tween = null
	if is_instance_valid(_pedestal_flash):
		_pedestal_flash.color = Color(1.0, 0.90, 0.45, 0.88)
		_pedestal_tween = create_tween()
		_pedestal_tween.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_pedestal_tween.tween_property(_pedestal_flash, "color:a", 0.0, 0.55)
	# Nearest-neighbor golden star sparks radiating from the pedestal!
	var center := _pedestal_stage.size * 0.5
	if center.x < 8.0:
		center = Vector2(54.0, 24.0)
	for i in range(6):
		var sp := TextureRect.new()
		sp.texture = _star_tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.custom_minimum_size = Vector2(7.0, 7.0)
		sp.size = Vector2(7.0, 7.0)
		sp.position = center - Vector2(3.5, 3.5)
		sp.modulate = Color("#FFF4B8") if (i % 2 == 0) else Color("#F4A236")
		_pedestal_stage.add_child(sp)
		var ang := (float(i) / 6.0) * TAU + 0.35
		var dst := center + Vector2(cos(ang) * 26.0, sin(ang) * 18.0) - Vector2(3.5, 3.5)
		var stw := sp.create_tween()
		stw.set_parallel(true)
		stw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		stw.tween_property(sp, "position", dst.round(), 0.45)
		stw.tween_property(sp, "modulate:a", 0.0, 0.48)
		stw.chain().tween_callback(sp.queue_free)


func _step_selection(delta: int) -> void:
	if _visible_entries.is_empty():
		return
	var nxt := posmod(_sel_idx + delta, _visible_entries.size())
	_select_index(nxt, true)


func _select_index(idx: int, play_sfx: bool = true) -> void:
	if _visible_entries.is_empty():
		return
	_sel_idx = clampi(idx, 0, _visible_entries.size() - 1)
	if play_sfx and AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	_refresh_row_highlights()
	_refresh_pedestal_preview()
	if is_instance_valid(_list_scroll) and _sel_idx < _row_panels.size():
		var rp := _row_panels[_sel_idx]
		if is_instance_valid(rp):
			_list_scroll.ensure_control_visible(rp)


func _build_ui() -> void:
	var root := Control.new()
	root.name = "RelicAntiquarianRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_theme(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.72)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var frame := PanelContainer.new()
	frame.name = "RelicAntiquarianFrame"
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 7.0, 9.0, 7.0))
	margin.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	frame.add_child(vb)

	# 1. Header Bar (Title + Paleodex Counter + Shard Wallet + Quick-Buy + Close)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 3)
	vb.add_child(hdr)

	var spark := TextureRect.new()
	spark.texture = MesozoicUIStyle.make_amber_spark4_icon(8)
	spark.custom_minimum_size = Vector2(8.0, 8.0)
	spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hdr.add_child(spark)

	var title := Label.new()
	title.name = "RelicAntiquarianTitle"
	title.text = "KINDLE MUSEUM · RELIC ANTIQUARIAN"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(title, 5, Color("#FFE278"))
	hdr.add_child(title)

	_dex_lbl = Label.new()
	_dex_lbl.name = "AntiquarianPaleodexCountLabel"
	_style_label(_dex_lbl, 4, Color("#DEC596"))
	hdr.add_child(_dex_lbl)

	var shard_pill := PanelContainer.new()
	shard_pill.name = "RelicShardWalletPill"
	shard_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shard_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 2.0, 4.0, 2.0))
	hdr.add_child(shard_pill)

	var sh_hb := HBoxContainer.new()
	sh_hb.add_theme_constant_override("separation", 2)
	shard_pill.add_child(sh_hb)

	var sh_ico := TextureRect.new()
	sh_ico.texture = _shard_ico_tex
	sh_ico.custom_minimum_size = Vector2(7.0, 7.0)
	sh_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sh_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sh_hb.add_child(sh_ico)

	_shards_lbl = Label.new()
	_shards_lbl.name = "RelicShardWalletLabel"
	_shards_lbl.text = "%d SHARDS" % _displayed_shards
	_style_label(_shards_lbl, 4, Color("#FFCA54"))
	sh_hb.add_child(_shards_lbl)

	var beast_orb_btn := Button.new()
	beast_orb_btn.name = "AntiquarianBuyBeastOrbButton"
	beast_orb_btn.text = "+BEAST (2)"
	beast_orb_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	beast_orb_btn.add_theme_font_override("font", pixel_font)
	beast_orb_btn.add_theme_font_size_override("font_size", 4)
	beast_orb_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 9.0, 2.0, 9.0, 2.0))
	beast_orb_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 9.0, 2.0, 9.0, 2.0))
	beast_orb_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 9.0, 2.0, 9.0, 2.0))
	beast_orb_btn.add_theme_color_override("font_color", Color("#FFF3D0"))
	beast_orb_btn.pressed.connect(func() -> void: buy_beast_orb(1, true))
	hdr.add_child(beast_orb_btn)

	var booster_btn := Button.new()
	booster_btn.name = "AntiquarianBuyBoosterEnergyButton"
	booster_btn.text = "+BOOST (4)"
	booster_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	booster_btn.add_theme_font_override("font", pixel_font)
	booster_btn.add_theme_font_size_override("font_size", 4)
	booster_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 9.0, 2.0, 9.0, 2.0))
	booster_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 9.0, 2.0, 9.0, 2.0))
	booster_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 9.0, 2.0, 9.0, 2.0))
	booster_btn.add_theme_color_override("font_color", Color("#F2EAD3"))
	booster_btn.pressed.connect(func() -> void: buy_booster_energy(1, true))
	hdr.add_child(booster_btn)

	var close_btn := Button.new()
	close_btn.name = "RelicAntiquarianCloseButton"
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(36.0, 14.0)
	close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	close_btn.add_theme_font_override("font", pixel_font)
	close_btn.add_theme_font_size_override("font_size", 5)
	close_btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 6.0, 2.0, 6.0, 2.0))
	close_btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
	close_btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 6.0, 2.0, 6.0, 2.0))
	close_btn.add_theme_color_override("font_color", Color("#FFE8D8"))
	close_btn.pressed.connect(close_shop)
	hdr.add_child(close_btn)

	# 2. 3-Tab Catalog Bar: ORBS & ORIGINS | ARCEUS PLATES | APEX RELICS
	var tab_row := HBoxContainer.new()
	tab_row.name = "AntiquarianTabBar"
	tab_row.add_theme_constant_override("separation", 4)
	vb.add_child(tab_row)
	_tab_btns.clear()
	for i in range(TABS.size()):
		var tb := Button.new()
		tb.name = "AntiquarianTab_%d" % i
		tb.text = TABS[i]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ci := i
		tb.pressed.connect(func() -> void: set_tab(ci))
		tab_row.add_child(tb)
		_tab_btns.append(tb)

	# 3. Main Split: Scrollable Catalog (Left) + Amber Pedestal Preview & Trade Panel (Right)
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 5)
	vb.add_child(split)

	var tray := PanelContainer.new()
	tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, MesozoicUIStyle.COL_BRONZE_DIM))
	split.add_child(tray)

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
	_list_box.name = "RelicAntiquarianList"
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	list_pad.add_child(_list_box)

	# Right Pane: Amber Pedestal Preview + Details + Trade Action
	var preview_panel := PanelContainer.new()
	preview_panel.name = "AmberPedestalPreviewPanel"
	preview_panel.custom_minimum_size = Vector2(124.0, 0.0)
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 6.0, 5.0, 6.0, 5.0))
	split.add_child(preview_panel)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 3)
	preview_panel.add_child(p_vb)

	# Glowing Amber Display Pedestal Stage
	var ped_frame := PanelContainer.new()
	ped_frame.name = "AmberPedestalFrame"
	ped_frame.custom_minimum_size = Vector2(0.0, 56.0)
	ped_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ped_frame.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 3.0, 3.0, 3.0, 3.0))
	p_vb.add_child(ped_frame)

	_pedestal_stage = Control.new()
	_pedestal_stage.name = "AmberPedestalStage"
	_pedestal_stage.clip_contents = true
	_pedestal_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ped_frame.add_child(_pedestal_stage)

	var ped_bg := ColorRect.new()
	ped_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ped_bg.color = Color("#111018")
	ped_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_stage.add_child(ped_bg)

	# Soft additive radial glow behind the hovered artifact (tinted to match element!)
	_pedestal_glow = TextureRect.new()
	_pedestal_glow.name = "PedestalRadialGlow"
	_pedestal_glow.texture = _radial_glow_tex
	_pedestal_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pedestal_glow.offset_bottom = -6.0
	_pedestal_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pedestal_glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pedestal_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pedestal_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_pedestal_glow.material = add_mat
	_pedestal_glow.modulate = Color(0.95, 0.66, 0.22, 0.52)
	_pedestal_stage.add_child(_pedestal_glow)

	# Layered carved bronze pedestal plinth
	var ped_plinth_base := ColorRect.new()
	ped_plinth_base.anchor_left = 0.18
	ped_plinth_base.anchor_right = 0.82
	ped_plinth_base.anchor_top = 0.86
	ped_plinth_base.anchor_bottom = 0.98
	ped_plinth_base.color = Color("#46301B")
	ped_plinth_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_stage.add_child(ped_plinth_base)

	var ped_plinth := ColorRect.new()
	ped_plinth.anchor_left = 0.22
	ped_plinth.anchor_right = 0.78
	ped_plinth.anchor_top = 0.79
	ped_plinth.anchor_bottom = 0.89
	ped_plinth.color = Color("#6A4B2C")
	ped_plinth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_stage.add_child(ped_plinth)

	var ped_rim := ColorRect.new()
	ped_rim.anchor_left = 0.20
	ped_rim.anchor_right = 0.80
	ped_rim.anchor_top = 0.76
	ped_rim.anchor_bottom = 0.81
	ped_rim.color = Color("#C88E40")
	ped_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_stage.add_child(ped_rim)

	# Faint element-colored reflection stripe across the bronze pedestal top!
	_pedestal_reflect_stripe = ColorRect.new()
	_pedestal_reflect_stripe.name = "PedestalElementReflectStripe"
	_pedestal_reflect_stripe.anchor_left = 0.30
	_pedestal_reflect_stripe.anchor_right = 0.70
	_pedestal_reflect_stripe.anchor_top = 0.77
	_pedestal_reflect_stripe.anchor_bottom = 0.80
	_pedestal_reflect_stripe.color = Color(1.0, 0.82, 0.42, 0.42)
	_pedestal_reflect_stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_stage.add_child(_pedestal_reflect_stripe)

	var ic_cc := CenterContainer.new()
	ic_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic_cc.offset_bottom = -9.0
	ic_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_stage.add_child(ic_cc)

	_pedestal_icon_wrap = Control.new()
	_pedestal_icon_wrap.name = "PedestalIconWrap"
	_pedestal_icon_wrap.custom_minimum_size = Vector2(32.0, 32.0)
	_pedestal_icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic_cc.add_child(_pedestal_icon_wrap)

	_pedestal_icon = TextureRect.new()
	_pedestal_icon.name = "PedestalPreviewIcon"
	_pedestal_icon.size = Vector2(32.0, 32.0)
	_pedestal_icon.custom_minimum_size = Vector2(32.0, 32.0)
	_pedestal_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pedestal_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pedestal_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pedestal_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_icon_wrap.add_child(_pedestal_icon)

	_pedestal_lock_icon = TextureRect.new()
	_pedestal_lock_icon.name = "PedestalPadlockOverlay"
	_pedestal_lock_icon.texture = _padlock_tex
	_pedestal_lock_icon.custom_minimum_size = Vector2(12.0, 12.0)
	_pedestal_lock_icon.anchor_left = 1.0
	_pedestal_lock_icon.anchor_right = 1.0
	_pedestal_lock_icon.anchor_top = 0.0
	_pedestal_lock_icon.anchor_bottom = 0.0
	_pedestal_lock_icon.offset_left = -15.0
	_pedestal_lock_icon.offset_right = -3.0
	_pedestal_lock_icon.offset_top = 3.0
	_pedestal_lock_icon.offset_bottom = 15.0
	_pedestal_lock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pedestal_lock_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pedestal_lock_icon.visible = false
	_pedestal_stage.add_child(_pedestal_lock_icon)

	_pedestal_flash = ColorRect.new()
	_pedestal_flash.name = "PedestalGoldFlash"
	_pedestal_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pedestal_flash.color = Color(1.0, 0.90, 0.45, 0.0)
	_pedestal_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_stage.add_child(_pedestal_flash)

	_preview_name_lbl = Label.new()
	_preview_name_lbl.name = "PedestalRelicNameLabel"
	_preview_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_name_lbl.clip_text = true
	_style_label(_preview_name_lbl, 6, Color("#FFE278"))
	p_vb.add_child(_preview_name_lbl)

	_preview_meta_lbl = Label.new()
	_preview_meta_lbl.name = "PedestalRelicMetaLabel"
	_preview_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(_preview_meta_lbl, 4, Color("#D6B984"))
	p_vb.add_child(_preview_meta_lbl)

	_preview_desc_lbl = Label.new()
	_preview_desc_lbl.name = "PedestalRelicDescLabel"
	_preview_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_preview_desc_lbl, 4, Color("#D8DFEA"))
	p_vb.add_child(_preview_desc_lbl)

	_trade_btn = Button.new()
	_trade_btn.name = "PedestalTradeButton"
	_trade_btn.custom_minimum_size = Vector2(0.0, 18.0)
	_trade_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_trade_btn.pressed.connect(_attempt_trade_selected)
	p_vb.add_child(_trade_btn)

	# 4. Bottom Archivist Basil Dialogue Strip (Carved Bronze + Basil Nearest-Neighbor Portrait!)
	var orin_bar := PanelContainer.new()
	orin_bar.name = "OrinDialogueStrip"
	orin_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	orin_bar.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 6.0, 4.0, 6.0, 4.0))
	vb.add_child(orin_bar)

	var o_hb := HBoxContainer.new()
	o_hb.add_theme_constant_override("separation", 6)
	orin_bar.add_child(o_hb)

	var o_bezel := PanelContainer.new()
	o_bezel.name = "OrinPortraitBezel"
	o_bezel.custom_minimum_size = Vector2(28.0, 28.0)
	o_bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	o_bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	o_bezel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber", 2.0, 2.0, 2.0, 2.0))
	o_hb.add_child(o_bezel)

	_orin_portrait = TextureRect.new()
	_orin_portrait.name = "OrinPortraitRect"
	_orin_portrait.custom_minimum_size = Vector2(24.0, 24.0)
	_orin_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_orin_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_orin_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists(ORIN_PORTRAIT_NEUTRAL):
		_orin_portrait.texture = ResourceLoader.load(ORIN_PORTRAIT_NEUTRAL) as Texture2D
	o_bezel.add_child(_orin_portrait)

	var o_vb := VBoxContainer.new()
	o_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	o_vb.add_theme_constant_override("separation", 1)
	o_hb.add_child(o_vb)

	var o_hdr := Label.new()
	o_hdr.text = "ARCHIVIST BASIL · EAST WING CURATOR"
	_style_label(o_hdr, 5, Color("#FFE278"))
	o_vb.add_child(o_hdr)

	_status_lbl = Label.new()
	_status_lbl.name = "RelicAntiquarianStatus"
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(_status_lbl, 4, Color("#EFE4CC"))
	o_vb.add_child(_status_lbl)


func _refresh_all(keep_relic_id: String = "") -> void:
	var all_entries := RelicDistributionDB.get_antiquarian_relic_entries("all", true)
	var unsealed_cnt := 0
	for ae in all_entries:
		if bool(ae.get("unlocked", false)):
			unsealed_cnt += 1

	if is_instance_valid(_dex_lbl):
		_dex_lbl.text = "%d/%d" % [unsealed_cnt, all_entries.size()]
		_dex_lbl.tooltip_text = "%d/%d Unsealed" % [unsealed_cnt, all_entries.size()]
	if is_instance_valid(_shards_lbl) and not is_instance_valid(_shard_tween):
		_displayed_shards = GameState.get_relic_shards() if GameState != null else 0
		_shards_lbl.text = "%d SHARDS" % _displayed_shards

	for i in range(_tab_btns.size()):
		MesozoicUIStyle.style_bronze_button(_tab_btns[i], pixel_font, 5, i == active_tab, false)

	if not is_instance_valid(_list_box):
		return
	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()
	_row_panels.clear()
	_visible_entries = get_visible_antiquarian_entries()

	var target_idx := clampi(_sel_idx, 0, maxi(0, _visible_entries.size() - 1))
	for i in range(_visible_entries.size()):
		var rel_e: Dictionary = _visible_entries[i]
		if not keep_relic_id.is_empty() and str(rel_e.get("relic_id", "")) == keep_relic_id:
			target_idx = i
		_add_antiquarian_row(rel_e, i)

	_sel_idx = target_idx
	_refresh_row_highlights()
	_refresh_pedestal_preview()


func _is_relic_entry_unlocked(rel_e: Dictionary) -> bool:
	var rel_id := str(rel_e.get("relic_id", "")).strip_edges().to_lower()
	if bool(rel_e.get("requires_ultra_necrozma_defeat", false)) or rel_id in ["ultranecrozium_z", "ultranecrozium_relic"]:
		if GameState == null or not bool(GameState.get_flag("ultra_necrozma_defeated", false)):
			return false
	var req_sp := str(rel_e.get("required_species_id", ""))
	if GameState != null and not req_sp.is_empty():
		return GameState.is_species_registered(req_sp)
	return bool(rel_e.get("unlocked", false))


func _add_antiquarian_row(rel_e: Dictionary, idx: int) -> void:
	var rel_id := str(rel_e["relic_id"])
	var shard_cost := int(rel_e["price_relic_shards"])
	var req_sp := str(rel_e.get("required_species_id", ""))
	var req_sp_up := req_sp.replace("_", " ").to_upper()
	var ultra_locked := (bool(rel_e.get("requires_ultra_necrozma_defeat", false)) or rel_id in ["ultranecrozium_z", "ultranecrozium_relic"]) and (GameState == null or not bool(GameState.get_flag("ultra_necrozma_defeated", false)))
	var unlocked := _is_relic_entry_unlocked(rel_e)
	var is_owned := GameState.has_relic_in_bag_or_party(rel_id)

	var row := PanelContainer.new()
	row.name = "AntiquarianRow_%s" % rel_id
	row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.set_meta("unlocked", unlocked)
	row.set_meta("owned", is_owned)
	if not unlocked:
		row.modulate = Color(0.76, 0.78, 0.84, 0.90)

	var cap_idx := idx
	row.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var already := (_sel_idx == cap_idx)
			_select_index(cap_idx, true)
			if already or (ev as InputEventMouseButton).double_click:
				_attempt_trade_selected()
	)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hb)

	# Icon Bezel with Pixel Padlock Overlay when Paleodex-locked!
	var bezel := PanelContainer.new()
	bezel.custom_minimum_size = Vector2(20.0, 20.0)
	bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber" if unlocked else "recessed_slate_pill", 2.0, 2.0, 2.0, 2.0)
	)
	hb.add_child(bezel)

	var ico_wrap := Control.new()
	ico_wrap.custom_minimum_size = Vector2(16.0, 16.0)
	ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.add_child(ico_wrap)

	var ico := TextureRect.new()
	var rtex := RelicManager.get_relic_icon_texture(rel_id)
	ico.texture = rtex if rtex != null else HD2DMenuIcons.get_item_preview_icon(rel_id, "RELICS", Color("#F4A236"))
	ico.set_anchors_preset(Control.PRESET_FULL_RECT)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not unlocked:
		ico.modulate = Color(0.38, 0.40, 0.48, 0.72)
	ico_wrap.add_child(ico)

	if not unlocked:
		var lock_ov := TextureRect.new()
		lock_ov.name = "RowPadlockIcon"
		lock_ov.texture = _padlock_tex
		lock_ov.position = Vector2(7.0, 6.0)
		lock_ov.size = Vector2(9.0, 9.0)
		lock_ov.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock_ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lock_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico_wrap.add_child(lock_ov)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 1)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top)

	var nm := Label.new()
	nm.text = str(rel_e["display_name"]).to_upper()
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label(nm, 5, Color("#F6EFE2") if unlocked else Color("#BCC6D6"))
	top.add_child(nm)
	row.set_meta("nm_lbl", nm)

	if not req_sp_up.is_empty():
		var sp_lbl := Label.new()
		sp_lbl.text = "[%s]" % req_sp_up
		sp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label(sp_lbl, 4, Color("#F4C86A") if unlocked else Color("#F09488"))
		top.add_child(sp_lbl)
		row.set_meta("sp_lbl", sp_lbl)

	var sub := Label.new()
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if unlocked:
		sub.text = _get_short_row_subtitle(rel_id, str(rel_e["desc"]))
		_style_label(sub, 4, Color("#B4C4D8"))
	else:
		sub.name = "PaleodexLockMessage"
		sub.text = "DEFEAT ULTRA NECROZMA AT MEGALO TOWER TO UNLOCK" if ultra_locked else ("REGISTER %s IN PALEODEX TO UNLOCK" % req_sp_up)
		_style_label(sub, 4, Color("#F29A8E"))
	info.add_child(sub)
	row.set_meta("sub_lbl", sub)

	# Right-hand Status / Cost Badge
	var badge := PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.custom_minimum_size = Vector2(46.0, 14.0)
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 2.0, 4.0, 2.0))
	hb.add_child(badge)

	var b_lbl := Label.new()
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_owned:
		badge.name = "AntiquarianOwnedBadge"
		b_lbl.text = "OWNED"
		_style_label(b_lbl, 4, Color("#62EE98"))
	elif not unlocked:
		b_lbl.text = "LOCKED"
		_style_label(b_lbl, 4, Color("#D87872"))
	else:
		var can_afford := (GameState.get_relic_shards() >= shard_cost) if GameState != null else false
		b_lbl.text = "%d SHARDS" % shard_cost
		_style_label(b_lbl, 4, Color("#FFCA54") if can_afford else Color("#E4847A"))
	badge.add_child(b_lbl)

	_row_panels.append(row)
	_list_box.add_child(row)


func _refresh_row_highlights() -> void:
	for i in range(_row_panels.size()):
		var rp := _row_panels[i]
		if not is_instance_valid(rp):
			continue
		var is_sel := (i == _sel_idx)
		var unlocked := bool(rp.get_meta("unlocked", false))
		var owned := bool(rp.get_meta("owned", false))
		var style_name := "plaque_amber_selected" if is_sel else ("plaque_slate_row" if (unlocked and not owned) else "recessed_slate_pill")
		rp.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox(style_name, 5.0, 3.0, 5.0, 3.0))
		rp.modulate = Color.WHITE if (unlocked or is_sel) else Color(0.86, 0.88, 0.92, 0.96)
		var nm_lbl: Label = (rp.get_meta("nm_lbl") as Label) if rp.has_meta("nm_lbl") else null
		if is_instance_valid(nm_lbl):
			nm_lbl.add_theme_color_override("font_color", Color("#FFF8E4") if is_sel else (Color("#F6EFE2") if unlocked else Color("#BCC6D6")))
		var sp_lbl: Label = (rp.get_meta("sp_lbl") as Label) if rp.has_meta("sp_lbl") else null
		if is_instance_valid(sp_lbl):
			sp_lbl.add_theme_color_override("font_color", Color("#FFE892") if is_sel else (Color("#F4C86A") if unlocked else Color("#F09488")))
		var sub_lbl: Label = (rp.get_meta("sub_lbl") as Label) if rp.has_meta("sub_lbl") else null
		if is_instance_valid(sub_lbl):
			sub_lbl.add_theme_color_override("font_color", Color("#FFF0D4") if is_sel else (Color("#B4C4D8") if unlocked else Color("#F29A8E")))


func _refresh_pedestal_preview() -> void:
	if _visible_entries.is_empty() or _sel_idx < 0 or _sel_idx >= _visible_entries.size():
		if is_instance_valid(_preview_name_lbl):
			_preview_name_lbl.text = "NO RELICS"
		return

	var rel_e: Dictionary = _visible_entries[_sel_idx]
	var rel_id := str(rel_e["relic_id"])
	var shard_cost := int(rel_e["price_relic_shards"])
	var req_sp := str(rel_e.get("required_species_id", ""))
	var req_sp_up := req_sp.replace("_", " ").to_upper()
	var ultra_locked := (bool(rel_e.get("requires_ultra_necrozma_defeat", false)) or rel_id in ["ultranecrozium_z", "ultranecrozium_relic"]) and (GameState == null or not bool(GameState.get_flag("ultra_necrozma_defeated", false)))
	var unlocked := _is_relic_entry_unlocked(rel_e)
	var is_owned := GameState.has_relic_in_bag_or_party(rel_id)
	var can_afford := (GameState.get_relic_shards() >= shard_cost) if GameState != null else false

	if is_instance_valid(_pedestal_icon):
		var rtex := RelicManager.get_relic_icon_texture(rel_id)
		_pedestal_icon.texture = rtex if rtex != null else HD2DMenuIcons.get_item_preview_icon(rel_id, "RELICS", Color("#F4A236"))
		_pedestal_icon.modulate = Color.WHITE if unlocked else Color(0.35, 0.37, 0.44, 0.72)
	if is_instance_valid(_pedestal_lock_icon):
		_pedestal_lock_icon.visible = not unlocked
	_pedestal_unlocked_active = unlocked
	var elem_col: Color = _resolve_relic_element_color(rel_id)
	_pedestal_base_glow_col = elem_col
	if is_instance_valid(_pedestal_glow):
		if unlocked:
			_pedestal_glow.modulate = Color(elem_col.r, elem_col.g, elem_col.b, 0.58)
		else:
			_pedestal_glow.modulate = Color(0.32, 0.36, 0.46, 0.20)
	if is_instance_valid(_pedestal_reflect_stripe):
		if unlocked:
			_pedestal_reflect_stripe.color = Color(
				lerpf(elem_col.r, 1.0, 0.25),
				lerpf(elem_col.g, 1.0, 0.25),
				lerpf(elem_col.b, 1.0, 0.25),
				0.52
			)
		else:
			_pedestal_reflect_stripe.color = Color(0.42, 0.44, 0.52, 0.16)

	if is_instance_valid(_preview_name_lbl):
		_preview_name_lbl.text = str(rel_e["display_name"]).to_upper()
		_preview_name_lbl.add_theme_color_override("font_color", Color("#62EE98") if is_owned else (Color("#FFE278") if unlocked else Color("#9AA2B2")))
	if is_instance_valid(_preview_meta_lbl):
		if is_owned:
			_preview_meta_lbl.text = "OWNED · UNIQUE RELIC"
			_preview_meta_lbl.add_theme_color_override("font_color", Color("#62EE98"))
		elif not unlocked:
			_preview_meta_lbl.text = "SEALED · ULTRA NECROZMA BOSS" if ultra_locked else ("SEALED · %s" % req_sp_up)
			_preview_meta_lbl.add_theme_color_override("font_color", Color("#E4847A"))
		else:
			_preview_meta_lbl.text = "%s · %d SHARDS" % [req_sp_up, shard_cost]
			_preview_meta_lbl.add_theme_color_override("font_color", Color("#FFCA54") if can_afford else Color("#E4847A"))
	if is_instance_valid(_preview_desc_lbl):
		if unlocked:
			_preview_desc_lbl.text = str(rel_e["desc"])
			_preview_desc_lbl.add_theme_color_override("font_color", Color("#D8DFEA"))
		else:
			_preview_desc_lbl.text = "DEFEAT ULTRA NECROZMA AT MEGALO TOWER SUMMIT to unseal this blinding prism relic." if ultra_locked else ("REGISTER %s IN PALEODEX TO UNLOCK this vaulted artifact." % req_sp_up)
			_preview_desc_lbl.add_theme_color_override("font_color", Color("#E4847A"))
	if is_instance_valid(_trade_btn):
		if is_owned:
			_trade_btn.text = "OWNED"
			_trade_btn.disabled = true
			MesozoicUIStyle.style_bronze_button(_trade_btn, pixel_font, 5, false, false)
		elif not unlocked:
			_trade_btn.text = "LOCKED"
			_trade_btn.disabled = true
			MesozoicUIStyle.style_bronze_button(_trade_btn, pixel_font, 5, false, false)
		else:
			_trade_btn.text = "TRADE · %d SHARDS" % shard_cost
			_trade_btn.disabled = false
			MesozoicUIStyle.style_bronze_button(_trade_btn, pixel_font, 5, can_afford, not can_afford)


func _set_orin_dialogue(msg: String, portrait_path: String, col: Color) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)
	if is_instance_valid(_orin_portrait) and not portrait_path.is_empty() and ResourceLoader.exists(portrait_path):
		_orin_portrait.texture = ResourceLoader.load(portrait_path) as Texture2D


func _style_label(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _build_padlock_texture() -> ImageTexture:
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var steel := Color("#C8CCD8")
	var bronze := Color("#D89642")
	var dark := Color("#16141A")
	var hole := Color("#2B1F16")
	# Shackle arch
	for p in [[3,0],[4,0],[5,0],[2,1],[6,1],[2,2],[6,2],[2,3],[6,3]]:
		img.set_pixel(int(p[0]), int(p[1]), steel)
	# Padlock dark outline + bronze body
	for y in range(4, 9):
		for x in range(1, 8):
			if y == 4 or y == 8 or x == 1 or x == 7:
				img.set_pixel(x, y, dark)
			else:
				img.set_pixel(x, y, bronze)
	img.set_pixel(4, 5, hole)
	img.set_pixel(4, 6, hole)
	return ImageTexture.create_from_image(img)


func _build_shard_icon_texture() -> ImageTexture:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color("#FFF4AE")
	var mid := Color("#F4A236")
	var dk := Color("#8C521C")
	for p in [[4,0],[3,1],[4,1],[5,1],[2,2],[3,2],[4,2],[5,2],[6,2],[2,3],[3,3],[4,3],[5,3],[6,3],[2,4],[3,4],[4,4],[5,4],[3,5],[4,5],[5,5],[3,6],[4,6],[4,7]]:
		img.set_pixel(int(p[0]), int(p[1]), mid)
	for p in [[4,0],[3,1],[4,1],[3,2],[4,2],[3,3]]:
		img.set_pixel(int(p[0]), int(p[1]), hi)
	for p in [[6,2],[6,3],[5,4],[5,5],[4,6],[4,7]]:
		img.set_pixel(int(p[0]), int(p[1]), dk)
	return ImageTexture.create_from_image(img)


func _build_star_spark_texture() -> ImageTexture:
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for p in [[3,0],[3,1],[3,2],[3,3],[3,4],[3,5],[3,6],[0,3],[1,3],[2,3],[4,3],[5,3],[6,3],[2,2],[4,2],[2,4],[4,4]]:
		img.set_pixel(int(p[0]), int(p[1]), Color.WHITE)
	return ImageTexture.create_from_image(img)


func _build_radial_glow_texture() -> ImageTexture:
	var w := 64
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx := float(w - 1) * 0.5
	var cy := float(h - 1) * 0.52
	for y in range(h):
		for x in range(w):
			var nx := (float(x) - cx) / (float(w) * 0.44)
			var ny := (float(y) - cy) / (float(h) * 0.46)
			var d := sqrt(nx * nx + ny * ny)
			if d >= 1.0:
				img.set_pixel(x, y, Color(1, 1, 1, 0))
			else:
				var falloff := pow(1.0 - d, 1.85)
				# Subtle 5-step pixel quantization for crisp Gen 5 aura feel
				var qa := floorf(falloff * 7.0) / 7.0
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(qa, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _get_short_row_subtitle(rel_id: String, fallback_desc: String) -> String:
	var key := rel_id.strip_edges().to_lower()
	if ROW_SUBTITLES.has(key):
		return str(ROW_SUBTITLES[key])
	return fallback_desc


func _resolve_relic_element_color(rel_id: String) -> Color:
	var key := rel_id.strip_edges().to_lower()
	if RELIC_GLOW_COLORS.has(key):
		return RELIC_GLOW_COLORS[key] as Color
	var rdef: Dictionary = RelicManager.get_relic_data(key)
	if rdef.has("color") and rdef["color"] is Color:
		return rdef["color"] as Color
	return Color("#F4A236")


func _style_clean_bevel_header_button(btn: Button, bg: Color, border: Color, hover_bg: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 4)
	btn.add_theme_color_override("font_color", Color("#F6EED8"))
	btn.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	btn.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	btn.add_theme_color_override("font_pressed_color", Color("#FFE87A"))
	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = bg
	sb_norm.border_color = border
	sb_norm.set_border_width_all(1)
	sb_norm.border_width_bottom = 2
	sb_norm.content_margin_left = 4.0
	sb_norm.content_margin_right = 4.0
	sb_norm.content_margin_top = 2.0
	sb_norm.content_margin_bottom = 2.0
	sb_norm.anti_aliasing = false
	var sb_hi := sb_norm.duplicate() as StyleBoxFlat
	sb_hi.bg_color = hover_bg
	sb_hi.border_color = Color("#FFE278")
	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hi)
	btn.add_theme_stylebox_override("focus", sb_hi)
	btn.add_theme_stylebox_override("pressed", sb_hi)


func _style_clean_bevel_close_button(btn: Button) -> void:
	## Clean 1px crimson-bronze bevel frame matching the Summary Screen — generous padding, zero corner crowding.
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 5)
	btn.add_theme_color_override("font_color", Color("#F6E8D8"))
	btn.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	btn.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	btn.add_theme_color_override("font_pressed_color", Color("#FFE87A"))
	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = Color("#3A161C")
	sb_norm.border_color = Color("#C88A40")
	sb_norm.set_border_width_all(1)
	sb_norm.border_width_bottom = 2
	sb_norm.content_margin_left = 5.0
	sb_norm.content_margin_right = 5.0
	sb_norm.content_margin_top = 2.0
	sb_norm.content_margin_bottom = 2.0
	sb_norm.anti_aliasing = false
	var sb_hi := sb_norm.duplicate() as StyleBoxFlat
	sb_hi.bg_color = Color("#581F26")
	sb_hi.border_color = Color("#FFE278")
	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hi)
	btn.add_theme_stylebox_override("focus", sb_hi)
	btn.add_theme_stylebox_override("pressed", sb_hi)
