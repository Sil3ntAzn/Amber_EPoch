class_name WardrobeUI
extends CanvasLayer

## Sparkcrag Trading Post Trainer Boutique & Wardrobe System (res://ui/wardrobe_ui.gd).
##
## Lets players purchase and equip pixel-art Hats, Jackets/Cloaks, and Color Palettes
## that update BOTH the OverworldPlayer sprite and HD2DBattleStage trainer sprite LIVE!
## Also houses the Post-Game Superboss exclusive "Champion's Relic Cloak" & "First Accord Gilt".

signal wardrobe_updated(wardrobe_state: Dictionary)
signal closed

const HATS_CATALOG: Dictionary = {
	"explorer_cap": { "name": "Explorer Cap", "price": 0, "color": Color("#D88238"), "exclusive": false },
	"amber_safari_hat": { "name": "Amber Safari Hat", "price": 400, "color": Color("#E8B448"), "exclusive": false },
	"volcanic_visor": { "name": "Volcanic Visor", "price": 650, "color": Color("#E04A34"), "exclusive": false },
	"warden_beret": { "name": "Warden Beret", "price": 800, "color": Color("#3C7AD6"), "exclusive": false },
	"fossil_crown": { "name": "Fossil Crown", "price": 900, "color": Color("#F4CC58"), "exclusive": false },
}

const JACKETS_CATALOG: Dictionary = {
	"scout_jacket": { "name": "Scout Jacket", "price": 0, "color": Color("#4C749A"), "exclusive": false },
	"canopy_poncho": { "name": "Canopy Poncho", "price": 550, "color": Color("#48964E"), "exclusive": false },
	"basalt_trench": { "name": "Basalt Trenchcoat", "price": 600, "color": Color("#464C5C"), "exclusive": false },
	"syndicate_coat": { "name": "Obsidian Syndicate Coat", "price": 1200, "color": Color("#2E243C"), "exclusive": false },
	"champions_relic_cloak": { "name": "Champion's Relic Cloak", "price": 0, "color": Color("#F4C444"), "exclusive": true },
}

const PALETTES_CATALOG: Dictionary = {
	"amber_gold": { "name": "Amber Gold", "price": 0, "tint": Color(1.0, 1.0, 1.0, 1.0), "accent": Color("#FFB84D"), "exclusive": false },
	"crimson_ember": { "name": "Crimson Ember", "price": 350, "tint": Color(1.0, 0.86, 0.82, 1.0), "accent": Color("#F04E38"), "exclusive": false },
	"cobalt_tide": { "name": "Cobalt Tide", "price": 350, "tint": Color(0.84, 0.94, 1.0, 1.0), "accent": Color("#3C9CF0"), "exclusive": false },
	"emerald_canopy": { "name": "Emerald Canopy", "price": 350, "tint": Color(0.86, 1.0, 0.88, 1.0), "accent": Color("#4CD468"), "exclusive": false },
	"obsidian_royal": { "name": "Obsidian Royal", "price": 500, "tint": Color(0.90, 0.84, 1.0, 1.0), "accent": Color("#B670FF"), "exclusive": false },
	"first_accord_gilt": { "name": "First Accord Gilt", "price": 0, "tint": Color(1.0, 0.96, 0.80, 1.0), "accent": Color("#FFE066"), "exclusive": true },
}

@export var pixel_font: Font
var target_player: OverworldPlayer = null
var target_battle_stage: HD2DBattleStage = null

var _status_lbl: Label = null
var _wallet_lbl: Label = null
var _items_box: VBoxContainer = null
var _active_slot: String = "hat"


static func make_default_wardrobe() -> Dictionary:
	return {
		"hat": "explorer_cap",
		"jacket": "scout_jacket",
		"palette": "amber_gold",
		"owned_hats": ["explorer_cap"],
		"owned_jackets": ["scout_jacket"],
		"owned_palettes": ["amber_gold"],
	}


