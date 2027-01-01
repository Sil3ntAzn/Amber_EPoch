class_name TradingPostShopPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Galvona Trading Post Shop UI (res://ui/shop_popup.gd).
## Dark storm-glass Buy / Sell / BP Exchange terminal whose inventory tiers scale
## dynamically with GameState.cleared_apex_trials.size():
##  - Recovery items, Catch Orbs, Vitamins, EV-Reducing Berries, Primal/Tech Relics,
##    Evolution Relics, and TMs (Sound-Based, Multi-Hit, Taunt, Haze, Pivot).

signal closed
signal transaction_completed(kind: String, item_id: String, quantity: int)

@export var pixel_font: Font
@export var shop_title: String = "OCHRE TOWN TECH-MART"

const MODES: Array[String] = ["BUY", "SELL", "BP EXCHANGE"]
const BUY_CATEGORIES: Array[String] = ["ALL", "RECOVERY", "ORBS", "EVS", "RELICS", "TMS"]
const BUY_QUANTITIES: Array[int] = [1, 5, 10]

const BUY_CATALOG: Array[Dictionary] = [
	# Recovery & Field Supplies
	{ "id": "potion",           "cat": "RECOVERY", "price": 200,  "min_trials": 0, "desc": "Restores 20 HP." },
	{ "id": "antidote",         "cat": "RECOVERY", "price": 100,  "min_trials": 0, "desc": "Cures Poison status." },
	{ "id": "repel",            "cat": "RECOVERY", "price": 350,  "min_trials": 0, "desc": "Repels weak wild creatures for 100 steps." },
	{ "id": "escape_rope",      "cat": "RECOVERY", "price": 550,  "min_trials": 0, "desc": "Escapes caves, ruins, and deep sanctuaries instantly." },
	{ "id": "full_heal",        "cat": "RECOVERY", "price": 500,  "min_trials": 0, "desc": "Cures all status ailments." },
	{ "id": "super_potion",     "cat": "RECOVERY", "price": 600,  "min_trials": 1, "desc": "Restores 60 HP." },
	{ "id": "revive",           "cat": "RECOVERY", "price": 1500, "min_trials": 1, "desc": "Revives fainted partner to 50% HP." },
	{ "id": "hyper_potion",     "cat": "RECOVERY", "price": 1200, "min_trials": 2, "desc": "Restores 150 HP." },
	{ "id": "max_potion",       "cat": "RECOVERY", "price": 2200, "min_trials": 4, "desc": "Fully restores HP." },
	{ "id": "full_restore",     "cat": "RECOVERY", "price": 2800, "min_trials": 5, "desc": "Fully restores HP & cures status." },
	{ "id": "max_revive",       "cat": "RECOVERY", "price": 3200, "min_trials": 6, "desc": "Revives fainted partner to 100% HP." },

	# Standard Mart Pokeballs ONLY (Core + Situational, Trial-gated; Premier Ball bonus on 10+ Pokeballs!
	# Apricorn Balls are exclusive to the Ball-Crafting Workshop; Master/Dream/Beast are special rewards.)
	{ "id": "poke_ball",        "cat": "ORBS",     "price": 200,  "min_trials": 0, "desc": "Classic red-and-white Pokeball (1.0x). Buy 10+ for a free Premier Ball!" },
	{ "id": "heal_ball",        "cat": "ORBS",     "price": 400,  "min_trials": 0, "desc": "Restores full HP & cures status immediately on catch." },
	{ "id": "nest_ball",        "cat": "ORBS",     "price": 1000, "min_trials": 0, "desc": "1x to 4x catch rate on lower-level wild creatures." },
	{ "id": "great_ball",       "cat": "ORBS",     "price": 600,  "min_trials": 1, "desc": "Blue-and-red high-performance ball (1.5x catch rate)." },
	{ "id": "quick_ball",       "cat": "ORBS",     "price": 1000, "min_trials": 1, "desc": "5x catch rate on Turn 1 / opening 15s of battle." },
	{ "id": "dusk_ball",        "cat": "ORBS",     "price": 1000, "min_trials": 1, "desc": "3x catch rate at Night or in Caves/Underground." },
	{ "id": "net_ball",         "cat": "ORBS",     "price": 1000, "min_trials": 1, "desc": "3.5x catch rate on Water- and Bug-type targets." },
	{ "id": "dive_ball",        "cat": "ORBS",     "price": 1000, "min_trials": 1, "desc": "3.5x catch rate in Aquatic/Coastal arenas or Rain." },
	{ "id": "timer_ball",       "cat": "ORBS",     "price": 1000, "min_trials": 2, "desc": "Scales 1x to 4x over longer battle durations." },
	{ "id": "repeat_ball",      "cat": "ORBS",     "price": 1000, "min_trials": 2, "desc": "3.5x catch rate on species already in your Paleodex." },
	{ "id": "luxury_ball",      "cat": "ORBS",     "price": 1500, "min_trials": 2, "desc": "Doubles Friendship/Loyalty gains at Kindle Campfire." },
	{ "id": "ultra_ball",       "cat": "ORBS",     "price": 1200, "min_trials": 3, "desc": "Charcoal-and-gold ball (2.0x catch rate)." },

	# EVs (Vitamins & EV-Reducing Berries)
	{ "id": "hp_up",            "cat": "EVS",      "price": 2000, "min_trials": 1, "desc": "+10 HP EVs." },
	{ "id": "protein",          "cat": "EVS",      "price": 2000, "min_trials": 1, "desc": "+10 ATK EVs." },
	{ "id": "iron",             "cat": "EVS",      "price": 2000, "min_trials": 1, "desc": "+10 DEF EVs." },
	{ "id": "calcium",          "cat": "EVS",      "price": 2000, "min_trials": 1, "desc": "+10 SP.ATK EVs." },
	{ "id": "zinc",             "cat": "EVS",      "price": 2000, "min_trials": 1, "desc": "+10 SP.DEF EVs." },
	{ "id": "carbos",           "cat": "EVS",      "price": 2000, "min_trials": 1, "desc": "+10 SPD EVs." },
	{ "id": "pomeg_berry",      "cat": "EVS",      "price": 400,  "min_trials": 1, "desc": "-10 HP EVs." },
	{ "id": "kelpsy_berry",     "cat": "EVS",      "price": 400,  "min_trials": 1, "desc": "-10 ATK EVs." },
	{ "id": "qualot_berry",     "cat": "EVS",      "price": 400,  "min_trials": 1, "desc": "-10 DEF EVs." },
	{ "id": "hondew_berry",     "cat": "EVS",      "price": 400,  "min_trials": 1, "desc": "-10 SP.ATK EVs." },
	{ "id": "grepa_berry",      "cat": "EVS",      "price": 400,  "min_trials": 1, "desc": "-10 SP.DEF EVs." },
	{ "id": "tamato_berry",     "cat": "EVS",      "price": 400,  "min_trials": 1, "desc": "-10 SPD EVs." },

	# Fusion Splicers & Reversers (Available from Day 1 — Infinite Fusion DNA Splicing!)
	{ "id": "dna_splicer",      "cat": "RELICS",   "price": 300,  "min_trials": 0, "desc": "Fuses two party creatures via the Fuse Crucible anywhere from your Bag." },
	{ "id": "helix_reverser",   "cat": "RELICS",   "price": 250,  "min_trials": 0, "desc": "Reverses a fused creature's Head & Body halves without losing progress." },
	{ "id": "prime_splicer",    "cat": "RELICS",   "price": 600,  "min_trials": 1, "desc": "Upgraded Super Splicer — preserves the higher level when fusing two creatures." },

	# Classic Pokémon & Ambree Evolution Stones (Celadon/Veilstone Mart style — 100% Dex obtainability!)
	{ "id": "fire_stone",       "cat": "RELICS",   "price": 2100, "min_trials": 2, "desc": "Evolves Ambree (Pyrobreon), Eevee, Vulpix, Growlithe & Termite." },
	{ "id": "water_stone",      "cat": "RELICS",   "price": 2100, "min_trials": 2, "desc": "Evolves Ambree (Maribreon), Eevee, Staryu & Shellder." },
	{ "id": "thunder_stone",    "cat": "RELICS",   "price": 2100, "min_trials": 2, "desc": "Evolves Ambree (Voltabreon), Pikachu, Eevee & Magneton." },
	{ "id": "leaf_stone",       "cat": "RELICS",   "price": 2100, "min_trials": 2, "desc": "Evolves Ambree (Florabreon), Eevee, Gloom & Exeggcute." },
	{ "id": "ice_stone",        "cat": "RELICS",   "price": 2100, "min_trials": 3, "desc": "Evolves Ambree into Cryobreon and frost-attuned species." },
	{ "id": "moon_stone",       "cat": "RELICS",   "price": 2100, "min_trials": 3, "desc": "Evolves Clefairy, Jigglypuff & Nidorino." },
	{ "id": "sun_stone",        "cat": "RELICS",   "price": 2100, "min_trials": 3, "desc": "Evolves Gloom into Bellossom and Sunkern into Sunflora." },
	{ "id": "dusk_stone",       "cat": "RELICS",   "price": 2400, "min_trials": 4, "desc": "Evolves Murkrow, Misdreavus, Lampent & Genestealth." },

	# Evolution Relics (Held Relics are dynamically sourced from res://data/held_relics_distribution.json!)
	{ "id": "ember_relic",      "cat": "RELICS",   "price": 2500, "min_trials": 2, "desc": "Evolution Relic for Kindlony." },
	{ "id": "tidal_relic",      "cat": "RELICS",   "price": 2500, "min_trials": 2, "desc": "Evolution Relic for Finnyx." },
	{ "id": "canopy_relic",     "cat": "RELICS",   "price": 2500, "min_trials": 2, "desc": "Evolution Relic for Cycylo." },
	{ "id": "amber_catalyst",   "cat": "RELICS",   "price": 4000, "min_trials": 4, "desc": "Universal Evolution Relic." },
]

const BP_CATALOG: Array[Dictionary] = [
	# Build-Tuning: Ability Capsule, Ability Patch, Nature Mints & Universal Catalyst
	# (Competitive & Paleo-Tech Held Relics are dynamically sourced from res://data/held_relics_distribution.json!)
	{ "id": "ability_capsule",  "bp": 30, "desc": "Swaps between standard abilities (including Head/Body parents for fusions)." },
	{ "id": "ability_patch",    "bp": 50, "desc": "Unlocks & equips a creature's Hidden Ability (either parent for fusions)." },
	{ "id": "adamant_mint",     "bp": 20, "desc": "Overrides stat modifiers to Adamant (+ATK / -SP.ATK)." },
	{ "id": "modest_mint",      "bp": 20, "desc": "Overrides stat modifiers to Modest (+SP.ATK / -ATK)." },
	{ "id": "jolly_mint",       "bp": 20, "desc": "Overrides stat modifiers to Jolly (+SPD / -SP.ATK)." },
	{ "id": "timid_mint",       "bp": 20, "desc": "Overrides stat modifiers to Timid (+SPD / -ATK)." },
	{ "id": "bold_mint",        "bp": 20, "desc": "Overrides stat modifiers to Bold (+DEF / -ATK)." },
	{ "id": "calm_mint",        "bp": 20, "desc": "Overrides stat modifiers to Calm (+SP.DEF / -ATK)." },
	{ "id": "impish_mint",      "bp": 20, "desc": "Overrides stat modifiers to Impish (+DEF / -SP.ATK)." },
	{ "id": "careful_mint",     "bp": 20, "desc": "Overrides stat modifiers to Careful (+SP.DEF / -SP.ATK)." },
	{ "id": "naive_mint",       "bp": 20, "desc": "Overrides stat modifiers to Naive (+SPD / -SP.DEF)." },
	{ "id": "quiet_mint",       "bp": 20, "desc": "Overrides stat modifiers to Quiet (+SP.ATK / -SPD)." },
	{ "id": "brave_mint",       "bp": 20, "desc": "Overrides stat modifiers to Brave (+ATK / -SPD)." },
	{ "id": "amber_catalyst",   "bp": 24, "desc": "Universal Evolution Relic." },
]

var _mode_idx: int = 0
var _cat_idx: int = 0
var _buy_qty_idx: int = 0
var _mode_btns: Array[Button] = []
var _cat_bar: HBoxContainer = null
var _cat_btns: Array[Button] = []
var _qty_btns: Array[Button] = []
var _list_scroll: ScrollContainer = null
var _list_box: VBoxContainer = null
var _row_action_btns: Array[Button] = []
var _selected_row_idx: int = 0
var _wallet_lbl: Label = null
var _tier_lbl: Label = null
var _feedback_lbl: Label = null
var _qty_modal: ShopQuantityModal = null


func _ready() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	layer = 78
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	if pixel_font == null:
		pixel_font = MesozoicUIStyle.get_pixel_font()
	_build_ui()
	_refresh_all()


func _input(event: InputEvent) -> void:
	if is_instance_valid(_qty_modal):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_popup()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_A, KEY_LEFT, KEY_Q:
					get_viewport().set_input_as_handled()
					set_mode((_mode_idx - 1 + MODES.size()) % MODES.size())
					return
				KEY_D, KEY_RIGHT:
					get_viewport().set_input_as_handled()
					set_mode((_mode_idx + 1) % MODES.size())
					return
				KEY_W, KEY_UP:
					get_viewport().set_input_as_handled()
					_step_row_focus(-1)
					return
				KEY_S, KEY_DOWN:
					get_viewport().set_input_as_handled()
					_step_row_focus(1)
					return
				KEY_TAB:
					if _mode_idx == 0:
						get_viewport().set_input_as_handled()
						set_buy_quantity_index((_buy_qty_idx + 1) % BUY_QUANTITIES.size())
						return
				KEY_E, KEY_ENTER, KEY_KP_ENTER:
					if _selected_row_idx >= 0 and _selected_row_idx < _row_action_btns.size():
						var b := _row_action_btns[_selected_row_idx]
						if is_instance_valid(b) and not b.disabled:
							get_viewport().set_input_as_handled()
							b.pressed.emit()
							return
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					close_popup()
				JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT:
					get_viewport().set_input_as_handled()
					set_mode((_mode_idx - 1 + MODES.size()) % MODES.size())
				JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT:
					get_viewport().set_input_as_handled()
					set_mode((_mode_idx + 1) % MODES.size())
				JOY_BUTTON_DPAD_UP:
					get_viewport().set_input_as_handled()
					_step_row_focus(-1)
				JOY_BUTTON_DPAD_DOWN:
					get_viewport().set_input_as_handled()
					_step_row_focus(1)
				JOY_BUTTON_X:
					if _mode_idx == 0:
						get_viewport().set_input_as_handled()
						set_buy_quantity_index((_buy_qty_idx + 1) % BUY_QUANTITIES.size())
				JOY_BUTTON_Y:
					if _mode_idx == 0:
						get_viewport().set_input_as_handled()
						set_buy_category((_cat_idx + 1) % BUY_CATEGORIES.size())
				JOY_BUTTON_A:
					if _selected_row_idx >= 0 and _selected_row_idx < _row_action_btns.size():
						var b := _row_action_btns[_selected_row_idx]
						if is_instance_valid(b) and not b.disabled:
							get_viewport().set_input_as_handled()
							b.pressed.emit()


func _step_row_focus(delta: int) -> void:
	if _row_action_btns.is_empty():
		return
	_selected_row_idx = posmod(_selected_row_idx + delta, _row_action_btns.size())
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -5.0)
	var b := _row_action_btns[_selected_row_idx]
	if is_instance_valid(b):
		b.grab_focus()
		if is_instance_valid(_list_scroll):
			var row_node := b.get_parent().get_parent() as Control
			if is_instance_valid(row_node):
				_list_scroll.ensure_control_visible(row_node)


