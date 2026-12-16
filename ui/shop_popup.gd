class_name TradingPostShopPopup
extends CanvasLayer

## Gen 5 Paleo-Tech Sparkcrag Trading Post Shop UI (res://ui/shop_popup.gd).
## Dark storm-glass Buy / Sell / BP Exchange terminal whose inventory tiers scale
## dynamically with GameState.cleared_apex_trials.size():
##  - Recovery items, Catch Orbs, Vitamins, EV-Reducing Berries, Primal/Tech Relics,
##    Evolution Relics, and TMs (Sound-Based, Multi-Hit, Taunt, Haze, Pivot).

signal closed
signal transaction_completed(kind: String, item_id: String, quantity: int)

@export var pixel_font: Font
@export var shop_title: String = "SPARKCRAG TRADING POST"

const MODES: Array[String] = ["BUY", "SELL", "BP EXCHANGE"]
const BUY_CATEGORIES: Array[String] = ["ALL", "RECOVERY", "ORBS", "EVS", "RELICS", "TMS"]

const BUY_CATALOG: Array[Dictionary] = [
	# Recovery
	{ "id": "potion",           "cat": "RECOVERY", "price": 200,  "min_trials": 0, "desc": "Restores 20 HP." },
	{ "id": "full_heal",        "cat": "RECOVERY", "price": 500,  "min_trials": 0, "desc": "Cures all status ailments." },
	{ "id": "super_potion",     "cat": "RECOVERY", "price": 600,  "min_trials": 1, "desc": "Restores 60 HP." },
	{ "id": "revive",           "cat": "RECOVERY", "price": 1500, "min_trials": 1, "desc": "Revives fainted partner to 50% HP." },
	{ "id": "hyper_potion",     "cat": "RECOVERY", "price": 1200, "min_trials": 2, "desc": "Restores 150 HP." },
	{ "id": "max_potion",       "cat": "RECOVERY", "price": 2200, "min_trials": 4, "desc": "Fully restores HP." },
	{ "id": "full_restore",     "cat": "RECOVERY", "price": 2800, "min_trials": 5, "desc": "Fully restores HP & cures status." },
	{ "id": "max_revive",       "cat": "RECOVERY", "price": 3200, "min_trials": 6, "desc": "Revives fainted partner to 100% HP." },

	# Catch Orbs
	{ "id": "amber_orb",        "cat": "ORBS",     "price": 200,  "min_trials": 0, "desc": "Standard Paleo-Tech catch orb." },
	{ "id": "great_orb",        "cat": "ORBS",     "price": 600,  "min_trials": 1, "desc": "1.5x catch resonance orb." },
	{ "id": "dusk_orb",         "cat": "ORBS",     "price": 1000, "min_trials": 2, "desc": "Tuned for Amber Hollows & caves." },
	{ "id": "ultra_orb",        "cat": "ORBS",     "price": 1200, "min_trials": 3, "desc": "2.0x storm-glass catch orb." },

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

	# Relics (Primal, Tech, Competitive & Evolution Relics)
	{ "id": "everstone",        "cat": "RELICS",   "price": 1200, "min_trials": 0, "desc": "Prevents level-up evolution." },
	{ "id": "shed_shell",       "cat": "RELICS",   "price": 1800, "min_trials": 1, "desc": "Escapes Arena Trap / Shadow Tag." },
	{ "id": "macho_brace",      "cat": "RELICS",   "price": 2000, "min_trials": 1, "desc": "Doubles EVs earned in battle." },
	{ "id": "ember_relic",      "cat": "RELICS",   "price": 2500, "min_trials": 2, "desc": "Evolution Relic for Kindlony." },
	{ "id": "tidal_relic",      "cat": "RELICS",   "price": 2500, "min_trials": 2, "desc": "Evolution Relic for Finnyx." },
	{ "id": "canopy_relic",     "cat": "RELICS",   "price": 2500, "min_trials": 2, "desc": "Evolution Relic for Cycylo." },
	{ "id": "leftovers",        "cat": "RELICS",   "price": 3000, "min_trials": 2, "desc": "Restores HP over time in battle." },
	{ "id": "primal_fang",      "cat": "RELICS",   "price": 3200, "min_trials": 2, "desc": "+15% Attack Burst & +20% Primal Charge." },
	{ "id": "amber_heart",      "cat": "RELICS",   "price": 3400, "min_trials": 2, "desc": "+45% Primal Awakening charge speed." },
	{ "id": "chrono_capacitor", "cat": "RELICS",   "price": 3600, "min_trials": 3, "desc": "-12% real-time move cooldowns." },
	{ "id": "resonance_amp",    "cat": "RELICS",   "price": 3600, "min_trials": 3, "desc": "+15% Sound power & longer Protect." },
	{ "id": "amber_catalyst",   "cat": "RELICS",   "price": 4000, "min_trials": 4, "desc": "Universal Evolution Relic." },

	# TMs (Coverage: Sound-Based, Multi-Hit, Taunt, Haze, Pivot, Shield)
	{ "id": "tm_rock_slide",    "cat": "TMS",      "price": 1500, "min_trials": 0, "desc": "TM01 Rock Slide (Rock Physical)." },
	{ "id": "tm_protect",       "cat": "TMS",      "price": 1800, "min_trials": 0, "desc": "TM02 Protect (Shield Window)." },
	{ "id": "tm_volt_switch",   "cat": "TMS",      "price": 2000, "min_trials": 1, "desc": "TM03 Volt Switch (Electric Pivot)." },
	{ "id": "tm_u_turn",        "cat": "TMS",      "price": 2000, "min_trials": 1, "desc": "TM04 U-turn (Bug Pivot)." },
	{ "id": "tm_bullet_seed",   "cat": "TMS",      "price": 2000, "min_trials": 1, "desc": "TM05 Bullet Seed (2-5 Multi-Hit)." },
	{ "id": "tm_taunt",         "cat": "TMS",      "price": 2200, "min_trials": 2, "desc": "TM07 Taunt (Blocks Status Moves)." },
	{ "id": "tm_haze",          "cat": "TMS",      "price": 2200, "min_trials": 2, "desc": "TM08 Haze (Resets All Stat Stages)." },
	{ "id": "tm_rock_blast",    "cat": "TMS",      "price": 2200, "min_trials": 2, "desc": "TM09 Rock Blast (2-5 Multi-Hit)." },
	{ "id": "tm_substitute",    "cat": "TMS",      "price": 2400, "min_trials": 2, "desc": "TM10 Substitute (25% HP Decoy)." },
	{ "id": "tm_hyper_voice",   "cat": "TMS",      "price": 2600, "min_trials": 3, "desc": "TM11 Hyper Voice (Sound, Bypass Sub)." },
	{ "id": "tm_bug_buzz",      "cat": "TMS",      "price": 2600, "min_trials": 3, "desc": "TM12 Bug Buzz (Sound, Bypass Sub)." },
	{ "id": "tm_icicle_spear",  "cat": "TMS",      "price": 2400, "min_trials": 3, "desc": "TM13 Icicle Spear (2-5 Multi-Hit)." },
	{ "id": "tm_parting_shot",  "cat": "TMS",      "price": 2800, "min_trials": 4, "desc": "TM14 Parting Shot (Sound + Pivot)." },
	{ "id": "tm_earthquake",    "cat": "TMS",      "price": 3500, "min_trials": 4, "desc": "TM15 Earthquake (Ground Apex)." },
]

