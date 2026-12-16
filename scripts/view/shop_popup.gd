class_name ShopPopup
extends CanvasLayer

## Categorized item shop popup (Healing, Nature Mints, Held Items) wired directly to
## GameState.wallet, GameState.bag, GameState.buy_item(), and GameState.wallet_changed.

signal closed

const SHOP_CATALOG: Dictionary = {
	"Healing": [
		{
			"id": "potion",
			"name": "Potion",
			"price": 100,
			"desc": "Restores 20 HP to a party member.",
		},
		{
			"id": "super_potion",
			"name": "Super Potion",
			"price": 300,
			"desc": "Restores 60 HP to a party member.",
		},
		{
			"id": "full_heal",
			"name": "Full Heal",
			"price": 400,
			"desc": "Cures all status conditions.",
		},
		{
			"id": "revive",
			"name": "Revive",
			"price": 800,
			"desc": "Revives a fainted creature to 50% HP.",
		},
	],
	"Catch Orbs": [
		{
			"id": "amber_orb",
			"name": "Amber Orb",
			"price": 200,
			"desc": "Standard paleo-tech stasis orb for capturing wild creatures.",
		},
		{
			"id": "chrono_orb",
			"name": "Chrono Orb",
			"price": 600,
			"desc": "High-resonance stasis orb with 1.5x catch stability.",
		},
		{
			"id": "apex_orb",
			"name": "Apex Orb",
			"price": 1200,
			"desc": "Precision titanium orb tuned for strong evolved dinosaurs (2x rate).",
		},
	],
	"Nature Mints": [
		{
			"id": "adamant_mint",
			"name": "Adamant Mint",
			"price": 1200,
			"desc": "Changes Nature to Adamant (+ATK / -SP.ATK).",
		},
		{
			"id": "jolly_mint",
			"name": "Jolly Mint",
			"price": 1200,
			"desc": "Changes Nature to Jolly (+SPD / -SP.ATK).",
		},
		{
			"id": "modest_mint",
			"name": "Modest Mint",
			"price": 1200,
			"desc": "Changes Nature to Modest (+SP.ATK / -ATK).",
		},
		{
			"id": "timid_mint",
			"name": "Timid Mint",
			"price": 1200,
			"desc": "Changes Nature to Timid (+SPD / -ATK).",
		},
		{
			"id": "bold_mint",
			"name": "Bold Mint",
			"price": 1200,
			"desc": "Changes Nature to Bold (+DEF / -ATK).",
		},
		{
			"id": "calm_mint",
			"name": "Calm Mint",
			"price": 1200,
			"desc": "Changes Nature to Calm (+SP.DEF / -ATK).",
		},
	],
	"Vitamins": [
		{
			"id": "hp_up",
			"name": "HP Up",
			"price": 1000,
			"desc": "Raises base HP Effort Values by +10 (max 252).",
		},
		{
			"id": "protein",
			"name": "Protein",
			"price": 1000,
			"desc": "Raises base ATK Effort Values by +10 (max 252).",
		},
		{
			"id": "iron",
			"name": "Iron",
			"price": 1000,
			"desc": "Raises base DEF Effort Values by +10 (max 252).",
		},
		{
			"id": "calcium",
			"name": "Calcium",
			"price": 1000,
			"desc": "Raises base SP.ATK Effort Values by +10 (max 252).",
		},
		{
			"id": "zinc",
			"name": "Zinc",
			"price": 1000,
			"desc": "Raises base SP.DEF Effort Values by +10 (max 252).",
		},
		{
			"id": "carbos",
			"name": "Carbos",
			"price": 1000,
			"desc": "Raises base SPD Effort Values by +10 (max 252).",
		},
	],
	"EV Berries": [
		{
			"id": "pomeg_berry",
			"name": "Pomeg Berry",
			"price": 450,
			"desc": "Lowers base HP Effort Values by -10 for competitive EV tuning.",
		},
		{
			"id": "kelpsy_berry",
			"name": "Kelpsy Berry",
			"price": 450,
			"desc": "Lowers base ATK Effort Values by -10 for competitive EV tuning.",
		},
		{
			"id": "qualot_berry",
			"name": "Qualot Berry",
			"price": 450,
			"desc": "Lowers base DEF Effort Values by -10 for competitive EV tuning.",
		},
		{
			"id": "hondew_berry",
			"name": "Hondew Berry",
			"price": 450,
			"desc": "Lowers base SP.ATK Effort Values by -10 for competitive EV tuning.",
		},
		{
			"id": "grepa_berry",
			"name": "Grepa Berry",
			"price": 450,
			"desc": "Lowers base SP.DEF Effort Values by -10 for competitive EV tuning.",
		},
		{
			"id": "tamato_berry",
			"name": "Tamato Berry",
			"price": 450,
			"desc": "Lowers base SPD Effort Values by -10 for competitive EV tuning.",
		},
	],
	"Held Items": [
		{
			"id": "amulet_coin",
			"name": "Amulet Coin",
			"price": 2500,
			"desc": "Doubles battle prize money if holder participates.",
		},
		{
			"id": "lucky_egg",
			"name": "Lucky Egg",
			"price": 2500,
			"desc": "Boosts EXP gained by 1.5x.",
		},
		{
			"id": "everstone",
			"name": "Everstone",
			"price": 1000,
			"desc": "Prevents level-up evolution while held.",
		},
		{
			"id": "eviolite",
			"name": "Eviolite",
			"price": 2200,
			"desc": "Reduces incoming Physical & Special damage by 1/3 if holder can evolve.",
		},
		{
			"id": "focus_sash",
			"name": "Focus Sash",
			"price": 1800,
			"desc": "At full HP, survive a lethal hit with 1 HP (consumed).",
		},
		{
			"id": "weakness_policy",
			"name": "Weakness Policy",
			"price": 2000,
			"desc": "Doubles attack damage after surviving a super-effective hit (consumed).",
		},
		{
			"id": "assault_vest",
			"name": "Assault Vest",
			"price": 2200,
			"desc": "Reduces Special damage taken by 1/3, but blocks Status moves.",
		},
		{
			"id": "heavy_duty_boots",
			"name": "Heavy-Duty Boots",
			"price": 2200,
			"desc": "Protects the holder from Stealth Rock, Spikes, and Toxic Spikes on switch-in.",
		},
		{
			"id": "heat_rock",
			"name": "Heat Rock",
			"price": 1600,
			"desc": "Extends Drought Harsh Sun duration from 15s to 24s.",
		},
		{
			"id": "damp_rock",
			"name": "Damp Rock",
			"price": 1600,
			"desc": "Extends Drizzle Heavy Rain duration from 15s to 24s.",
		},
		{
			"id": "smooth_rock",
			"name": "Smooth Rock",
			"price": 1600,
			"desc": "Extends Sand Stream Sandstorm duration from 15s to 24s.",
		},
		{
			"id": "terrain_extender",
			"name": "Terrain Extender",
			"price": 1800,
			"desc": "Extends Electric, Grassy, Psychic, and Misty Terrain duration to 24s.",
		},
		{
			"id": "macho_brace",
			"name": "Macho Brace",
			"price": 2000,
			"desc": "Doubles Effort Values (EVs) gained from defeated opponents.",
		},
		{
			"id": "clear_amulet",
			"name": "Clear Amulet",
			"price": 1800,
			"desc": "Prevents Intimidate and opponent moves from lowering stats.",
		},
		{
			"id": "scope_lens",
			"name": "Scope Lens",
			"price": 1800,
			"desc": "Boosts the holder's Critical Hit stage by +1.",
		},
		{
			"id": "razor_claw",
			"name": "Razor Claw",
			"price": 1800,
			"desc": "Boosts the holder's Critical Hit stage by +1.",
		},
		{
			"id": "shed_shell",
			"name": "Shed Shell",
			"price": 1600,
			"desc": "Allows switching out even when trapped by Arena Trap, Shadow Tag, or Mean Look.",
		},
		{
			"id": "life_orb",
			"name": "Life Orb (Volatile Core)",
			"price": 3400,
			"desc": "Boosts all move damage by 1.3x at the cost of 8% max HP recoil per attack.",
		},
		{
			"id": "choice_band",
			"name": "Choice Band",
			"price": 3400,
			"desc": "Boosts Attack by 1.4x, but locks into the first move cast until bench-swap.",
		},
		{
			"id": "choice_specs",
			"name": "Choice Specs",
			"price": 3400,
			"desc": "Boosts Sp. Atk by 1.4x, but locks into the first move cast until bench-swap.",
		},
		{
			"id": "choice_scarf",
			"name": "Choice Scarf",
			"price": 3400,
			"desc": "Boosts Move Speed & Cooldown Recovery by 1.35x; locks into first move until swap.",
		},
		{
			"id": "rocky_helmet",
			"name": "Rocky Helmet (Spiked Carapace)",
			"price": 3000,
			"desc": "Deals 12% max HP chip damage to melee attackers on contact.",
		},
	],
	"BP Exchange": [
		{ "id": "ability_capsule",  "name": "Ability Capsule",          "bp": 30, "desc": "Swaps standard abilities (including Head/Body parents for fusions)." },
		{ "id": "ability_patch",    "name": "Ability Patch",            "bp": 50, "desc": "Unlocks & equips Hidden Ability (either parent for fusions)." },
		{ "id": "adamant_mint",     "name": "Adamant Mint",             "bp": 20, "desc": "Overrides stat modifiers to Adamant (+ATK / -SP.ATK)." },
		{ "id": "modest_mint",      "name": "Modest Mint",              "bp": 20, "desc": "Overrides stat modifiers to Modest (+SP.ATK / -ATK)." },
		{ "id": "jolly_mint",       "name": "Jolly Mint",               "bp": 20, "desc": "Overrides stat modifiers to Jolly (+SPD / -SP.ATK)." },
		{ "id": "timid_mint",       "name": "Timid Mint",               "bp": 20, "desc": "Overrides stat modifiers to Timid (+SPD / -ATK)." },
		{ "id": "bold_mint",        "name": "Bold Mint",                "bp": 20, "desc": "Overrides stat modifiers to Bold (+DEF / -ATK)." },
		{ "id": "calm_mint",        "name": "Calm Mint",                "bp": 20, "desc": "Overrides stat modifiers to Calm (+SP.DEF / -ATK)." },
		{ "id": "life_orb",         "name": "Life Orb (Volatile Core)", "bp": 24, "desc": "1.3x damage at 8% max HP recoil per attack." },
		{ "id": "choice_band",      "name": "Choice Band",              "bp": 24, "desc": "1.4x Attack; locks into first move until bench-swap." },
		{ "id": "choice_specs",     "name": "Choice Specs",             "bp": 24, "desc": "1.4x Sp. Atk; locks into first move until bench-swap." },
		{ "id": "choice_scarf",     "name": "Choice Scarf",             "bp": 24, "desc": "1.35x Move Speed & Cooldown Recovery; locks into first move." },
		{ "id": "assault_vest",     "name": "Assault Vest (Basalt Plate)", "bp": 20, "desc": "1.45x Sp. Def while disabling Status/Utility moves." },
		{ "id": "rocky_helmet",     "name": "Rocky Helmet",             "bp": 20, "desc": "Deals 12% max HP chip damage to melee attackers." },
		{ "id": "focus_sash",       "name": "Focus Sash",               "bp": 16, "desc": "Survive a lethal hit from 100% HP at 1 HP." },
		{ "id": "leftovers",        "name": "Leftovers (Amber Siphon)", "bp": 18, "desc": "Restores 4% max HP every 4.0s in real time." },
		{ "id": "heavy_duty_boots", "name": "Heavy-Duty Boots",         "bp": 16, "desc": "Immune to Stealth Rock, Spikes, Toxic Spikes & Sticky Web." },
	],
}