func set_buy_quantity_index(idx: int) -> void:
	_buy_qty_idx = clampi(idx, 0, BUY_QUANTITIES.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func get_active_buy_quantity() -> int:
	return BUY_QUANTITIES[clampi(_buy_qty_idx, 0, BUY_QUANTITIES.size() - 1)]


func close_popup() -> void:
	if is_instance_valid(_qty_modal):
		_qty_modal.queue_free()
		_qty_modal = null
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.02, -3.0)
	closed.emit()
	queue_free()


func set_mode(idx: int) -> void:
	_mode_idx = clampi(idx, 0, MODES.size() - 1)
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func set_buy_category(idx: int) -> void:
	_cat_idx = clampi(idx, 0, BUY_CATEGORIES.size() - 1)
	_selected_row_idx = 0
	if is_instance_valid(_list_scroll):
		_list_scroll.scroll_vertical = 0
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func get_available_buy_items(category: String = "ALL") -> Array[Dictionary]:
	var cleared: int = GameState.crest_count
	var cur_act: int = GameState.main_story_act
	var cat_u := category.strip_edges().to_upper()
	var out: Array[Dictionary] = []
	for item in BUY_CATALOG:
		if int(item["min_trials"]) <= cleared:
			if cat_u == "ALL" or str(item["cat"]) == cat_u:
				out.append(item)
	if cat_u == "ALL" or cat_u == "RELICS":
		for rel_e in RelicDistributionDB.get_shop_relic_entries(false, cur_act, cleared):
			out.append({
				"id": str(rel_e["relic_id"]),
				"cat": "RELICS",
				"price": int(rel_e["price_currency"]),
				"min_trials": int(rel_e["required_crests"]),
				"unlock_act": int(rel_e["unlock_act"]),
				"category": str(rel_e["category"]),
				"desc": str(rel_e["desc"]),
			})
	if cat_u == "ALL" or cat_u == "TMS":
		for tm_e in TMDistributionDB.get_shop_tm_entries(false, cur_act, cleared):
			out.append({
				"id": str(tm_e["tm_id"]),
				"cat": "TMS",
				"price": int(tm_e["price_currency"]),
				"min_trials": int(tm_e["required_crests"]),
				"unlock_act": int(tm_e["unlock_act"]),
				"desc": _format_tm_shop_desc(tm_e),
			})
	return out