const BP_CATALOG: Array[Dictionary] = [
	# Competitive Held Relics
	{ "id": "focus_sash",       "bp": 16, "desc": "Survives a lethal hit from 100% HP at 1 HP (auto-restored in Tower/Dojo)." },
	{ "id": "leftovers",        "bp": 18, "desc": "Amber Siphon: restores 4% max HP every 4.0s in real time." },
	{ "id": "life_orb",         "bp": 24, "desc": "Volatile Core: 1.3x move damage at 8% max HP recoil per hit." },
	{ "id": "choice_band",      "bp": 24, "desc": "1.4x Attack, locked to first move cast until bench-swap." },
	{ "id": "choice_specs",     "bp": 24, "desc": "1.4x Sp. Atk, locked to first move cast until bench-swap." },
	{ "id": "choice_scarf",     "bp": 24, "desc": "1.35x Move Speed & Cooldown Recovery; locked to first move until swap." },
	{ "id": "assault_vest",     "bp": 20, "desc": "Basalt Plate: 1.45x Sp. Def while disabling Status/Utility moves." },
	{ "id": "heavy_duty_boots", "bp": 16, "desc": "Conduit Treads: full immunity to Stealth Rock, Spikes, Toxic Spikes & Sticky Web." },
	{ "id": "rocky_helmet",     "bp": 20, "desc": "Spiked Carapace: deals 12% max HP chip damage to melee attackers." },
	{ "id": "weakness_policy",  "bp": 20, "desc": "x2 Offense after surviving a super-effective hit." },
	# Build-Tuning: Ability Capsule, Ability Patch & Nature Mints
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
	# Paleo-Tech Relics & Coverage TMs
	{ "id": "primal_fang",      "bp": 20, "desc": "Primal Relic: +15% burst & +20% Primal Charge." },
	{ "id": "amber_heart",      "bp": 22, "desc": "Primal Relic: +45% Primal Awakening charge." },
	{ "id": "chrono_capacitor", "bp": 24, "desc": "Tech Module: -12% real-time move cooldowns." },
	{ "id": "resonance_amp",    "bp": 24, "desc": "Tech Module: +15% Sound power & longer Protect." },
	{ "id": "lucky_egg",        "bp": 30, "desc": "Grants 1.5x EXP from battles." },
	{ "id": "amber_catalyst",   "bp": 24, "desc": "Universal Evolution Relic." },
	{ "id": "tm_hyper_voice",   "bp": 18, "desc": "TM11 Hyper Voice (Sound-Based)." },
	{ "id": "tm_parting_shot",  "bp": 20, "desc": "TM14 Parting Shot (Sound Pivot)." },
	{ "id": "tm_taunt",         "bp": 14, "desc": "TM07 Taunt (Disruption)." },
	{ "id": "tm_haze",          "bp": 14, "desc": "TM08 Haze (Stage Reset)." },
]