static func ensure_wardrobe() -> Dictionary:
	if GameState == null:
		return make_default_wardrobe()
	if not (GameState.trainer_wardrobe is Dictionary) or GameState.trainer_wardrobe.is_empty():
		GameState.trainer_wardrobe = make_default_wardrobe()
	var w := GameState.trainer_wardrobe
	if not w.has("owned_hats"):
		w["owned_hats"] = ["explorer_cap"]
	if not w.has("owned_jackets"):
		w["owned_jackets"] = ["scout_jacket"]
	if not w.has("owned_palettes"):
		w["owned_palettes"] = ["amber_gold"]
	return w


static func _get_slot_catalog(slot: String) -> Dictionary:
	match slot:
		"hat": return HATS_CATALOG
		"jacket": return JACKETS_CATALOG
		"palette": return PALETTES_CATALOG
		_: return {}


static func _get_owned_key(slot: String) -> String:
	match slot:
		"hat": return "owned_hats"
		"jacket": return "owned_jackets"
		"palette": return "owned_palettes"
		_: return "owned_hats"


static func unlock_cosmetic(slot: String, item_id: String, auto_equip: bool = false, auto_save: bool = false) -> bool:
	var cat := _get_slot_catalog(slot)
	var key := item_id.strip_edges().to_lower()
	if cat.is_empty() or not cat.has(key):
		return false
	var w := ensure_wardrobe()
	var okey := _get_owned_key(slot)
	var owned: Array = w.get(okey, []) as Array
	if not owned.has(key):
		owned.append(key)
		w[okey] = owned
	if auto_equip:
		w[slot] = key
	if auto_save and GameState != null:
		GameState.save_game()
	return true


static func buy_cosmetic(slot: String, item_id: String, auto_equip: bool = true, auto_save: bool = false) -> Dictionary:
	var cat := _get_slot_catalog(slot)
	var key := item_id.strip_edges().to_lower()
	if cat.is_empty() or not cat.has(key):
		return { "ok": false, "reason": "unknown_cosmetic" }
	var meta: Dictionary = cat[key] as Dictionary
	if bool(meta.get("exclusive", false)):
		return { "ok": false, "reason": "exclusive_unlock_only" }
	var w := ensure_wardrobe()
	var okey := _get_owned_key(slot)
	var owned: Array = w.get(okey, []) as Array
	if owned.has(key):
		if auto_equip:
			w[slot] = key
		return { "ok": true, "already_owned": true, "slot": slot, "item_id": key }

	var price: int = int(meta.get("price", 0))
	if GameState.wallet < price:
		return { "ok": false, "reason": "insufficient_gold", "price": price, "have": GameState.wallet }
	GameState.wallet = maxi(0, GameState.wallet - price)
	GameState.wallet_changed.emit(GameState.wallet)
	owned.append(key)
	w[okey] = owned
	if auto_equip:
		w[slot] = key
	if auto_save:
		GameState.save_game()
	return { "ok": true, "slot": slot, "item_id": key, "price_paid": price, "wallet_left": GameState.wallet }


static func equip_cosmetic(slot: String, item_id: String, player: OverworldPlayer = null, stage: HD2DBattleStage = null, auto_save: bool = false) -> Dictionary:
	var cat := _get_slot_catalog(slot)
	var key := item_id.strip_edges().to_lower()
	if cat.is_empty() or not cat.has(key):
		return { "ok": false, "reason": "unknown_cosmetic" }
	var w := ensure_wardrobe()
	var okey := _get_owned_key(slot)
	var owned: Array = w.get(okey, []) as Array
	if not owned.has(key):
		return { "ok": false, "reason": "not_owned" }
	w[slot] = key
	if player != null:
		apply_to_overworld_player(player)
	if stage != null:
		apply_to_battle_stage(stage)
	if auto_save and GameState != null:
		GameState.save_game()
	return { "ok": true, "slot": slot, "equipped": key, "wardrobe": w.duplicate(true) }