func _format_tm_shop_desc(tm_e: Dictionary) -> String:
	var mid := str(tm_e.get("move_id", ""))
	var mv := MoveDatabase.get_move(mid)
	if mv != null:
		var pwr_s := ("PWR %d" % mv.power) if mv.power > 0 else "STATUS"
		return "%s · %s · %s · Reusable Move Manual (∞)." % [mv.element_type.to_upper(), pwr_s, str(tm_e.get("tag", "TM"))]
	return "Reusable Move Manual (∞)."


func _make_owned_badge() -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = "TMOwnedBadge"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 5.0, 1.0, 5.0, 1.0))
	var lbl := Label.new()
	lbl.text = "OWNED"
	_style_label(lbl, 4, Color("#62EE98"))
	pill.add_child(lbl)
	return pill


func _build_ui() -> void:
	var root := Control.new()
	root.name = "TradingPostCarvedBasaltRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	MesozoicUIStyle.apply_theme(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	MesozoicUIStyle.attach_modal_scrim(root, self, 0.78)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "MartBasaltFrame"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 6, false))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 3)
	panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", 4)
	vbox.add_child(header)

	var mart_ico := TextureRect.new()
	mart_ico.texture = PokeBallDatabase.get_ball_icon("poke_ball", 10, false)
	mart_ico.custom_minimum_size = Vector2(10.0, 10.0)
	mart_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mart_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mart_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mart_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	header.add_child(mart_ico)

	var title := Label.new()
	title.text = shop_title
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(title, 7, MesozoicUIStyle.COL_AMBER_BRIGHT)
	header.add_child(title)

	_tier_lbl = Label.new()
	_style_label(_tier_lbl, 5, MesozoicUIStyle.COL_AMBER_GOLD)
	header.add_child(_tier_lbl)

	_wallet_lbl = Label.new()
	_style_label(_wallet_lbl, 5, MesozoicUIStyle.COL_EMERALD_OK)
	header.add_child(_wallet_lbl)

	var close_btn := _make_btn("CLOSE", Color("#331919"), MesozoicUIStyle.COL_DANGER_CRIMSON)
	close_btn.custom_minimum_size = Vector2(38.0, 14.0)
	MesozoicUIStyle.style_bronze_button(close_btn, pixel_font, 5, false, true)
	close_btn.pressed.connect(close_popup)
	header.add_child(close_btn)

	# Mode tabs: BUY / SELL / BP EXCHANGE + Qty selector (x1 | x5 | x10) cleanly aligned right
	var mode_row := HBoxContainer.new()
	mode_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_theme_constant_override("separation", 3)
	vbox.add_child(mode_row)
	for i in range(MODES.size()):
		var b := _make_btn(MODES[i], MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_BORDER)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func() -> void: set_mode(idx))
		mode_row.add_child(b)
		_mode_btns.append(b)

	var qty_sep := ColorRect.new()
	qty_sep.custom_minimum_size = Vector2(1.0, 12.0)
	qty_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	qty_sep.color = MesozoicUIStyle.COL_BRONZE_BORDER
	mode_row.add_child(qty_sep)

	_qty_btns.clear()
	for qi in range(BUY_QUANTITIES.size()):
		var qv := BUY_QUANTITIES[qi]
		var qb := _make_btn("QTY" if qv == 1 else "x%d" % qv, MesozoicUIStyle.COL_BASALT_DEEP, MesozoicUIStyle.COL_BRONZE_DIM)
		qb.name = "BuyQtyBtn_x%d" % qv
		qb.custom_minimum_size = Vector2(24.0, 14.0)
		var cap_qi := qi
		qb.pressed.connect(func() -> void: set_buy_quantity_index(cap_qi))
		mode_row.add_child(qb)
		_qty_btns.append(qb)

	# Icon-backed Buy category sub-tabs (cleanly fits 6 categories with zero crowding!)
	_cat_bar = HBoxContainer.new()
	_cat_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cat_bar.add_theme_constant_override("separation", 2)
	vbox.add_child(_cat_bar)
	var cat_icons: Dictionary = {
		"ALL": "bag",
		"RECOVERY": "medicine",
		"ORBS": "orbs",
		"EVS": "berries",
		"RELICS": "relics",
		"TMS": "fossils",
	}
	for c_i in range(BUY_CATEGORIES.size()):
		var cat_lbl := BUY_CATEGORIES[c_i]
		var display_cat := "BALLS" if cat_lbl == "ORBS" else ("MEDS" if cat_lbl == "RECOVERY" else cat_lbl)
		var cb := _make_btn(display_cat, MesozoicUIStyle.COL_BASALT_DEEP, MesozoicUIStyle.COL_BRONZE_DIM)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if cat_lbl == "ORBS":
			cb.icon = PokeBallDatabase.get_ball_icon("poke_ball", 8, false)
		else:
			cb.icon = HD2DMenuIcons.get_menu_icon(str(cat_icons.get(cat_lbl, "bag")), MesozoicUIStyle.COL_AMBER_GOLD)
		cb.expand_icon = false
		var ci := c_i
		cb.pressed.connect(func() -> void: set_buy_category(ci))
		_cat_bar.add_child(cb)
		_cat_btns.append(cb)

	# Recessed Basalt Scrollable Listing Tray
	var list_tray := PanelContainer.new()
	list_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_tray.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_tray.clip_contents = true
	list_tray.add_theme_stylebox_override("panel", MesozoicUIStyle.make_recessed_tray_9slice(4, 4, MesozoicUIStyle.COL_BRONZE_DIM))
	vbox.add_child(list_tray)

	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(_list_scroll)
	list_tray.add_child(_list_scroll)

	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 5)
	_list_scroll.add_child(list_pad)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	list_pad.add_child(_list_box)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "[W/S] Browse  •  [A/D] Mode  •  [E/Enter] Pick Qty (1-99)  •  [TAB] Quick x5/x10"
	_feedback_lbl.clip_text = true
	_feedback_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(_feedback_lbl, 5, MesozoicUIStyle.COL_MUTED_SAND)
	vbox.add_child(_feedback_lbl)