var _mode_idx: int = 0
var _cat_idx: int = 0
var _mode_btns: Array[Button] = []
var _cat_bar: HBoxContainer = null
var _cat_btns: Array[Button] = []
var _list_box: VBoxContainer = null
var _wallet_lbl: Label = null
var _tier_lbl: Label = null
var _feedback_lbl: Label = null


func _ready() -> void:
	layer = 78
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_popup()
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		set_mode((_mode_idx - 1 + MODES.size()) % MODES.size())
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		set_mode((_mode_idx + 1) % MODES.size())


func close_popup() -> void:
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
	if AudioManager != null:
		AudioManager.play_sfx("ui_cursor", 0.02, -4.0)
	_refresh_all()


func get_available_buy_items(category: String = "ALL") -> Array[Dictionary]:
	var cleared: int = GameState.cleared_apex_trials.size()
	var cat_u := category.strip_edges().to_upper()
	var out: Array[Dictionary] = []
	for item in BUY_CATALOG:
		if int(item["min_trials"]) <= cleared:
			if cat_u == "ALL" or str(item["cat"]) == cat_u:
				out.append(item)
	return out


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.07, 0.78)
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.06, 0.08, 0.13, 0.98), Color(0.22, 0.92, 1.0), 2, 6))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var title := Label.new()
	title.text = shop_title
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 9, Color(1.0, 0.86, 0.34))
	header.add_child(title)

	_tier_lbl = Label.new()
	_style_label(_tier_lbl, 7, Color(0.32, 0.94, 1.0))
	header.add_child(_tier_lbl)

	_wallet_lbl = Label.new()
	_style_label(_wallet_lbl, 7, Color(0.52, 0.96, 0.66))
	header.add_child(_wallet_lbl)

	var close_btn := _make_btn("CLOSE", Color(0.28, 0.12, 0.14), Color(0.92, 0.38, 0.42))
	close_btn.pressed.connect(close_popup)
	header.add_child(close_btn)

	# Mode tabs: BUY / SELL / BP EXCHANGE
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 4)
	vbox.add_child(mode_row)
	for i in range(MODES.size()):
		var b := _make_btn(MODES[i], Color(0.11, 0.14, 0.22), Color(0.45, 0.56, 0.72))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		b.pressed.connect(func() -> void: set_mode(idx))
		mode_row.add_child(b)
		_mode_btns.append(b)

	# Buy category sub-tabs
	_cat_bar = HBoxContainer.new()
	_cat_bar.add_theme_constant_override("separation", 3)
	vbox.add_child(_cat_bar)
	for c_i in range(BUY_CATEGORIES.size()):
		var cb := _make_btn(BUY_CATEGORIES[c_i], Color(0.10, 0.13, 0.19), Color(0.38, 0.48, 0.62))
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ci := c_i
		cb.pressed.connect(func() -> void: set_buy_category(ci))
		_cat_bar.add_child(cb)
		_cat_btns.append(cb)

	# Scrollable listing
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	scroll.add_child(_list_box)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = "Inventory tiers unlock as you clear Apex Trials! Use Left/Right to switch tabs."
	_style_label(_feedback_lbl, 6, Color(0.76, 0.88, 0.98))
	vbox.add_child(_feedback_lbl)