static func get_visual_profile() -> Dictionary:
	var w := ensure_wardrobe()
	var pal_id := str(w.get("palette", "amber_gold"))
	var hat_id := str(w.get("hat", "explorer_cap"))
	var jac_id := str(w.get("jacket", "scout_jacket"))
	var pal: Dictionary = PALETTES_CATALOG.get(pal_id, PALETTES_CATALOG["amber_gold"]) as Dictionary
	var hat: Dictionary = HATS_CATALOG.get(hat_id, HATS_CATALOG["explorer_cap"]) as Dictionary
	var jac: Dictionary = JACKETS_CATALOG.get(jac_id, JACKETS_CATALOG["scout_jacket"]) as Dictionary
	return {
		"hat_id": hat_id,
		"hat_name": str(hat.get("name", "Explorer Cap")),
		"hat_color": hat.get("color", Color("#D88238")) as Color,
		"jacket_id": jac_id,
		"jacket_name": str(jac.get("name", "Scout Jacket")),
		"jacket_color": jac.get("color", Color("#4C749A")) as Color,
		"palette_id": pal_id,
		"palette_name": str(pal.get("name", "Amber Gold")),
		"sprite_tint": pal.get("tint", Color.WHITE) as Color,
		"accent_color": pal.get("accent", Color("#FFB84D")) as Color,
		"has_relic_cloak": jac_id == "champions_relic_cloak",
	}


static func apply_to_overworld_player(player: OverworldPlayer) -> Dictionary:
	var prof := get_visual_profile()
	if player == null or not is_instance_valid(player):
		return prof
	player.set_meta("wardrobe_hat", prof["hat_id"])
	player.set_meta("wardrobe_jacket", prof["jacket_id"])
	player.set_meta("wardrobe_palette", prof["palette_id"])
	var sp := player.get_character_sprite()
	if is_instance_valid(sp):
		sp.modulate = prof["sprite_tint"] as Color
	return prof


static func apply_to_battle_stage(stage: HD2DBattleStage) -> Dictionary:
	var prof := get_visual_profile()
	if stage == null or not is_instance_valid(stage):
		return prof
	stage.set_meta("player_wardrobe_hat", prof["hat_id"])
	stage.set_meta("player_wardrobe_jacket", prof["jacket_id"])
	stage.set_meta("player_wardrobe_palette", prof["palette_id"])
	if is_instance_valid(stage.player_trainer_bb) and is_instance_valid(stage.player_trainer_bb.sprite):
		stage.player_trainer_bb.sprite.modulate = prof["sprite_tint"] as Color
	return prof


func _ready() -> void:
	layer = 84
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pixel_font == null:
		pixel_font = HD2DMenuIcons.get_display_font()
	ensure_wardrobe()
	_build_ui()
	_refresh_items()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_wardrobe()


func close_wardrobe() -> void:
	closed.emit()
	queue_free()