func _refresh_all() -> void:
	var trials := GameState.crest_count
	var act_n := GameState.main_story_act
	if is_instance_valid(_tier_lbl):
		var era_lbl := "TRIASSIC" if act_n <= 1 else ("JURASSIC" if act_n == 2 else "CRETACEOUS")
		_tier_lbl.text = "%s · %d/8 CRESTS" % [era_lbl, trials]
	if is_instance_valid(_wallet_lbl):
		_wallet_lbl.text = "%s | %d BP" % [GameState.format_pokedollars(GameState.wallet), GameState.battle_points]

	for i in range(_mode_btns.size()):
		MesozoicUIStyle.style_bronze_button(_mode_btns[i], pixel_font, 6, i == _mode_idx)

	if is_instance_valid(_cat_bar):
		_cat_bar.visible = (_mode_idx == 0)
	for i in range(_cat_btns.size()):
		MesozoicUIStyle.style_bronze_button(_cat_btns[i], pixel_font, 5, i == _cat_idx)
	for i in range(_qty_btns.size()):
		_qty_btns[i].visible = (_mode_idx == 0)
		MesozoicUIStyle.style_bronze_button(_qty_btns[i], pixel_font, 5, i == _buy_qty_idx)

	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()
	_row_action_btns.clear()
	_selected_row_idx = 0

	match _mode_idx:
		0:
			_populate_buy_list(trials)
		1:
			_populate_sell_list()
		2:
			_populate_bp_list()