func _refresh_all() -> void:
	var trials := GameState.cleared_apex_trials.size()
	if is_instance_valid(_tier_lbl):
		_tier_lbl.text = "TIER %d/8" % trials
	if is_instance_valid(_wallet_lbl):
		_wallet_lbl.text = "%dG | %d BP" % [GameState.wallet, GameState.battle_points]

	for i in range(_mode_btns.size()):
		var active := (i == _mode_idx)
		var border := Color(1.0, 0.80, 0.24) if active else Color(0.36, 0.46, 0.60)
		var bg := Color(0.22, 0.18, 0.08) if active else Color(0.10, 0.13, 0.20)
		_style_btn(_mode_btns[i], bg, border)

	if is_instance_valid(_cat_bar):
		_cat_bar.visible = (_mode_idx == 0)
	for i in range(_cat_btns.size()):
		var active := (i == _cat_idx)
		var border := Color(0.22, 0.94, 1.0) if active else Color(0.32, 0.42, 0.56)
		var bg := Color(0.08, 0.22, 0.28) if active else Color(0.09, 0.12, 0.18)
		_style_btn(_cat_btns[i], bg, border)

	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()

	match _mode_idx:
		0:
			_populate_buy_list(trials)
		1:
			_populate_sell_list()
		2:
			_populate_bp_list()


func _populate_buy_list(trials: int) -> void:
	var cat_name := BUY_CATEGORIES[_cat_idx]
	for entry in BUY_CATALOG:
		if cat_name != "ALL" and str(entry["cat"]) != cat_name:
			continue
		var item_id: String = str(entry["id"])
		var price: int = int(entry["price"])
		var req: int = int(entry["min_trials"])
		var unlocked: bool = trials >= req
		var owned: int = int(GameState.bag.get(item_id, 0))
		var is_tm: bool = item_id.begins_with("tm_")
		var already_owned_tm: bool = is_tm and owned > 0

		var row := _make_row_panel(unlocked)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 4)
		row.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info)

		var name_lbl := Label.new()
		var disp := item_id.replace("_", " ").to_upper()
		name_lbl.text = "%s  (BAG: %d)" % [disp, owned]
		_style_label(name_lbl, 7, Color(0.98, 0.96, 0.90) if unlocked else Color(0.54, 0.58, 0.66))
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(entry["desc"]) if unlocked else "LOCKED — Clear %d Apex Trial(s) to unlock." % req
		_style_label(desc_lbl, 6, Color(0.68, 0.80, 0.90) if unlocked else Color(0.62, 0.44, 0.44))
		info.add_child(desc_lbl)

		var btn := _make_btn(
			"OWNED" if already_owned_tm else ("🔒 T%d" % req if not unlocked else "%dG" % price),
			Color(0.12, 0.24, 0.20) if unlocked else Color(0.14, 0.14, 0.18),
			Color(0.38, 0.94, 0.74) if unlocked else Color(0.40, 0.40, 0.46)
		)
		btn.disabled = (not unlocked) or already_owned_tm or GameState.wallet < price
		btn.pressed.connect(func() -> void: _buy_credit_item(item_id, price))
		hbox.add_child(btn)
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
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s  x%d   (+%dG each)" % [item_id.replace("_", " ").to_upper(), qty, sell_val]
		_style_label(lbl, 7, Color(0.96, 0.94, 0.88))
		hbox.add_child(lbl)

		var sell_btn := _make_btn("SELL 1 (+%dG)" % sell_val, Color(0.28, 0.18, 0.10), Color(1.0, 0.74, 0.28))
		sell_btn.pressed.connect(func() -> void: _sell_bag_item(item_id))
		hbox.add_child(sell_btn)
		_list_box.add_child(row)

	if shown == 0:
		var empty := Label.new()
		empty.text = "No sellable items in your Bag."
		_style_label(empty, 7, Color(0.70, 0.74, 0.82))
		_list_box.add_child(empty)