@export var pixel_font: Font
@export var shop_title: String = "SUPPLY SHOP"

var _active_category: String = "Healing"
var _wallet_label: Label
var _confirm_label: Label
var _tabs_hbox: HFlowContainer
var _items_list: VBoxContainer
var _tab_buttons: Dictionary = {}

const BG_PANEL := Color(0.08, 0.09, 0.13, 0.98)
const BORDER_PANEL := Color(0.88, 0.66, 0.20, 1.0)
const BG_ROW := Color(0.13, 0.15, 0.21, 1.0)


func _ready() -> void:
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

	if not GameState.wallet_changed.is_connected(_on_wallet_changed):
		GameState.wallet_changed.connect(_on_wallet_changed)
	if not GameState.battle_points_changed.is_connected(_on_battle_points_changed):
		GameState.battle_points_changed.connect(_on_battle_points_changed)

	_update_wallet_label(GameState.wallet)
	_select_category("Healing")


func _exit_tree() -> void:
	if GameState.wallet_changed.is_connected(_on_wallet_changed):
		GameState.wallet_changed.disconnect(_on_wallet_changed)
	if GameState.battle_points_changed.is_connected(_on_battle_points_changed):
		GameState.battle_points_changed.disconnect(_on_battle_points_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.0, 0.0, 0.0, 0.65)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_box_style(BG_PANEL, BORDER_PANEL, 2, 6))
	margin.add_child(panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 4)
	panel.add_child(root_vbox)

	# Header
	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 6)
	root_vbox.add_child(header_hbox)

	var title := Label.new()
	title.text = shop_title
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(title, 10, Color(1.0, 0.88, 0.42))
	header_hbox.add_child(title)

	_wallet_label = Label.new()
	_wallet_label.text = "WALLET: 0G"
	_style_label(_wallet_label, 9, Color(0.55, 0.96, 0.68))
	header_hbox.add_child(_wallet_label)

	var close_btn := _make_button("CLOSE", Color(0.28, 0.13, 0.14), Color(0.88, 0.36, 0.36))
	close_btn.pressed.connect(close)
	header_hbox.add_child(close_btn)

	# Category tabs (wraps cleanly for 6 categories at 384x240)
	_tabs_hbox = HFlowContainer.new()
	_tabs_hbox.add_theme_constant_override("h_separation", 4)
	_tabs_hbox.add_theme_constant_override("v_separation", 3)
	root_vbox.add_child(_tabs_hbox)

	var tab_controls: Array[Control] = []
	for category_name in SHOP_CATALOG.keys():
		var cat: String = str(category_name)
		var tab_btn := _make_button(cat.to_upper(), Color(0.14, 0.17, 0.24), Color(0.45, 0.54, 0.68))
		tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_btn.pressed.connect(func() -> void: _select_category(cat))
		_tabs_hbox.add_child(tab_btn)
		_tab_buttons[cat] = tab_btn
		tab_controls.append(tab_btn)

	UIFocusHelper.ensure_focus_mode_all(tab_controls)
	UIFocusHelper.wire_horizontal_row(tab_controls, true)
	UIFocusHelper.focus_first_valid(tab_controls, 0)

	# Scrollable catalog list
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	_items_list = VBoxContainer.new()
	_items_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_items_list)

	# Confirmation line
	_confirm_label = Label.new()
	_confirm_label.text = "Choose an item to purchase."
	_style_label(_confirm_label, 7, Color(0.76, 0.86, 0.96))
	root_vbox.add_child(_confirm_label)