func _make_item_icon_rect(item_id: String, cat_hint: String, unlocked: bool = true) -> TextureRect:
	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(14.0, 14.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if PokeBallDatabase.is_ball_item(item_id):
		ic.name = "MartBallIcon_%s" % PokeBallDatabase.normalize_ball_id(item_id)
		var b_hd := HD2DMenuIcons.get_item_preview_icon(item_id, "BALLS", MesozoicUIStyle.COL_AMBER_GOLD)
		ic.texture = b_hd if b_hd != null else PokeBallDatabase.get_ball_texture(item_id, not unlocked, false)
		if not unlocked:
			ic.modulate = Color(0.42, 0.44, 0.50, 0.72)
	elif RelicManager.has_relic_def(item_id):
		ic.name = "MartRelicIcon_%s" % RelicManager.normalize_id(item_id)
		var rtex := RelicManager.get_relic_icon_texture(item_id)
		ic.texture = rtex if rtex != null else HD2DMenuIcons.get_item_preview_icon(item_id, "RELICS", MesozoicUIStyle.COL_AMBER_GOLD)
		if not unlocked:
			ic.modulate = Color(0.45, 0.45, 0.50, 0.72)
	else:
		var tint := MesozoicUIStyle.COL_AMBER_GOLD
		match cat_hint:
			"RECOVERY": tint = Color("#54C476")
			"EVS":      tint = Color("#62D892")
			"RELICS":   tint = Color("#F4A236")
			"TMS":      tint = Color("#4CC4D8")
			"BP":       tint = Color("#C284E8")
		if not unlocked:
			tint = Color("#5C5E68")
		ic.texture = HD2DMenuIcons.get_item_preview_icon(item_id, cat_hint, tint)
	return ic


func _populate_buy_list(trials: int) -> void:
	var cat_name := BUY_CATEGORIES[_cat_idx]
	var buy_qty := get_active_buy_quantity()
	var cur_act := GameState.main_story_act

	# Dynamic Progression-Gated Shop Held Relics from res://data/held_relics_distribution.json
	# Placed first on the RELICS tab so unlocked Act 1-3 Held Relics appear right at the top!
	if cat_name == "RELICS":
		_append_shop_relic_rows(cur_act, trials, buy_qty)

	for entry in BUY_CATALOG:
		if cat_name != "ALL" and str(entry["cat"]) != cat_name:
			continue
		var item_id: String = str(entry["id"])
		var unit_price: int = int(entry["price"])
		var req: int = int(entry["min_trials"])
		var unlocked: bool = trials >= req
		var owned: int = PokeBallDatabase.owned_quantity(GameState.bag, item_id)
		var eff_qty: int = buy_qty
		var total_cost: int = unit_price * eff_qty

		var row := _make_row_panel(unlocked)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		row.add_child(hbox)

		hbox.add_child(_make_item_icon_rect(item_id, str(entry["cat"]), unlocked))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		hbox.add_child(info)

		var name_lbl := Label.new()
		var disp := PokeBallDatabase.get_display_name(item_id).to_upper() if PokeBallDatabase.is_ball_item(item_id) else item_id.replace("_", " ").to_upper()
		name_lbl.text = "%s  (BAG: %d)" % [disp, owned]
		_configure_row_title_label(name_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT if unlocked else Color(0.54, 0.58, 0.66))
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(entry["desc"]) if unlocked else ("LOCKED — Clear 1 Warden Trial to unlock." if req == 1 else "LOCKED — Clear %d Warden Trials to unlock." % req)
		_configure_row_desc_label(desc_lbl, 5, MesozoicUIStyle.COL_MUTED_SAND if unlocked else Color(0.68, 0.44, 0.44))
		info.add_child(desc_lbl)

		var price_txt := ("T%d LOCK" % req if not unlocked else ("%dx %s" % [eff_qty, GameState.format_pokedollars(total_cost)] if eff_qty > 1 else GameState.format_pokedollars(total_cost)))
		var btn := _make_btn(
			price_txt,
			Color("#1D3025") if unlocked else Color("#16171D"),
			MesozoicUIStyle.COL_EMERALD_OK if unlocked else Color("#40424C")
		)
		btn.custom_minimum_size = Vector2(54.0, 16.0)
		btn.disabled = (not unlocked) or GameState.wallet < total_cost
		var cap_id := item_id
		var cap_name := disp
		var cap_p := unit_price
		var cap_q := eff_qty
		btn.pressed.connect(func() -> void:
			if cap_q == 1:
				_open_qty_modal("buy", cap_id, cap_name, cap_p)
			else:
				_buy_credit_item(cap_id, cap_p, cap_q)
		)
		hbox.add_child(btn)
		_row_action_btns.append(btn)
		if item_id == "poke_ball" and unlocked:
			var bulk_btn := _make_btn("x10 +PREM", Color("#2D2111"), MesozoicUIStyle.COL_AMBER_GOLD)
			bulk_btn.name = "BuyTenPokeBallsPremierBonusButton"
			bulk_btn.custom_minimum_size = Vector2(54.0, 16.0)
			bulk_btn.disabled = GameState.wallet < (unit_price * 10)
			bulk_btn.pressed.connect(func() -> void: _buy_credit_item(cap_id, cap_p, 10))
			hbox.add_child(bulk_btn)
		_list_box.add_child(row)

	if cat_name == "ALL":
		_append_shop_relic_rows(cur_act, trials, buy_qty)

	# Dynamic Progression-Gated Shop TMs from res://data/tm_distribution.json (gated by main_story_act & crest_count!)
	if cat_name == "ALL" or cat_name == "TMS":
		for tm_e in TMDistributionDB.get_shop_tm_entries(true, cur_act, trials):
			var tm_id := str(tm_e["tm_id"])
			var unit_price := int(tm_e["price_currency"])
			var unlocked := bool(tm_e["unlocked"])
			var already_owned := GameState.has_tm(tm_id)
			var lock_txt := str(tm_e["lock_reason"])

			var row := _make_row_panel(unlocked and not already_owned)
			var hbox := HBoxContainer.new()
			hbox.add_theme_constant_override("separation", 5)
			row.add_child(hbox)

			var ico := _make_item_icon_rect(tm_id, "TMS", unlocked)
			if not unlocked:
				ico.modulate = Color(0.45, 0.45, 0.50, 0.72)
			hbox.add_child(ico)

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_theme_constant_override("separation", 1)
			hbox.add_child(info)

			var title_row := HBoxContainer.new()
			title_row.add_theme_constant_override("separation", 4)
			info.add_child(title_row)

			var name_lbl := Label.new()
			name_lbl.text = TMDistributionDB.format_tm_display_title(tm_e).to_upper()
			_configure_row_title_label(name_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT if unlocked else Color(0.52, 0.56, 0.64))
			title_row.add_child(name_lbl)

			if already_owned:
				title_row.add_child(_make_owned_badge())

			var desc_lbl := Label.new()
			desc_lbl.text = _format_tm_shop_desc(tm_e) if unlocked else "%s — Advance story / earn Crests to unlock." % lock_txt
			_configure_row_desc_label(desc_lbl, 5, MesozoicUIStyle.COL_MUTED_SAND if unlocked else Color(0.76, 0.46, 0.44))
			info.add_child(desc_lbl)

			var btn_txt := "OWNED" if already_owned else (lock_txt.replace("LOCKED · ", "") if not unlocked else GameState.format_pokedollars(unit_price))
			var btn := _make_btn(
				btn_txt,
				Color("#1D3025") if (unlocked and not already_owned) else Color("#16171D"),
				MesozoicUIStyle.COL_EMERALD_OK if (unlocked and not already_owned) else Color("#40424C")
			)
			btn.custom_minimum_size = Vector2(58.0, 16.0)
			btn.disabled = (not unlocked) or already_owned or GameState.wallet < unit_price
			var cap_tid := tm_id
			var cap_tp := unit_price
			btn.pressed.connect(func() -> void: _buy_credit_item(cap_tid, cap_tp, 1))
			hbox.add_child(btn)
			_row_action_btns.append(btn)
			_list_box.add_child(row)


func _append_shop_relic_rows(cur_act: int, trials: int, buy_qty: int) -> void:
	for rel_e in RelicDistributionDB.get_shop_relic_entries(true, cur_act, trials):
		var rel_id := str(rel_e["relic_id"])
		var unit_price := int(rel_e["price_currency"])
		var unlocked := bool(rel_e["unlocked"])
		var owned := int(GameState.bag.get(rel_id, 0))
		var lock_txt := str(rel_e["lock_reason"])
		var eff_qty := buy_qty
		var total_cost := unit_price * eff_qty

		var row := _make_row_panel(unlocked)
		row.name = "ShopRelicRow_%s" % rel_id
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		row.add_child(hbox)

		hbox.add_child(_make_item_icon_rect(rel_id, "RELICS", unlocked))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		hbox.add_child(info)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 4)
		info.add_child(title_row)

		var name_lbl := Label.new()
		name_lbl.text = "%s  (BAG: %d)" % [str(rel_e["display_name"]).to_upper(), owned]
		_configure_row_title_label(name_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT if unlocked else Color(0.52, 0.56, 0.64))
		title_row.add_child(name_lbl)

		var cat_pill := PanelContainer.new()
		cat_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cat_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cat_pill.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 4.0, 1.0, 4.0, 1.0))
		var cat_lbl := Label.new()
		cat_lbl.text = RelicDistributionDB.format_category_badge(str(rel_e["category"]))
		_style_label(cat_lbl, 4, MesozoicUIStyle.COL_AMBER_GOLD if unlocked else Color(0.58, 0.60, 0.68))
		cat_pill.add_child(cat_lbl)
		title_row.add_child(cat_pill)

		var desc_lbl := Label.new()
		desc_lbl.text = str(rel_e["desc"]) if unlocked else "%s — Advance story / earn Crests to unlock." % lock_txt
		_configure_row_desc_label(desc_lbl, 5, MesozoicUIStyle.COL_MUTED_SAND if unlocked else Color(0.76, 0.46, 0.44))
		info.add_child(desc_lbl)

		var btn_txt := lock_txt.replace("LOCKED · ", "") if not unlocked else ("%dx %s" % [eff_qty, GameState.format_pokedollars(total_cost)] if eff_qty > 1 else GameState.format_pokedollars(total_cost))
		var btn := _make_btn(
			btn_txt,
			Color("#1D3025") if unlocked else Color("#16171D"),
			MesozoicUIStyle.COL_EMERALD_OK if unlocked else Color("#40424C")
		)
		btn.custom_minimum_size = Vector2(58.0, 16.0)
		btn.disabled = (not unlocked) or GameState.wallet < total_cost
		var cap_rid := rel_id
		var cap_rname := str(rel_e["display_name"]).to_upper()
		var cap_rp := unit_price
		var cap_rq := eff_qty
		btn.pressed.connect(func() -> void:
			if cap_rq == 1:
				_open_qty_modal("buy", cap_rid, cap_rname, cap_rp)
			else:
				_buy_credit_item(cap_rid, cap_rp, cap_rq)
		)
		hbox.add_child(btn)
		_row_action_btns.append(btn)
		_list_box.add_child(row)


