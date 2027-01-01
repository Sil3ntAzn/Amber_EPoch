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
			"id": "antidote",
			"name": "Antidote",
			"price": 100,
			"desc": "Cures Poison status on a party member.",
		},
		{
			"id": "super_potion",
			"name": "Super Potion",
			"price": 300,
			"desc": "Restores 60 HP to a party member.",
		},
		{
			"id": "hyper_potion",
			"name": "Hyper Potion",
			"price": 1200,
			"min_trials": 2,
			"desc": "Restores 150 HP to a conscious party member.",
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
		{
			"id": "escape_rope",
			"name": "Escape Rope",
			"price": 550,
			"desc": "Sturdy expedition rope to return safely from caves, ruins, or dungeons.",
		},
		{
			"id": "repel",
			"name": "Repel",
			"price": 350,
			"desc": "Keeps lower-level wild creatures away for 100 steps.",
		},
		{
			"id": "super_repel",
			"name": "Super Repel",
			"price": 500,
			"min_trials": 1,
			"desc": "Keeps lower-level wild creatures away for 200 steps.",
		},
		{
			"id": "max_repel",
			"name": "Max Repel",
			"price": 700,
			"min_trials": 2,
			"desc": "Keeps lower-level wild creatures away for 250 steps.",
		},
		{
			"id": "dna_splicer",
			"name": "DNA Splicer",
			"price": 300,
			"desc": "Use from Bag (KEY ITEMS) to fuse two creatures via the Fuse Crucible!",
		},
		{
			"id": "helix_reverser",
			"name": "DNA Reverser",
			"price": 250,
			"desc": "Reverses a fused creature's Head and Body halves in the Fuse Crucible.",
		},
		{
			"id": "prime_splicer",
			"name": "Super Splicer",
			"price": 600,
			"min_trials": 1,
			"desc": "Upgraded DNA Splicer that preserves the higher level when fusing!",
		},
	],
	"Catch Orbs": [
		{ "id": "amber_orb",   "name": "Pokeball",   "price": 200,  "min_trials": 0, "desc": "Classic red-and-white Pokeball (1.0x). Buy 10+ for a free Premier Ball!" },
		{ "id": "heal_ball",   "name": "Heal Ball",   "price": 400,  "min_trials": 0, "desc": "Restores full HP & cures status immediately on catch." },
		{ "id": "nest_ball",   "name": "Nest Ball",   "price": 1000, "min_trials": 0, "desc": "1x to 4x catch rate on lower-level wild creatures." },
		{ "id": "great_ball",  "name": "Great Ball",  "price": 600,  "min_trials": 1, "desc": "High-performance blue-and-red ball (1.5x catch rate)." },
		{ "id": "quick_ball",  "name": "Quick Ball",  "price": 1000, "min_trials": 1, "desc": "5x catch rate on Turn 1 / opening 15s of battle." },
		{ "id": "dusk_ball",   "name": "Dusk Ball",   "price": 1000, "min_trials": 1, "desc": "3x catch rate at Night or in Caves/Underground." },
		{ "id": "net_ball",    "name": "Net Ball",    "price": 1000, "min_trials": 1, "desc": "3.5x catch rate on Water- and Bug-type targets." },
		{ "id": "dive_ball",   "name": "Dive Ball",   "price": 1000, "min_trials": 1, "desc": "3.5x catch rate in Aquatic/Coastal arenas or during Rain." },
		{ "id": "timer_ball",  "name": "Timer Ball",  "price": 1000, "min_trials": 2, "desc": "Scales 1x to 4x over longer battle durations." },
		{ "id": "repeat_ball", "name": "Repeat Ball", "price": 1000, "min_trials": 2, "desc": "3.5x catch rate on species already in your Paleodex." },
		{ "id": "luxury_ball", "name": "Luxury Ball", "price": 1500, "min_trials": 2, "desc": "Doubles Friendship/Loyalty gains at Kindle Campfire." },
		{ "id": "ultra_ball",  "name": "Ultra Ball",  "price": 1200, "min_trials": 3, "desc": "Charcoal-and-gold high-performance ball (2.0x catch rate)." },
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
var _qty_modal: ShopQuantityModal = null

const BG_PANEL := Color("#1A1B20")
const BORDER_PANEL := Color("#8C6239")
const BG_ROW := Color("#15161B")


func _ready() -> void:
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	MesozoicUIStyle.push_modal_overlay(self)
	_build_ui()

	if not GameState.wallet_changed.is_connected(_on_wallet_changed):
		GameState.wallet_changed.connect(_on_wallet_changed)
	if not GameState.battle_points_changed.is_connected(_on_battle_points_changed):
		GameState.battle_points_changed.connect(_on_battle_points_changed)

	_update_wallet_label(GameState.wallet)
	_select_category("Healing")


func _exit_tree() -> void:
	MesozoicUIStyle.pop_modal_overlay(self)
	if GameState.wallet_changed.is_connected(_on_wallet_changed):
		GameState.wallet_changed.disconnect(_on_wallet_changed)
	if GameState.battle_points_changed.is_connected(_on_battle_points_changed):
		GameState.battle_points_changed.disconnect(_on_battle_points_changed)


func _input(event: InputEvent) -> void:
	if is_instance_valid(_qty_modal):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if is_instance_valid(_qty_modal):
		_qty_modal.queue_free()
		_qty_modal = null
	closed.emit()
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.name = "SupplyShopBasaltRoot"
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
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(7, 6, false))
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
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(title, 8, Color(1.0, 0.88, 0.42))
	header_hbox.add_child(title)

	_wallet_label = Label.new()
	_wallet_label.text = "WALLET: ₽0"
	_style_label(_wallet_label, 7, Color(0.55, 0.96, 0.68))
	header_hbox.add_child(_wallet_label)

	var close_btn := _make_button("CLOSE", Color(0.28, 0.13, 0.14), Color(0.88, 0.36, 0.36), false, true)
	close_btn.custom_minimum_size = Vector2(36.0, 14.0)
	close_btn.pressed.connect(close)
	header_hbox.add_child(close_btn)

	# Category tabs (wraps cleanly for 6 categories at 384x240)
	_tabs_hbox = HFlowContainer.new()
	_tabs_hbox.add_theme_constant_override("h_separation", 4)
	_tabs_hbox.add_theme_constant_override("v_separation", 3)
	root_vbox.add_child(_tabs_hbox)

	var tab_controls: Array[Control] = []
	const TAB_SHORT_LABELS: Dictionary = {
		"Healing": "HEALING",
		"Catch Orbs": "BALLS",
		"Nature Mints": "MINTS",
		"Vitamins": "VITAMINS",
		"EV Berries": "BERRIES",
		"Held Items": "RELICS",
		"BP Exchange": "BP SHOP",
	}
	for category_name in SHOP_CATALOG.keys():
		var cat: String = str(category_name)
		var display_cat: String = str(TAB_SHORT_LABELS.get(cat, cat.to_upper()))
		var tab_btn := _make_button(display_cat, MesozoicUIStyle.COL_BASALT_RAISED, MesozoicUIStyle.COL_BRONZE_BORDER)
		if cat == "Catch Orbs":
			tab_btn.icon = PokeBallDatabase.get_ball_icon("poke_ball", 9, false)
			tab_btn.expand_icon = false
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
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(scroll)
	root_vbox.add_child(scroll)

	var list_margin := MarginContainer.new()
	list_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_margin.add_theme_constant_override("margin_right", 10)
	scroll.add_child(list_margin)

	_items_list = VBoxContainer.new()
	_items_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_list.add_theme_constant_override("separation", 3)
	list_margin.add_child(_items_list)

	# Confirmation line
	_confirm_label = Label.new()
	_confirm_label.text = "Choose an item to purchase."
	_confirm_label.clip_text = true
	_confirm_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_label(_confirm_label, 6, Color(0.76, 0.86, 0.96))
	root_vbox.add_child(_confirm_label)