func _on_wallet_changed(new_balance: int) -> void:
	_update_wallet_label(new_balance)
	_refresh_items()


func _on_battle_points_changed(_new_bp: int) -> void:
	_update_wallet_label(GameState.wallet)
	_refresh_items()


func _update_wallet_label(balance: int) -> void:
	if _wallet_label != null:
		_wallet_label.text = "WALLET: %dG | %d BP" % [balance, GameState.battle_points]


func _select_category(category_name: String) -> void:
	if not SHOP_CATALOG.has(category_name):
		return
	_active_category = category_name
	for cat_key in _tab_buttons.keys():
		var btn: Button = _tab_buttons[cat_key]
		var active := (str(cat_key) == _active_category)
		btn.add_theme_stylebox_override(
			"normal",
			_make_box_style(
				Color(0.28, 0.22, 0.10) if active else Color(0.14, 0.17, 0.24),
				Color(0.98, 0.78, 0.24) if active else Color(0.42, 0.50, 0.64),
				1,
				3
			)
		)
	_refresh_items()


func _refresh_items() -> void:
	if _items_list == null:
		return
	for child in _items_list.get_children():
		child.queue_free()

	var entries: Array = SHOP_CATALOG.get(_active_category, [])
	for item_entry in entries:
		var item_id: String = str(item_entry["id"])
		var item_name: String = str(item_entry["name"])
		var is_bp: bool = item_entry.has("bp")
		var price: int = int(item_entry["bp"]) if is_bp else int(item_entry["price"])
		var desc: String = str(item_entry["desc"])
		var owned: int = int(GameState.bag.get(item_id, 0))
		var can_afford: bool = (GameState.battle_points >= price) if is_bp else (GameState.wallet >= price)

		var row_panel := PanelContainer.new()
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_panel.add_theme_stylebox_override("panel", _make_box_style(BG_ROW, Color(0.28, 0.34, 0.44), 1, 4))
		_items_list.add_child(row_panel)

		var row_hbox := HBoxContainer.new()
		row_hbox.add_theme_constant_override("separation", 6)
		row_panel.add_child(row_hbox)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 1)
		row_hbox.add_child(info_vbox)

		var name_lbl := Label.new()
		name_lbl.text = "%s   (OWNED: %d)" % [item_name.to_upper(), owned]
		_style_label(name_lbl, 8, Color(0.98, 0.94, 0.80))
		info_vbox.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = desc
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(desc_lbl, 7, Color(0.75, 0.80, 0.88))
		info_vbox.add_child(desc_lbl)

		var right_vbox := VBoxContainer.new()
		right_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		right_vbox.add_theme_constant_override("separation", 2)
		row_hbox.add_child(right_vbox)

		var price_lbl := Label.new()
		price_lbl.text = ("%d BP" % price) if is_bp else ("%dG" % price)
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_label(price_lbl, 8, (Color(0.76, 0.58, 1.0) if is_bp else Color(1.0, 0.84, 0.32)) if can_afford else Color(0.85, 0.42, 0.42))
		right_vbox.add_child(price_lbl)

		var buy_btn := _make_button("EXCHANGE" if is_bp else "BUY", Color(0.20, 0.14, 0.30) if is_bp else Color(0.14, 0.28, 0.20), Color(0.76, 0.56, 1.0) if is_bp else Color(0.45, 0.88, 0.62))
		buy_btn.disabled = not can_afford
		buy_btn.pressed.connect(func() -> void: _attempt_buy(item_id, item_name, price, is_bp))
		right_vbox.add_child(buy_btn)