func _build_ui() -> void:
	MesozoicUIStyle.push_modal_overlay(self)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.05, 0.08, 0.86)
	root.add_child(bg)

	var frame := PanelContainer.new()
	frame.position = Vector2(20.0, 12.0)
	frame.size = Vector2(344.0, 216.0)
	frame.add_theme_stylebox_override("panel", MesozoicUIStyle.make_basalt_frame_9slice(8, 6, false))
	root.add_child(frame)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	frame.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var ttl := Label.new()
	ttl.text = "SPARKCRAG BOUTIQUE  •  TRAINER WARDROBE"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(ttl, 6, HD2DMenuIcons.COL_AMBER_FOCUS)
	hdr.add_child(ttl)

	_wallet_lbl = Label.new()
	_wallet_lbl.text = GameState.format_pokedollars(GameState.wallet)
	_style_lbl(_wallet_lbl, 6, Color("#FFE484"))
	hdr.add_child(_wallet_lbl)

	var tabs := HBoxContainer.new()
	tabs.name = "WardrobeTabs"
	tabs.add_theme_constant_override("separation", 4)
	vb.add_child(tabs)
	for slot_spec in [["hat", "HATS"], ["jacket", "JACKETS / CLOAKS"], ["palette", "COLOR PALETTES"]]:
		var tb := Button.new()
		tb.name = "Tab_%s" % str(slot_spec[0])
		tb.text = str(slot_spec[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MesozoicUIStyle.style_bronze_button(tb, pixel_font, 5, str(slot_spec[0]) == _active_slot)
		var cap_s: String = str(slot_spec[0])
		tb.pressed.connect(func() -> void:
			_active_slot = cap_s
			for tab_child in tabs.get_children():
				if tab_child is Button:
					MesozoicUIStyle.style_bronze_button(tab_child as Button, pixel_font, 5, tab_child.name == "Tab_" + _active_slot)
			_refresh_items()
		)
		tabs.add_child(tb)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	MesozoicUIStyle.style_scroll_container(sc)
	vb.add_child(sc)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 3)
	sc.add_child(_items_box)

	var foot := HBoxContainer.new()
	vb.add_child(foot)

	_status_lbl = Label.new()
	_status_lbl.text = "Changes update your Overworld & Battle Arena trainer sprites live!"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(_status_lbl, 5, HD2DMenuIcons.COL_MUTED_TEXT)
	foot.add_child(_status_lbl)

	var close_b := Button.new()
	close_b.text = "DONE [ESC]"
	close_b.add_theme_font_override("font", pixel_font)
	close_b.add_theme_font_size_override("font_size", 5)
	close_b.pressed.connect(close_wardrobe)
	foot.add_child(close_b)


func _refresh_items() -> void:
	if is_instance_valid(_wallet_lbl):
		_wallet_lbl.text = GameState.format_pokedollars(GameState.wallet)
	if not is_instance_valid(_items_box):
		return
	for ch in _items_box.get_children():
		ch.queue_free()

	var w := ensure_wardrobe()
	var cat := _get_slot_catalog(_active_slot)
	var owned: Array = w.get(_get_owned_key(_active_slot), []) as Array
	var cur_eq: String = str(w.get(_active_slot, ""))

	for raw_id in cat.keys():
		var item_id := str(raw_id)
		var meta: Dictionary = cat[item_id] as Dictionary
		var is_owned := owned.has(item_id)
		var is_eq := (cur_eq == item_id)
		var is_excl := bool(meta.get("exclusive", false))
		var price := int(meta.get("price", 0))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_override("font", pixel_font)
		btn.add_theme_font_size_override("font_size", 5)
		if is_eq:
			btn.text = "★ %s  [EQUIPPED]" % str(meta["name"])
			btn.add_theme_color_override("font_color", HD2DMenuIcons.COL_AMBER_FOCUS)
		elif is_owned:
			btn.text = "  %s  [OWNED — CLICK TO EQUIP]" % str(meta["name"])
		elif is_excl:
			btn.text = "🔒 %s  [DEFEAT SECRET SUPERBOSS TO UNLOCK]" % str(meta["name"])
			btn.disabled = true
		else:
			btn.text = "  %s  —  %s" % [str(meta["name"]), GameState.format_pokedollars(price)]
		var cap_id := item_id
		btn.pressed.connect(func() -> void:
			if owned.has(cap_id):
				equip_cosmetic(_active_slot, cap_id, target_player, target_battle_stage, false)
				_status_lbl.text = "Equipped %s!" % str(meta["name"])
			else:
				var res := buy_cosmetic(_active_slot, cap_id, true, false)
				if bool(res.get("ok", false)):
					if target_player != null:
						apply_to_overworld_player(target_player)
					if target_battle_stage != null:
						apply_to_battle_stage(target_battle_stage)
					_status_lbl.text = "Purchased & equipped %s!" % str(meta["name"])
				else:
					_status_lbl.text = "Need %s to purchase %s." % [GameState.format_pokedollars(price), str(meta["name"])]
			wardrobe_updated.emit(ensure_wardrobe().duplicate(true))
			_refresh_items()
		)
		_items_box.add_child(btn)


func _style_lbl(lbl: Label, px_size: int, col: Color) -> void:
	lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", px_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.96))
	lbl.add_theme_constant_override("outline_size", 2)