func _on_wallet_changed(new_balance: int) -> void:
	_update_wallet_label(new_balance)
	_refresh_items()


func _on_battle_points_changed(_new_bp: int) -> void:
	_update_wallet_label(GameState.wallet)
	_refresh_items()


func _update_wallet_label(balance: int) -> void:
	if _wallet_label != null:
		_wallet_label.text = "WALLET: %s | %d BP" % [GameState.format_pokedollars(balance), GameState.battle_points]


func _select_category(category_name: String) -> void:
	if not SHOP_CATALOG.has(category_name):
		return
	_active_category = category_name
	for cat_key in _tab_buttons.keys():
		var btn: Button = _tab_buttons[cat_key]
		var active := (str(cat_key) == _active_category)
		MesozoicUIStyle.style_bronze_button(btn, pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font(), 5, active, false)
	_refresh_items()


func _refresh_items() -> void:
	if _items_list == null:
		return
	for child in _items_list.get_children():
		child.queue_free()

	var entries: Array = []
	var cleared_trials: int = GameState.crest_count
	var cur_act: int = GameState.main_story_act
	if _active_category == "Held Items":
		for rel_e in RelicDistributionDB.get_shop_relic_entries(true, cur_act, cleared_trials):
			entries.append({
				"id": str(rel_e["relic_id"]),
				"name": str(rel_e["display_name"]),
				"price": int(rel_e["price_currency"]),
				"min_trials": int(rel_e["required_crests"]),
				"unlocked_override": bool(rel_e["unlocked"]),
				"lock_reason": str(rel_e["lock_reason"]),
				"desc": str(rel_e["desc"]),
			})
	elif _active_category == "BP Exchange":
		var seen_bp: Dictionary = {}
		for rel_e in RelicDistributionDB.get_bp_exchange_relic_entries(true, cur_act, cleared_trials):
			var rid := str(rel_e["relic_id"])
			seen_bp[rid] = true
			entries.append({
				"id": rid,
				"name": str(rel_e["display_name"]),
				"bp": int(rel_e["price_bp"]),
				"min_trials": int(rel_e["bp_required_crests"]),
				"unlocked_override": bool(rel_e["unlocked"]),
				"lock_reason": str(rel_e["lock_reason"]),
				"desc": str(rel_e["desc"]),
			})
		for raw_bp in (SHOP_CATALOG.get("BP Exchange", []) as Array):
			var bp_d := raw_bp as Dictionary
			if not seen_bp.has(str(bp_d.get("id", ""))):
				entries.append(bp_d)
	else:
		entries = SHOP_CATALOG.get(_active_category, [])

	for item_entry in entries:
		var item_id: String = str(item_entry["id"])
		var item_name: String = str(item_entry["name"])
		var req_trials: int = int(item_entry.get("min_trials", 0))
		var unlocked: bool = bool(item_entry["unlocked_override"]) if item_entry.has("unlocked_override") else (cleared_trials >= req_trials)
		var lock_txt: String = str(item_entry.get("lock_reason", ""))
		var is_bp: bool = item_entry.has("bp")
		var price: int = int(item_entry["bp"]) if is_bp else int(item_entry["price"])
		var desc: String = str(item_entry["desc"]) if unlocked else (("%s — Advance Story Act / Crests to stock." % lock_txt) if not lock_txt.is_empty() else ("LOCKED — Clear %d Warden Trial(s) to stock." % req_trials))
		var owned: int = PokeBallDatabase.owned_quantity(GameState.bag, item_id)
		var can_afford: bool = unlocked and ((GameState.battle_points >= price) if is_bp else (GameState.wallet >= price))

		var row_panel := PanelContainer.new()
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row_panel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.make_chamfered_card_9slice(
				BG_ROW,
				MesozoicUIStyle.COL_BRONZE_BORDER if unlocked else MesozoicUIStyle.COL_BRONZE_DIM,
				5, 3, 2, true
			)
		)
		_items_list.add_child(row_panel)

		var row_hbox := HBoxContainer.new()
		row_hbox.add_theme_constant_override("separation", 6)
		row_panel.add_child(row_hbox)

		if PokeBallDatabase.is_ball_item(item_id):
			var ball_ic := TextureRect.new()
			ball_ic.name = "ShopBallIcon_%s" % PokeBallDatabase.normalize_ball_id(item_id)
			ball_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ball_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ball_ic.custom_minimum_size = Vector2(14.0, 14.0)
			ball_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ball_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ball_ic.texture = PokeBallDatabase.get_ball_texture(item_id, not unlocked, false)
			row_hbox.add_child(ball_ic)
		elif RelicManager.has_relic_def(item_id):
			var rel_ic := TextureRect.new()
			rel_ic.name = "ShopRelicIcon_%s" % RelicManager.normalize_id(item_id)
			rel_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rel_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rel_ic.custom_minimum_size = Vector2(14.0, 14.0)
			rel_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rel_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rel_ic.texture = RelicManager.get_relic_icon_texture(item_id)
			if not unlocked:
				rel_ic.modulate = Color(0.45, 0.45, 0.50, 0.75)
			row_hbox.add_child(rel_ic)
		else:
			var item_ic := TextureRect.new()
			item_ic.name = "ShopItemIcon_%s" % item_id
			item_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			item_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			item_ic.custom_minimum_size = Vector2(14.0, 14.0)
			item_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			item_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			item_ic.texture = HD2DMenuIcons.get_item_preview_icon(item_id, _active_category.to_upper(), MesozoicUIStyle.COL_AMBER_GOLD)
			if not unlocked:
				item_ic.modulate = Color(0.45, 0.45, 0.50, 0.75)
			row_hbox.add_child(item_ic)

		var info_vbox := VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 1)
		row_hbox.add_child(info_vbox)

		var name_lbl := Label.new()
		name_lbl.text = "%s   (OWNED: %d)" % [item_name.to_upper(), owned]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_style_label(name_lbl, 7, Color(0.98, 0.94, 0.80))
		info_vbox.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = desc
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.custom_minimum_size = Vector2(40.0, 0.0)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(desc_lbl, 6, Color(0.75, 0.80, 0.88))
		info_vbox.add_child(desc_lbl)

		var right_vbox := VBoxContainer.new()
		right_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		right_vbox.add_theme_constant_override("separation", 2)
		row_hbox.add_child(right_vbox)

		var price_lbl := Label.new()
		price_lbl.text = ("%d BP" % price) if is_bp else GameState.format_pokedollars(price)
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_label(price_lbl, 8, (Color(0.76, 0.58, 1.0) if is_bp else Color(1.0, 0.84, 0.32)) if can_afford else Color(0.85, 0.42, 0.42))
		right_vbox.add_child(price_lbl)

		var buy_btn := _make_button("EXCHANGE" if is_bp else "BUY", Color(0.20, 0.14, 0.30) if is_bp else Color(0.14, 0.28, 0.20), Color(0.76, 0.56, 1.0) if is_bp else Color(0.45, 0.88, 0.62), can_afford, false)
		buy_btn.name = "ShopBuyBtn_%s" % item_id
		buy_btn.custom_minimum_size = Vector2(54.0 if is_bp else 44.0, 15.0)
		buy_btn.disabled = not can_afford
		buy_btn.pressed.connect(func() -> void: _open_quantity_picker(item_id, item_name, price, is_bp))
		right_vbox.add_child(buy_btn)