func _attempt_buy(item_id: String, item_name: String, price: int, is_bp: bool = false) -> void:
	var ok: bool = GameState.buy_bp_item(item_id, price, 1, true) if is_bp else GameState.buy_item(item_id, price, 1, true)
	if ok:
		BattleSFX.play_cue("buy", self)
		var new_owned: int = int(GameState.bag.get(item_id, 0))
		var cost_txt := "%d BP" % price if is_bp else "%dG" % price
		_confirm_label.text = "Purchased %s for %s! (Owned: %d)" % [item_name, cost_txt, new_owned]
		_confirm_label.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
		_update_wallet_label(GameState.wallet)
		_refresh_items()
	else:
		_confirm_label.text = "Not enough %s for %s!" % ["BP" if is_bp else "gold", item_name]
		_confirm_label.add_theme_color_override("font_color", Color(0.95, 0.45, 0.45))


func _style_label(lbl: Label, font_size: int, color: Color) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _make_button(label_text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.add_theme_font_size_override("font_size", 7)
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border, 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.15), border.lightened(0.15), 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.15), Color(0.0, 0.90, 1.0), 1, 3))
	btn.add_theme_stylebox_override("pressed", _make_box_style(bg.darkened(0.15), border, 1, 3))
	btn.add_theme_stylebox_override("disabled", _make_box_style(Color(0.10, 0.11, 0.14), Color(0.26, 0.28, 0.32), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.52))
	return btn


func _make_box_style(bg: Color, border: Color, border_width: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = maxi(2, pad - 1)
	sb.content_margin_bottom = maxi(2, pad - 1)
	return sb