func _populate_sell_list() -> void:
	var keys: Array = GameState.bag.keys()
	keys.sort()
	var shown: int = 0
	for raw_k in keys:
		var item_id := str(raw_k)
		var qty: int = int(GameState.bag.get(item_id, 0))
		var sell_val: int = GameState.get_item_sell_price(item_id)
		if qty <= 0 or sell_val <= 0:
			continue
		shown += 1
		var row := _make_row_panel(true)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		row.add_child(hbox)

		hbox.add_child(_make_item_icon_rect(item_id, "TREASURE", true))

		var lbl := Label.new()
		lbl.text = "%s  x%d   (+%s each)" % [item_id.replace("_", " ").to_upper(), qty, GameState.format_pokedollars(sell_val)]
		_configure_row_title_label(lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT)
		hbox.add_child(lbl)

		var sell_btn := _make_btn("SELL +%s" % GameState.format_pokedollars(sell_val), Color("#2E1F10"), MesozoicUIStyle.COL_AMBER_GOLD)
		sell_btn.custom_minimum_size = Vector2(58.0, 16.0)
		var cap_id := item_id
		var cap_sname := item_id.replace("_", " ").to_upper()
		var cap_sp := sell_val
		sell_btn.pressed.connect(func() -> void: _open_qty_modal("sell", cap_id, cap_sname, cap_sp))
		hbox.add_child(sell_btn)
		_row_action_btns.append(sell_btn)
		_list_box.add_child(row)

	if shown == 0:
		var empty := Label.new()
		empty.text = "No sellable items in your Bag."
		_style_label(empty, 6, MesozoicUIStyle.COL_MUTED_SAND)
		_list_box.add_child(empty)