func _open_quantity_picker(item_id: String, item_name: String, unit_price: int, is_bp: bool = false) -> void:
	if is_instance_valid(_qty_modal):
		return
	if item_id.begins_with("tm_"):
		_attempt_buy(item_id, item_name, unit_price, is_bp, 1)
		return
	var on_ok := func(qty: int) -> void:
		_qty_modal = null
		_attempt_buy(item_id, item_name, unit_price, is_bp, qty)
	_qty_modal = ShopQuantityModal.open_for(self, {
		"mode": "bp" if is_bp else "buy",
		"item_id": item_id,
		"item_name": item_name,
		"unit_price": unit_price,
		"owned": PokeBallDatabase.owned_quantity(GameState.bag, item_id),
		"pixel_font": pixel_font,
		"on_confirm": on_ok,
	})
	_qty_modal.cancelled.connect(func() -> void: _qty_modal = null)


func _attempt_buy(item_id: String, item_name: String, price: int, is_bp: bool = false, quantity: int = 1) -> void:
	var qty := maxi(1, quantity)
	var ok: bool = GameState.buy_bp_item(item_id, price, qty, true) if is_bp else GameState.buy_item(item_id, price, qty, true)
	if ok:
		BattleSFX.play_cue("buy", self)
		var new_owned: int = PokeBallDatabase.owned_quantity(GameState.bag, item_id)
		var total_cost := price * qty
		var cost_txt := "%d BP" % total_cost if is_bp else GameState.format_pokedollars(total_cost)
		if (not is_bp) and PokeBallDatabase.is_ball_item(item_id) and PokeBallDatabase.normalize_ball_id(item_id) == "poke_ball" and qty >= 10:
			var bonus_p: int = int(qty / 10)
			_confirm_label.text = "Purchased %dx %s for %s + %d FREE PREMIER BALL! (Owned: %d)" % [qty, item_name, cost_txt, bonus_p, new_owned]
		else:
			_confirm_label.text = "Purchased %dx %s for %s! (Owned: %d)" % [qty, item_name, cost_txt, new_owned]
		_confirm_label.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
		_update_wallet_label(GameState.wallet)
		_refresh_items()
	else:
		_confirm_label.text = "Not enough %s for %dx %s!" % ["BP" if is_bp else "Pokédollars", qty, item_name]
		_confirm_label.add_theme_color_override("font_color", Color(0.95, 0.45, 0.45))


func _style_label(lbl: Label, font_size: int, color: Color) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)


func _make_button(label_text: String, _bg: Color, _border: Color, is_primary: bool = false, is_danger: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fnt: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_pixel_font()
	MesozoicUIStyle.style_bronze_button(btn, fnt, 5, is_primary, is_danger)
	return btn