func _populate_bp_list() -> void:
	for entry in BP_CATALOG:
		var item_id: String = str(entry["id"])
		var bp_cost: int = int(entry["bp"])
		var owned: int = int(GameState.bag.get(item_id, 0))
		var is_tm_owned: bool = item_id.begins_with("tm_") and owned > 0

		var row := _make_row_panel(true)
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 4)
		row.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = "%s  (BAG: %d)" % [item_id.replace("_", " ").to_upper(), owned]
		_style_label(name_lbl, 7, Color(0.98, 0.96, 0.90))
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(entry["desc"])
		_style_label(desc_lbl, 6, Color(0.68, 0.86, 0.98))
		info.add_child(desc_lbl)

		var btn := _make_btn(
			"OWNED" if is_tm_owned else "%d BP" % bp_cost,
			Color(0.20, 0.14, 0.30),
			Color(0.76, 0.56, 1.0)
		)
		btn.disabled = is_tm_owned or GameState.battle_points < bp_cost
		btn.pressed.connect(func() -> void: _buy_bp_exchange_item(item_id, bp_cost))
		hbox.add_child(btn)
		_list_box.add_child(row)


func _buy_credit_item(item_id: String, price: int) -> void:
	if GameState.buy_item(item_id, price, 1, true):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		_feedback_lbl.text = "Purchased %s for %dG!" % [item_id.replace("_", " ").to_upper(), price]
		transaction_completed.emit("buy", item_id, 1)
		_refresh_all()


func _sell_bag_item(item_id: String) -> void:
	var res := GameState.sell_item(item_id, 1, true)
	if bool(res.get("ok", false)):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		_feedback_lbl.text = "Sold %s for +%dG!" % [item_id.replace("_", " ").to_upper(), int(res.get("earned", 0))]
		transaction_completed.emit("sell", item_id, 1)
		_refresh_all()


func _buy_bp_exchange_item(item_id: String, bp_cost: int) -> void:
	if GameState.buy_bp_item(item_id, bp_cost, 1, true):
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.02, -2.0)
		_feedback_lbl.text = "Exchanged %d BP for %s!" % [bp_cost, item_id.replace("_", " ").to_upper()]
		transaction_completed.emit("bp", item_id, 1)
		_refresh_all()


func _make_row_panel(unlocked: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var bg := Color(0.10, 0.13, 0.20, 0.96) if unlocked else Color(0.08, 0.09, 0.12, 0.90)
	var border := Color(0.28, 0.44, 0.60) if unlocked else Color(0.26, 0.24, 0.28)
	p.add_theme_stylebox_override("panel", _make_box_style(bg, border, 1, 4))
	return p


func _make_btn(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	_style_btn(btn, bg, border)
	return btn


func _style_btn(btn: Button, bg: Color, border: Color) -> void:
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border.darkened(0.25), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.14), border, 1, 3))
	btn.add_theme_stylebox_override("disabled", _make_box_style(Color(0.09, 0.10, 0.13), Color(0.26, 0.28, 0.34), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.50, 0.54, 0.60))


func _style_label(lbl: Label, size: int, color: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)


func _make_box_style(bg: Color, border: Color, border_w: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(pad)
	return sb