func _populate_bp_list() -> void:
	# Dynamic Progression-Gated BP Exchange Held Relics from res://data/held_relics_distribution.json
	var cur_act := GameState.main_story_act
	var cur_crests := GameState.crest_count
	for rel_e in RelicDistributionDB.get_bp_exchange_relic_entries(true, cur_act, cur_crests):
		var rel_id := str(rel_e["relic_id"])
		var bp_cost := int(rel_e["price_bp"])
		var unlocked := bool(rel_e["unlocked"])
		var owned := int(GameState.bag.get(rel_id, 0))
		var lock_txt := str(rel_e["lock_reason"])

		var row := _make_row_panel(unlocked)
		row.name = "ShopBPRelicRow_%s" % rel_id
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		row.add_child(hbox)

		hbox.add_child(_make_item_icon_rect(rel_id, "RELICS", unlocked))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		hbox.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = "%s  (BAG: %d)" % [str(rel_e["display_name"]).to_upper(), owned]
		_configure_row_title_label(name_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT if unlocked else Color(0.52, 0.56, 0.64))
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(rel_e["desc"]) if unlocked else "%s — Reach milestone to unlock." % lock_txt
		_configure_row_desc_label(desc_lbl, 5, Color("#A8C4DC") if unlocked else Color(0.76, 0.46, 0.44))
		info.add_child(desc_lbl)

		var btn := _make_btn(
			lock_txt.replace("LOCKED · ", "") if not unlocked else "%d BP" % bp_cost,
			Color("#241933"),
			Color("#B888F0")
		)
		btn.custom_minimum_size = Vector2(58.0, 16.0)
		btn.disabled = (not unlocked) or GameState.battle_points < bp_cost
		var cap_rid := rel_id
		var cap_rname := str(rel_e["display_name"]).to_upper()
		var cap_bp := bp_cost
		btn.pressed.connect(func() -> void: _open_qty_modal("bp", cap_rid, cap_rname, cap_bp))
		hbox.add_child(btn)
		_row_action_btns.append(btn)
		_list_box.add_child(row)

	for entry in BP_CATALOG:
		var item_id: String = str(entry["id"])
		var bp_cost: int = int(entry["bp"])
		var owned: int = int(GameState.bag.get(item_id, 0))
		var is_tm_owned: bool = item_id.begins_with("tm_") and owned > 0

		var row := _make_row_panel(true)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		row.add_child(hbox)

		hbox.add_child(_make_item_icon_rect(item_id, "TMS" if item_id.begins_with("tm_") else "RELICS", true))

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		hbox.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = "%s  (BAG: %d)" % [item_id.replace("_", " ").to_upper(), owned]
		_configure_row_title_label(name_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT)
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(entry["desc"])
		_configure_row_desc_label(desc_lbl, 5, Color("#A8C4DC"))
		info.add_child(desc_lbl)

		var btn := _make_btn(
			"OWNED" if is_tm_owned else "%d BP" % bp_cost,
			Color("#241933"),
			Color("#B888F0")
		)
		btn.custom_minimum_size = Vector2(54.0, 16.0)
		btn.disabled = is_tm_owned or GameState.battle_points < bp_cost
		var cap_id := item_id
		var cap_name := item_id.replace("_", " ").to_upper()
		var cap_bp := bp_cost
		btn.pressed.connect(func() -> void:
			if cap_id.begins_with("tm_"):
				_buy_bp_exchange_item(cap_id, cap_bp, 1)
			else:
				_open_qty_modal("bp", cap_id, cap_name, cap_bp)
		)
		hbox.add_child(btn)
		_row_action_btns.append(btn)
		_list_box.add_child(row)

	# Dynamic Progression-Gated BP Exchange TMs from res://data/tm_distribution.json
	for tm_e in TMDistributionDB.get_bp_exchange_tm_entries(true, cur_act, cur_crests):
		var tm_id := str(tm_e["tm_id"])
		var bp_cost := int(tm_e["price_bp"])
		var unlocked := bool(tm_e["unlocked"])
		var is_tm_owned := GameState.has_tm(tm_id)
		var lock_txt := str(tm_e["lock_reason"])

		var row := _make_row_panel(unlocked and not is_tm_owned)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		row.add_child(hbox)

		var ico := _make_item_icon_rect(tm_id, "TMS", unlocked)
		if not unlocked:
			ico.modulate = Color(0.45, 0.45, 0.50, 0.72)
		hbox.add_child(ico)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		hbox.add_child(info)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 4)
		info.add_child(title_row)

		var name_lbl := Label.new()
		name_lbl.text = TMDistributionDB.format_tm_display_title(tm_e).to_upper()
		_configure_row_title_label(name_lbl, 6, MesozoicUIStyle.COL_CREAM_TEXT if unlocked else Color(0.52, 0.56, 0.64))
		title_row.add_child(name_lbl)
		if is_tm_owned:
			title_row.add_child(_make_owned_badge())

		var desc_lbl := Label.new()
		desc_lbl.text = _format_tm_shop_desc(tm_e) if unlocked else "%s — Reach milestone to unlock." % lock_txt
		_configure_row_desc_label(desc_lbl, 5, Color("#A8C4DC") if unlocked else Color(0.76, 0.46, 0.44))
		info.add_child(desc_lbl)

		var btn_txt := "OWNED" if is_tm_owned else (lock_txt.replace("LOCKED · ", "") if not unlocked else "%d BP" % bp_cost)
		var btn := _make_btn(btn_txt, Color("#241933"), Color("#B888F0"))
		btn.custom_minimum_size = Vector2(58.0, 16.0)
		btn.disabled = (not unlocked) or is_tm_owned or GameState.battle_points < bp_cost
		var cap_tid := tm_id
		var cap_bp := bp_cost
		btn.pressed.connect(func() -> void: _buy_bp_exchange_item(cap_tid, cap_bp))
		hbox.add_child(btn)
		_row_action_btns.append(btn)
		_list_box.add_child(row)


func _open_qty_modal(modal_mode: String, item_id: String, disp_name: String, unit_price: int) -> void:
	if is_instance_valid(_qty_modal):
		return
	var on_ok := func(qty: int) -> void:
		_qty_modal = null
		match modal_mode:
			"sell":
				_sell_bag_item(item_id, qty)
			"bp":
				_buy_bp_exchange_item(item_id, unit_price, qty)
			_:
				_buy_credit_item(item_id, unit_price, qty)
	_qty_modal = ShopQuantityModal.open_for(self, {
		"mode": modal_mode,
		"item_id": item_id,
		"item_name": disp_name,
		"unit_price": unit_price,
		"owned": PokeBallDatabase.owned_quantity(GameState.bag, item_id),
		"pixel_font": pixel_font,
		"on_confirm": on_ok,
	})
	_qty_modal.cancelled.connect(func() -> void: _qty_modal = null)


func _buy_credit_item(item_id: String, price: int, qty: int = 1) -> void:
	if GameState.buy_item(item_id, price, qty, true):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		var disp := PokeBallDatabase.get_display_name(item_id).to_upper() if PokeBallDatabase.is_ball_item(item_id) else item_id.replace("_", " ").to_upper()
		if PokeBallDatabase.normalize_ball_id(item_id) == "poke_ball" and qty >= 10:
			var bonus_p: int = int(qty / 10)
			_feedback_lbl.text = "Purchased %dx %s for %s + %d FREE PREMIER BALL!" % [qty, disp, GameState.format_pokedollars(price * qty), bonus_p]
		else:
			_feedback_lbl.text = "Purchased %dx %s for %s!" % [qty, disp, GameState.format_pokedollars(price * qty)]
		transaction_completed.emit("buy", item_id, qty)
		_refresh_all()


func _sell_bag_item(item_id: String, qty: int = 1) -> void:
	var res := GameState.sell_item(item_id, maxi(1, qty), true)
	if bool(res.get("ok", false)):
		var sold_q := int(res.get("quantity", qty))
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		_feedback_lbl.text = "Sold %dx %s for +%s!" % [sold_q, item_id.replace("_", " ").to_upper(), GameState.format_pokedollars(int(res.get("earned", 0)))]
		transaction_completed.emit("sell", item_id, sold_q)
		_refresh_all()


func _buy_bp_exchange_item(item_id: String, bp_cost: int, qty: int = 1) -> void:
	var count := maxi(1, qty)
	if GameState.buy_bp_item(item_id, bp_cost, count, true):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		_feedback_lbl.text = "Exchanged %d BP for %dx %s!" % [bp_cost * count, count, item_id.replace("_", " ").to_upper()]
		transaction_completed.emit("bp", item_id, count)
		_refresh_all()


func _make_row_panel(unlocked: bool) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.clip_contents = true
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override(
		"panel",
		MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row" if unlocked else "recessed_slate_pill", 6.0, 3.0, 6.0, 3.0)
	)
	if not unlocked:
		p.modulate = Color(0.76, 0.78, 0.84, 0.92)
	return p


func _configure_row_title_label(lbl: Label, size: int, color: Color) -> void:
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(lbl, size, color)


func _configure_row_desc_label(lbl: Label, size: int, color: Color) -> void:
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.custom_minimum_size = Vector2(40.0, 0.0)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(lbl, size, color)


func _make_btn(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_style_btn(btn, bg, border)
	return btn


func _style_btn(btn: Button, _bg: Color, _border: Color) -> void:
	MesozoicUIStyle.style_bronze_button(btn, pixel_font, 5, false, false)
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.56, 0.60, 0.66))


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
